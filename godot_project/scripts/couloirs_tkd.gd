## Traces damées des téléskis débrayables (17/11/2026, retour d'utilisateur validé : « une piste de TKD est terrassée
## et damée sous la ligne : c'est elle qui tient le câble à 4-5 m avec le nombre réel de pylônes »). Un couloir
## orienté le long de l'axe de chaque TKD, maillé sur sa seule largeur (DEMI_TRACE de part et d'autre, puis TALUS de
## raccord au relief), par tronçons le long de la polyligne : pas de grille pleine sur l'emprise d'une ligne en
## diagonale (une pièce fine rectangulaire coûtait ~84 000 sommets et 3 s de construction pour les 7 TKD).
## Niveau de la trace : le relief, ramené dans la plage que permet le câble posé sur les SEULS pylônes réels (têtes à TETE
## du terrain) : pas trop bas pour la perche du skieur, pas trop haut pour la garde du câble — remblai dans les creux,
## déblai sous les bosses, de BORNE au plus (plage calculée : 21/12/2026). Le relief de base
## est percé sous le couloir par un masque en coordonnées d'axe (masque() : une bande par TKD, le long de l'axe et en
## travers, ~0,35 × 0,5 m par pixel), lu par le nuanceur du relief et de ses anneaux ; le masque s'arrête un peu
## en deçà du bord du maillage, qui le recouvre donc toujours. hauteur_sol, hauteur_ligne et les collisions du décor
## prennent la hauteur du couloir. Les gares priment : pas de couloir dans leurs pièces fines.
class_name CouloirsTkd
extends RefCounted

const TETE: float = 4.6
## (8 m : la trace terrassée tient seule le câble entre les pylônes réels, sans pylône intercalé — retour
## d'utilisateur du 18/11/2026 : « enlève les pylônes sup bidons » ; à 3 m, il en fallait 9)
const BORNE: float = 8.0
## Hauteur du câble que la perche peut suivre : 5,6 m sur le plat, moins en pente (LigneRemontee._plafond_tk : même règle).
## Le creux est remblayé jusque-là. Près de l'arrivée, le retour descend au niveau de la montée : la neige y laisse passer
## les perches vides (essai du 21/12/2026 : elles traînaient dans une bosse à 16 m de l'arrivée), à la mesure de ce que le
## retour a perdu de sa surhausse. 4 m d'un coup sur les 60 derniers mètres : sur une arrivée raide, le skieur, plus bas que
## sa pince, était hors de portée (Signal, Combe Folle), avec une marche de 0,6 m au début.
const L_ARRIVEE: float = 60.0               # (banc : longueur d'arrivée relevée)
const DEGAGE_ARRIVEE: float = 4.05          # au plus (PENDANT là où la pente laisse le skieur à portée)
const PENDANT: float = VehiculeRemontee.TKD_ATTACHE + VehiculeRemontee.TKD_REPOS + 0.2      # perche vide sous son câble, 0,2 m de marge
const DEGAGE: float = 3.4                   # ailleurs : garde du câble (3 m) et creux entre deux points
const DEGAGE_MIN: float = 3.1               # en pente forte, là où DEGAGE mettrait le skieur hors de portée
## Pente du câble au plus : au-delà, 3 m de garde et la portée de la perche sont incompatibles (62 % : 5,3 m de la pince au
## skieur, perche à 51° ; 73 % : 5,7 m, 55°). Le pied du raide est remblayé, têtes relevées de HAUSSE_MAX au plus (réglé hors
## du jeu sur les 161 débrayables de six stations, 21/12/2026).
const PENTE_CABLE: float = 0.62
const BOUT_AVAL: float = 2.0                # m, du nez de la gare de départ à la trace
const PORTEE: float = 5.0                   # câble au-dessus de la neige du skieur, au plus (5,6 m possibles : marge des à-coups)
const RECUL: float = 3.5                    # skieur derrière sa pince
const DZ_MAX: float = 4.0
const HAUSSE_MAX: float = 3.0
const HAUSSE_PENTE: float = 4.0             # pour PENTE_CABLE (3 m : portée du 3000 encore à 65 %, canne à fond au pylône suivant)
const PENTE_PIECE: float = 0.5              # raccord de la trace au sol de cette pièce : un skieur, une dameuse y passent
                                            # (0,35 : la neige restait trop bas au départ de Stade 2, 21/12/2026)
const RACCORD_FIXE: float = 1.0             # m, du bord de l'ouvrage à la trace (2 m : la neige y restait 0,5 m trop bas, Chavanette 2)
const PENTE_TETE: float = 0.35              # idem, pour la hauteur des têtes : plus douce, le câble garde de la marge au-dessus du sol fixe
const BORD_PIECE: float = 0.5               # m, de la trace au bord d'une pièce de terrain d'une autre gare
const DEGAGE_SEUL: float = 4.2              # ligne sans pylône
const TETE_MIN: float = 4.2                 # tête de pylône au plus bas, en pente raide
const CREUX_CROISEMENT: float = 1.0         # m, dont la trace s'abaisse au plus sous un croisement qui ne sera peut-être pas posé
const PENTE_TALUS: float = 3.0              # largeur du talus par mètre de neige déplacée (4 m au moins, TALUS au plus)


static func plafond(pente: float) -> float:
	return maxf(LigneRemontee.PLAFOND_TKD - 4.1 * clampf(pente, 0.0, 0.8), LigneRemontee.GARDE_TKD + 0.3)


const DEMI_TRACE: float = 2.0
const TALUS: float = 12.0
const PAS: float = 2.5                      # (5 m : la cassure aux pylônes échappait à la trace, canne à fond)
const CASE: float = 50.0
const CASE_SOL: float = 10.0                 # _cases (hauteur) : cinq fois moins de segments à examiner par lecture du sol
const LEVE: float = 0.04                    # le dessus du couloir, juste au-dessus du relief (pas de scintillement)

var relief: Node = null
## Par couloir : {"cle", "pts": PackedVector2Array (axe), "t": PackedFloat32Array (niveau de la trace, ou NAN : rien),
## "rect": Rect2}
var couloirs: Array = []
var _cases: Dictionary = {}                 # Vector2i → [[couloir, segment], …]
var _cases_axe: Dictionary = {}             # idem, TOUS les segments de l'axe (relevés ou non) : sur_trace()
var n_sommets: int = 0
var n_pieces: int = 0                       # maillages (un par TKD relevé)
var n_troncons: int = 0
var duree_ms: float = 0.0
var resume: Array = []                      # [clé, longueur relevée (m), relèvement maxi (m)]


func preparer(r: Node, amenagements: Array) -> void:
	relief = r
	var t0: int = Time.get_ticks_usec()
	for D in RemonteesDonnees.LIGNES:
		if String(D["famille"]) != "perche_debrayable":
			continue
		_preparer_ligne(D, amenagements)
	duree_ms = (Time.get_ticks_usec() - t0) / 1000.0


## Relief sous la trace pour le niveau du couloir : celui qu'on verra en y skiant. PWA (maille à 50 m, fenêtre fine
## autour de la caméra) : le relief à 25 m, que la fenêtre affiche en approchant — calé sur le relief à 50 m du
## chargement, le couloir creusait une tranchée jusqu'à BORNE sous le sol fin une fois la fenêtre passée (7 m sous le
## 1er pylône de la Combe Folle : « avec tes doubles sols on skie quasiment en haut du pylône », 28/11/2026).
func _base(x: float, z: float) -> float:
	return relief.hauteur_sol_fenetre(x, z)


## Appuis du brin retour : les sommets de la ligne, premier pylône compris (LigneRemontee._enveloppe_retour), et les
## pylônes `portants` (rangs dans `appuis`). Chaque appui rendu porte son rang en troisième place.
static func _enveloppe(appuis: Array, portants: Dictionary = {}) -> Array:
	var ap: Array = []
	for i in range(appuis.size()):
		ap.append([appuis[i][0], appuis[i][1], i])
	var k: int = 2
	while k < ap.size() - 1:
		var pe: float = (float(ap[k][1]) - float(ap[k - 1][1])) / maxf(float(ap[k][0]) - float(ap[k - 1][0]), 0.01)
		var ps: float = (float(ap[k + 1][1]) - float(ap[k][1])) / maxf(float(ap[k + 1][0]) - float(ap[k][0]), 0.01)
		if ps > pe + 1e-4 and not portants.has(int(ap[k][2])):
			ap.remove_at(k)
			k = maxi(k - 1, 2)
		else:
			k += 1
	return ap


## Clés d'une pièce de terrain dont chaque ouvrage est connu ; avec une autre (quais souterrains, remblais), tout son
## rectangle est fixe.
const PIECE_DETAILLEE: Array = ["rect", "plats", "rabots", "rampes", "trous", "masque", "melange"]


## Emprise d'une rampe [bas, haut, demi-largeur, raccord].
static func _poly_rampe(rp: Array) -> PackedVector2Array:
	var p0: Vector2 = Vector2((rp[0] as Vector3).x, (rp[0] as Vector3).z)
	var p1: Vector2 = Vector2((rp[1] as Vector3).x, (rp[1] as Vector3).z)
	var n: Vector2 = (p1 - p0).normalized().orthogonal() * float(rp[2])
	return PackedVector2Array([p0 - n, p0 + n, p1 + n, p1 - n])


## Sol `h` au point q mis à la pente d'une rampe (même calcul que ReliefBuilder._piece_donnees).
static func _sur_rampe(rp: Array, q: Vector2, h: float) -> float:
	var ra: Vector3 = rp[0]
	var rb: Vector3 = rp[1]
	var ab: Vector2 = Vector2(rb.x - ra.x, rb.z - ra.z)
	var lab: float = ab.length()
	var tr: float = (q - Vector2(ra.x, ra.z)).dot(ab) / maxf(lab * lab, 0.01)
	var tc: float = clampf(tr, 0.0, 1.0)
	var lat: float = q.distance_to(Vector2(ra.x, ra.z) + ab * tc)
	var dehors: float = maxf(maxf(-tr, tr - 1.0) * lab, 0.0)
	var w: float = (1.0 - smoothstep(float(rp[2]), float(rp[2]) + float(rp[3]), lat)) * (1.0 - smoothstep(0.0, float(rp[3]), dehors))
	return lerpf(h, lerpf(ra.y, rb.y, tc), w)


func _preparer_ligne(D: Dictionary, amenagements: Array) -> void:
	var cle: String = String(D["cle"])
	var a: Vector2 = RemonteesDomaine.monde(float(D["aval"][0]), float(D["aval"][1]))
	var b: Vector2 = RemonteesDomaine.monde(float(D["amont"][0]), float(D["amont"][1]))
	var L: float = (b - a).length()
	if L < 60.0:
		return
	var dirh: Vector2 = (b - a) / L
	var lat_m: Vector2 = Vector2(-dirh.y, dirh.x)
	# (axe du brin de MONTÉE, celui des skieurs : LigneRemontee.decalage_montee. Au 3000, dont le retour va droit, la trace
	# suivait la droite des gares, jusqu'à 23 m à côté du câble — 21/12/2026)
	var places: Array = RemonteesDomaine.pylones_places(D, a, dirh, L)
	var coude: Array = []
	if not (D["pylones"] as Array).is_empty() and (D["pylones"] as Array).all(func(p: Dictionary) -> bool: return p.has("x")):
		coude.append(Vector2(0.0, 0.0))
		for pl in places:
			if int(pl[1]) >= 0:
				coude.append(Vector2(float(pl[0]), float(D["pylones"][int(pl[1])]["x"])))
		coude.append(Vector2(L, 0.0))
	var pt := func(d: float) -> Vector2:
		return a + dirh * d + lat_m * RemonteesDomaine._x_coude(coude, d)
	# pièces de terrain d'autres gares sur le chemin : elles portent la trace (ReliefBuilder._build_piece), sauf aux abords
	# de leurs ouvrages, dont le sol ne bouge pas
	var pieces: Array = []
	var fixes: Array = []                       # [polygone, raccord] : le sol n'y bouge pas
	var reliefs: Array = []                     # sol mis à niveau par ces pièces, dans l'ordre de leur construction
	var emprise: Rect2 = Rect2(a, Vector2.ZERO).expand(b).grow(60.0)
	for am in amenagements:
		var rp: Rect2 = am["rect"]
		if not rp.intersects(emprise):
			continue
		pieces.append(rp)
		if (am as Dictionary).keys().all(func(c: String) -> bool: return c in PIECE_DETAILLEE):
			# (rampe et bâtiment compris : une pièce qui en avait un était fixe tout entière, à 40 m de ses ouvrages ; la
			# trace du 3000 s'arrêtait à 110 m de l'arrivée, câble à 6,4 m de la neige — 21/12/2026)
			for pl in am.get("plats", []):
				fixes.append([pl[0], RACCORD_FIXE])
				reliefs.append(["plat", pl])
			for rp2 in am.get("rampes", []):
				reliefs.append(["rampe", rp2])
				# (rampe posée pour la montée de cette ligne : c'est sa trace, qui peut la reprendre ; chemin à pied d'une gare
				# de train : il croise la trace à son niveau. Fixe, sa pente droite creusait 5 m sous le câble du TKD du
				# Mont-Blanc à Bellevue, neige 8,8 m sous le câble et skieur hors de portée — 22/12/2026)
				if (rp2 as Array).size() < 5 or (String(rp2[4]) != cle and String(rp2[4]) != "chemin"):
					fixes.append([_poly_rampe(rp2), RACCORD_FIXE])
			for rb in am.get("rabots", []):
				fixes.append([rb[0], RACCORD_FIXE])
				reliefs.append(["rabot", rb])
			for tr in am.get("trous", []):
				fixes.append([tr, RACCORD_FIXE])
		else:
			fixes.append([PackedVector2Array([rp.position, Vector2(rp.end.x, rp.position.y), rp.end, Vector2(rp.position.x, rp.end.y)]), 4.0])
	# sol de départ : le relief et les ouvrages de ces gares, raccords compris (mêmes raccords que ReliefBuilder._piece_donnees)
	var sol := func(q: Vector2) -> float:
		var h: float = _base(q.x, q.y)
		for rl in reliefs:
			var o: Array = rl[1]
			if String(rl[0]) == "rampe":
				h = _sur_rampe(o, q, h)
				continue
			var hp: float = lerpf(h, float(o[1]), 1.0 - smoothstep(0.0, float(o[2]), ReliefBuilder._dist_poly(q, o[0])))
			h = minf(h, hp) if String(rl[0]) == "rabot" else hp
		return h
	# appuis du câble : nez des gares et pylônes RÉELS (à leur place, comme RemonteesDomaine._poser). La ligne reprend ces
	# têtes telles quelles (tete()) : la trace peut alors se déformer jusqu'au pied des pylônes sans que le câble la suive.
	var h_min: Dictionary = DonneesStation.table("HAUTEURS_MIN").get(cle, {})
	var appuis: Array = []
	# (gare au plus haut du sol sous son emprise, comme RemonteesDomaine._poser)
	var y_gare: Array = [0.0, 0.0]
	var long_g: float = LigneRemontee.L_GARE_TKD + 2.0
	for bout in range(2):
		var o: Vector2 = a if bout == 0 else b
		var hg: float = sol.call(o)
		var tg: float = -2.0
		while tg <= long_g:
			for xg in [-1.0, 0.0, 1.0]:
				var qg: Vector2 = o + dirh * (tg if bout == 1 else -tg) + lat_m * (float(xg) * (float(D["voie"]) * 0.5 + 1.5))
				hg = maxf(hg, sol.call(qg))
			tg += 3.0
		y_gare[bout] = hg
		appuis.append([0.0 if bout == 0 else L, hg + VehiculeRemontee.hauteur_cable_gare("perche_debrayable")])
	for p in places:
		var dp: float = p[0]
		if dp > 0.5 and dp < L - 0.5:
			var q1: Vector2 = pt.call(dp)
			var qb: Vector2 = pt.call(maxf(dp - 4.0, 0.0))
			var g1: float = sol.call(q1)
			appuis.append([dp, g1 + maxf(clampf(plafond((g1 - float(sol.call(qb))) / 4.0), TETE_MIN, TETE), float(h_min.get(int(p[1]), 0.0)))])
	appuis.sort_custom(func(x: Array, y: Array) -> bool: return float(x[0]) < float(y[0]))
	var e: float = maxf(float(D.get("espacement", 12.0)), 8.0)
	var w_l: float = 0.0039 * 16.0 * 16.0 * 9.81 + (25.0 + LigneRemontee.CHARGE_TIRE * 0.7) * 9.81 / e
	var a_c: float = 30000.0 / w_l
	var a_r: float = 30000.0 / (w_l - LigneRemontee.CHARGE_TIRE * 0.7 * 9.81 / e)          # (retour : perches vides)
	var g0: float = _base(a.x, a.y)
	var gL: float = _base(b.x, b.y)
	var cos_moy: float = cos(atan2(gL - g0, maxf(L, 1.0)))
	var y_moy: float = 0.5 * (g0 + gL)
	# (même chaînette que la ligne, paramètre corrigé de l'altitude de la portée comme LigneRemontee._a_portee : la
	# tension baisse vers le bas de la ligne, le câble s'y creuse davantage — avec une flèche constante, la trace
	# laissait le câble à 2,8 m de la neige au bas du 3000, 18/11/2026)
	var portee := func(ap: Array, x: float, a_p: float) -> float:
		var k: int = 0
		while k < ap.size() - 2 and x > float(ap[k + 1][0]):
			k += 1
		var x1: float = ap[k][0]
		var x2: float = ap[k + 1][0]
		var y1: float = float(ap[k][1])
		var y2: float = float(ap[k + 1][1])
		if x <= x1 or x >= x2:
			return y1 if x <= x1 else y2
		var cos_p: float = cos(atan2(y2 - y1, maxf(x2 - x1, 0.1)))
		return LigneRemontee.chainette(x, x1, y1, x2, y2, maxf((a_p / cos_moy + 0.5 * (y1 + y2) - y_moy) * cos_p, 0.3 * a_p))
	# (appuis pour chaque pylône de croisement qui remplacerait ses voisins, une fois connus ; la trace suit alors le plus
	# bas de ces câbles : le P4 des Côtes, 11 m plus bas que prévu, laissait les perches vides toucher la neige après lui)
	var ap_x: Array = []
	var cable := func(x: float) -> float:
		var yc: float = portee.call(appuis, x, a_c)
		var ym: float = yc
		for ap in ap_x:
			ym = minf(ym, portee.call(ap, x, a_c))
		return maxf(ym, yc - CREUX_CROISEMENT)
	# bosse que le déblai seul raserait de plus de DZ_MAX : pylônes voisins plus hauts (la neige remonte à leur pied d'autant)
	var ds: PackedFloat32Array = PackedFloat32Array()
	var pts: PackedVector2Array = PackedVector2Array()
	var gs: PackedFloat32Array = PackedFloat32Array()
	var d: float = BOUT_AVAL
	while d <= L:
		var q: Vector2 = pt.call(d)
		ds.append(d)
		pts.append(q)
		gs.append(sol.call(q))
		d += PAS
	if ds.size() < 6:
		return
	var jeu: PackedFloat32Array = PackedFloat32Array()         # m jusqu'au sol fixe le plus proche
	for i in range(pts.size()):
		jeu.append(dist_fixes(fixes, pts[i]))
	# (sans pylône, le brin retour n'est pas porté plus haut que la montée : place pour les perches vides)
	var degage: float = DEGAGE if appuis.size() > 2 else DEGAGE_SEUL
	var y0: Array = appuis.map(func(ap: Array) -> float: return ap[1])
	for passe in range(8):
		var bouge: bool = false
		var pire: PackedFloat32Array = PackedFloat32Array()
		pire.resize(appuis.size())
		var kp: int = 0
		for i in range(ds.size()):
			while kp < appuis.size() - 2 and ds[i] > float(appuis[kp + 1][0]):
				kp += 1
			if ds[i] > 12.0 and ds[i] < L - 12.0:
				# (dans une pièce, aucun déblai : tout le dégagement vient du câble)
				pire[kp] = maxf(pire[kp], gs[i] - float(cable.call(ds[i])) + degage + maxf(DZ_MAX - PENTE_TETE * jeu[i], 0.0))
		for k in range(appuis.size() - 1):
			if pire[k] > DZ_MAX + 0.05:
				for i in [k, k + 1]:
					if i > 0 and i < appuis.size() - 1:
						var y: float = minf(float(appuis[i][1]) + pire[k] - DZ_MAX, float(y0[i]) + HAUSSE_MAX)
						if y > float(appuis[i][1]) + 0.01:
							appuis[i][1] = y
							bouge = true
		if not bouge:
			break
	for k in range(appuis.size() - 2, 0, -1):
		var y_p: float = float(appuis[k + 1][1]) - PENTE_CABLE * (float(appuis[k + 1][0]) - float(appuis[k][0]))
		appuis[k][1] = maxf(float(appuis[k][1]), minf(y_p, float(y0[k]) + HAUSSE_PENTE))
	var croises: Array = []                     # [d, tête] des pylônes de croisement possibles
	for d_x in _croisements_possibles(D, pt, L):
		if not appuis.slice(1, -1).any(func(ap: Array) -> bool: return absf(float(ap[0]) - d_x) < 25.0):
			continue
		# (à mi-hauteur entre le câble prévu là et ce prolongement : ni skieur hors de portée au pylône, ni creux après lui)
		var y_n: float = portee.call(appuis, d_x, a_c)
		croises.append([d_x, 0.5 * (y_n + _tete_prolongee(appuis, d_x, y_n))])
	# (un par un : les autres ne seront peut-être pas posés)
	var cas: Array = []
	for cr in croises:
		var ap1: Array = appuis.filter(func(ap: Array) -> bool: return float(ap[0]) <= 0.0 or float(ap[0]) >= L or absf(float(ap[0]) - float(cr[0])) >= 25.0)
		ap1.append(cr)
		ap1.sort_custom(func(x: Array, y: Array) -> bool: return float(x[0]) < float(y[0]))
		cas.append(ap1)
	ap_x.append_array(cas)
	# début de la descente du retour vers la gare amont (LigneRemontee.surhausse_retour_tkd)
	var kr: int = appuis.size() - 2
	while kr > 1 and L - float(appuis[kr][0]) < LigneRemontee.RACCORD_RETOUR_MIN:
		kr -= 1
	var d_r: float = float(appuis[kr][0])
	for ap2 in ap_x:
		var kx: int = ap2.size() - 2
		while kx > 1 and L - float(ap2[kx][0]) < LigneRemontee.RACCORD_RETOUR_MIN:
			kx -= 1
		d_r = minf(d_r, float(ap2[kx][0]))
	# brin retour : il ne porte que sur les sommets de la ligne et survole les creux (LigneRemontee._enveloppe_retour), donc
	# jusqu'à 10 m au-dessus de la montée ; compté 1,5 m au-dessus d'elle partout, il réservait aux perches vides une neige
	# trop basse pour le skieur (Corbeau, Gers — 21/12/2026). Le premier pylône le porte toujours.
	# (même règle que la ligne, LigneRemontee._calculer_retour_libre : un pylône survolé de moins de GARDE_RETOUR_LIBRE
	# porte le retour. Sans elle, la trace comptait le retour jusqu'à 0,3 m trop haut et y montait la neige d'autant :
	# Signal 1 sur le relief fin du PC, perche vide 7 cm dans la neige à 15 m de l'arrivée, 21/12/2026)
	var retour_porte := func(ap5: Array) -> Array:
		var portants: Dictionary = {}
		# (virages : une poulie y dévie le retour ; retour libre jamais à plus de HAUT_RETOUR_LIBRE — 30/12/2026)
		if bool(D.get("axe_coude", false)) and not coude.is_empty():
			for iv in range(1, ap5.size() - 1):
				var xv: Array = [iv - 1, iv, iv + 1].map(func(j: int) -> float: return RemonteesDomaine._x_coude(coude, clampf(float(ap5[j][0]), 0.0, L)))
				var a_in: float = atan2(xv[1] - xv[0], maxf(float(ap5[iv][0]) - float(ap5[iv - 1][0]), 0.01))
				var a_out: float = atan2(xv[2] - xv[1], maxf(float(ap5[iv + 1][0]) - float(ap5[iv][0]), 0.01))
				if absf(a_out - a_in) > LigneRemontee.ANGLE_VIRAGE_AXE:
					portants[iv] = true
		for _it in range(ap5.size()):
			var env: Array = _enveloppe(ap5, portants)
			var gardes: Dictionary = {}
			for e5 in env:
				gardes[int(e5[2])] = true
			var pire: int = -1
			var g_min: float = LigneRemontee.GARDE_RETOUR_LIBRE
			var g_max: float = LigneRemontee.HAUT_RETOUR_LIBRE
			var haut5: int = -1
			for i5 in range(1, ap5.size() - 1):
				if gardes.has(i5):
					continue
				var g5: float = float(portee.call(env, float(ap5[i5][0]), a_r)) - float(ap5[i5][1])
				if g5 < g_min:
					g_min = g5
					pire = i5
				if g5 > g_max:
					g_max = g5
					haut5 = i5
			if pire < 0:
				pire = haut5
			if pire < 0:
				return env
			portants[pire] = true
		return _enveloppe(ap5, portants)
	var retours: Array = [retour_porte.call(appuis)]
	for ap3 in ap_x:
		retours.append(retour_porte.call(ap3))
	var retour_droit: bool = not coude.is_empty() and not bool(D.get("axe_coude", false))
	# niveau permis de la neige : assez haut pour le skieur, 3 à 5 m derrière sa pince, assez bas pour la garde du câble et
	# des perches vides ; au nez des gares rien ne bouge, la neige s'en écarte peu à peu
	# (à l'arrivée, la neige monte au niveau de la gare, puis redescend sur le relief derrière elle)
	var y_seuil: float = maxf(float(y_gare[1]) - float(sol.call(b)), 0.0)
	var bas: PackedFloat32Array = PackedFloat32Array()
	var haut: PackedFloat32Array = PackedFloat32Array()
	var t: PackedFloat32Array = PackedFloat32Array()
	var cable_ds: PackedFloat32Array = PackedFloat32Array()
	var dx_m: float = (0.5 if bool(D["sens_droite"]) else -0.5) * float(D["voie"])       # brin de montée, à côté de l'axe
	for i in range(ds.size()):
		cable_ds.append(cable.call(ds[i]))
		# (dans un biais, le niveau est constant en travers de la trace, pas en travers de la ligne : à 1,3 m de l'axe, les
		# deux brins y passent un peu avant et un peu après — 0,4 m au Corbeau, 0,28 m de neige en moins sous le skieur)
		var px: float = 0.0
		if not coude.is_empty():
			px = (RemonteesDomaine._x_coude(coude, minf(ds[i] + 1.0, L)) - RemonteesDomaine._x_coude(coude, maxf(ds[i] - 1.0, 0.0))) * 0.5
		var biais: float = dx_m * px / (1.0 + px * px)
		var d_m: float = clampf(ds[i] - biais, 0.0, L)
		var c0: float = cable.call(d_m)
		var c_p: float = cable.call(minf(d_m + RECUL, L))          # (à la pince du skieur qui est là)
		var dg: float = degage
		if appuis.size() > 2:
			dg = clampf(PORTEE - (c_p - c0), DEGAGE_MIN, degage)
			# (retour qui va droit, loin du virage de la montée : il a son propre sol)
			if not retour_droit or absf(RemonteesDomaine._x_coude(coude, ds[i])) < 2.0 * DEMI_TRACE:
				var sur: float = LigneRemontee.DY_RETOUR_TKD * clampf((L - ds[i]) / maxf(L - d_r, 1.0), 0.0, 1.0)
				var d_v: float = clampf(ds[i] + (0.0 if retour_droit else biais), 0.0, L)
				var y_v: float = INF
				for ap4 in retours:
					y_v = minf(y_v, portee.call(ap4, d_v, a_r))
				var vide: float = PENDANT - sur + c0 - maxf(float(cable.call(d_v)), y_v)
				dg = maxf(dg, minf(vide, clampf(PORTEE - (c_p - c0), DEGAGE_ARRIVEE, PENDANT)))
				dg = maxf(dg, minf(vide + 0.1, PORTEE - (c_p - c0)))          # (un peu plus de marge là où la pente le permet)
		var h: float = c0 - dg
		var b0: float = minf(maxf(c0, c_p) - PORTEE, h)
		var av: float = 0.6 * (ds[i] - BOUT_AVAL)
		var am: float = maxf(L - ds[i], 0.0)
		var pc: float = PENTE_PIECE * maxf(jeu[i] - BORD_PIECE, 0.0)
		var remblai: float = minf(minf(BORNE, pc), minf(av, y_seuil + 0.35 * am))
		var deblai: float = minf(minf(BORNE, pc), minf(av, 0.5 * am))
		bas.append(gs[i] + clampf(b0 - gs[i], -deblai, remblai))
		haut.append(gs[i] + clampf(h - gs[i], -deblai, remblai))
		t.append(clampf(gs[i], bas[i], haut[i]))
	# la trace la plus régulière de cette plage (courbure la plus faible), du grossier au fin : un à-coup de pente jette le
	# skieur vers l'avant ou tend la canne à fond (réglé hors du jeu sur les 123 débrayables de trois stations, 21/12/2026)
	var saut: int = 8
	while saut >= 1:
		var ix: PackedInt32Array = PackedInt32Array()
		for i in range(0, ds.size(), saut):
			ix.append(i)
		if ix[-1] != ds.size() - 1:
			ix.append(ds.size() - 1)
		var m: int = ix.size()
		if m > 4:
			var w: PackedFloat32Array = PackedFloat32Array()
			for i in ix:
				w.append(t[i])
			var wb: float = 0.002 * pow(saut, 4.0)
			for passe in range(12):
				for i in range(1, m - 1):
					var num: float = wb * gs[ix[i]] + 2.0 * (w[i - 1] + w[i + 1])
					var den: float = wb + 4.0
					if i >= 2:
						num += 2.0 * w[i - 1] - w[i - 2]
						den += 1.0
					if i < m - 2:
						num += 2.0 * w[i + 1] - w[i + 2]
						den += 1.0
					w[i] = clampf(num / den, bas[ix[i]], haut[ix[i]])
			for k in range(m - 1):
				for i in range(ix[k], ix[k + 1] + 1):
					t[i] = clampf(lerpf(w[k], w[k + 1], float(i - ix[k]) / float(ix[k + 1] - ix[k])), bas[i], haut[i])
		saut /= 2
	var dz: PackedFloat32Array = PackedFloat32Array()
	for i in range(t.size()):
		dz.append(t[i] - gs[i])
	var reste: float = dz[-1]
	var recule: float = 0.0
	while reste > 0.05 and recule < 30.0:
		recule += PAS
		var q3: Vector2 = pts[-1] + dirh * PAS
		var g3: float = sol.call(q3)
		reste = maxf(reste - 0.25 * PAS, 0.0) if recule > long_g else clampf(float(y_gare[1]) - g3, 0.0, maxf(reste, 0.0) + 0.35 * PAS)
		pts.append(q3)
		gs.append(g3)
		dz.append(reste)
		t.append(g3 + reste)
	# rien dans l'emprise d'un ouvrage de gare (la gare prime) ; ailleurs la trace est continue : interrompue là où elle
	# égale le relief sur l'axe, le dévers revenait d'un coup sous la montée (bosses de 0,3 à 0,7 m, 21/12/2026)
	var rel: float = 0.0
	var l_rel: float = 0.0
	for i2 in range(t.size()):
		if jeu[mini(i2, jeu.size() - 1)] < 0.01:
			t[i2] = NAN
		else:
			rel = maxf(rel, absf(t[i2] - gs[i2]))
			l_rel += PAS
	var bb: Rect2 = Rect2(pts[0], Vector2.ZERO)
	for v in pts:
		bb = bb.expand(v)
	# ouvrages qui peuvent agir sur chaque segment (hauteur) : leur raccord touche la largeur du talus
	var fixes_seg: Array = []
	for s0 in range(pts.size() - 1):
		var rs: Rect2 = Rect2(pts[s0], Vector2.ZERO).expand(pts[s0 + 1]).grow(DEMI_TRACE + TALUS + 1.0)
		fixes_seg.append(fixes.filter(func(fx: Array) -> bool:
			if float(fx[1]) <= 0.0:
				return false
			var rf: Rect2 = Rect2((fx[0] as PackedVector2Array)[0], Vector2.ZERO)
			for v2 in fx[0]:
				rf = rf.expand(v2)
			return rf.grow(float(fx[1]) + 0.01).intersects(rs)))
	var ic: int = couloirs.size()
	couloirs.append({"cle": cle, "pts": pts, "t": t, "rect": bb.grow(DEMI_TRACE + TALUS + 1.0), "a": a, "dir": dirh,
		"L": L, "coude": coude, "troncons": [], "appuis": appuis, "dz": dz, "gs": gs, "cable": cable_ds, "croises": croises, "pieces": pieces, "fixes": fixes, "fixes_seg": fixes_seg, "y_gare": y_gare})
	resume.append([cle, l_rel, rel])
	for s in range(pts.size() - 1):
		var sa: Rect2 = Rect2(pts[s], Vector2.ZERO).expand(pts[s + 1]).grow(DEMI_TRACE + 1.0)
		for ax in range(floori(sa.position.x / CASE), floori(sa.end.x / CASE) + 1):
			for az in range(floori(sa.position.y / CASE), floori(sa.end.y / CASE) + 1):
				var ca: Vector2i = Vector2i(ax, az)
				if not _cases_axe.has(ca):
					_cases_axe[ca] = []
				(_cases_axe[ca] as Array).append([ic, s])
		if is_nan(t[s]) and is_nan(t[s + 1]):
			continue
		var sb: Rect2 = Rect2(pts[s], Vector2.ZERO).expand(pts[s + 1]).grow(DEMI_TRACE + TALUS + 1.0)
		for cx in range(floori(sb.position.x / CASE_SOL), floori(sb.end.x / CASE_SOL) + 1):
			for cz in range(floori(sb.position.y / CASE_SOL), floori(sb.end.y / CASE_SOL) + 1):
				var c: Vector2i = Vector2i(cx, cz)
				if not _cases.has(c):
					_cases[c] = []
				(_cases[c] as Array).append([ic, s])


## Hauteur du couloir en (x, z) au-dessus du relief `base` (déjà connu), ou NAN hors des couloirs relevés.
func hauteur(x: float, z: float, base: float) -> float:
	var lst: Variant = _cases.get(Vector2i(floori(x / CASE_SOL), floori(z / CASE_SOL)))
	if lst == null:
		return NAN
	var q: Vector2 = Vector2(x, z)
	# Le segment le plus proche d'abord : lui seul compte (le bout du segment voisin, pris pour un talus, imposait son
	# niveau à 5 m de là — dents de scie de 2 à 3 m le long de la trace). Son niveau ensuite, une seule fois : talus et
	# ouvrages des gares étaient recalculés pour chaque segment voisin, 80 à 120 µs par lecture du sol sous un téléski.
	var best: Dictionary = {}
	var best_s: int = -1
	var best_u: float = 0.0
	var best_lat: float = INF
	for e in lst:
		var ce: Dictionary = couloirs[int(e[0])]
		var se: int = e[1]
		var pts: PackedVector2Array = ce["pts"]
		var p0: Vector2 = pts[se]
		var ab: Vector2 = pts[se + 1] - p0
		var ue: float = clampf((q - p0).dot(ab) / maxf(ab.length_squared(), 1e-6), 0.0, 1.0)
		var late: float = q.distance_to(p0 + ab * ue)
		if late > DEMI_TRACE + TALUS or late >= best_lat - 1e-4:
			continue
		var te: PackedFloat32Array = ce["t"]
		if is_nan(te[se]) and is_nan(te[se + 1]):
			continue
		best = ce
		best_s = se
		best_u = ue
		best_lat = late
	if best_s < 0:
		return NAN
	var t0: float = best["t"][best_s]
	var t1: float = best["t"][best_s + 1]
	var niv: float
	if is_nan(t0):
		niv = lerpf(base, t1, best_u)            # (bout du tronçon relevé : raccord le long de l'axe)
	elif is_nan(t1):
		niv = lerpf(t0, base, best_u)
	else:
		niv = lerpf(t0, t1, best_u)
	# (talus à la mesure de la neige déplacée : les pistes voisines gardent leur relief)
	var dz: PackedFloat32Array = best["dz"]
	var talus: float = clampf(PENTE_TALUS * lerpf(absf(dz[best_s]), absf(dz[best_s + 1]), best_u), 4.0, TALUS)
	var w: float = 1.0 - smoothstep(DEMI_TRACE, DEMI_TRACE + talus, best_lat)
	if w > 0.0:
		for fx in best["fixes_seg"][best_s]:
			w *= smoothstep(0.0, float(fx[1]), ReliefBuilder._dist_poly(q, fx[0]))          # (rien ne bouge au bord)
	return lerpf(base, niv, w)


## Distance de `q` au sol fixe le plus proche : [polygone, raccord], ouvrages des gares.
static func dist_fixes(fixes: Array, q: Vector2) -> float:
	var d: float = 1000.0
	for fx in fixes:
		d = minf(d, ReliefBuilder._dist_poly(q, fx[0]))
	return d


## Sol de la gare aval ou amont de la ligne `cle`, ou NAN sans trace.
func gare(cle: String, aval: bool) -> float:
	for c in couloirs:
		if String(c["cle"]) == cle:
			return float((c["y_gare"] as Array)[0 if aval else 1])
	return NAN


## Tête d'un pylône posé après la trace, en d : celle prévue pour un pylône de croisement, sinon à hauteur du câble prévu
## là, relevée comme lui (_tete_prolongee) sans dépasser ce que la perche atteint au-dessus de la trace.
func _tete_inconnue(c: Dictionary, d: float) -> float:
	for cr in c["croises"]:
		if absf(d - float(cr[0])) < 1.0:
			return float(cr[1])
	var y: float = _au_droit(c["cable"], d)
	var neige: float = _au_droit(c["gs"], d) + _au_droit(c["dz"], d)
	var pente: float = (neige - _au_droit(c["gs"], d - 4.0) - _au_droit(c["dz"], d - 4.0)) / 4.0
	return maxf(y, minf(_tete_prolongee(c["appuis"], d, y), neige + plafond(pente)))


## Un pylône de croisement remplace ses voisins à moins de 25 m (RemonteesDomaine._pylone_impose) : hauteur en d, à partir
## de y, pour que le câble repasse à la hauteur de leur tête.
static func _tete_prolongee(ap: Array, d: float, y: float) -> float:
	var haut: float = y
	for k in range(1, ap.size() - 1):
		var dk: float = ap[k][0]
		if absf(dk - d) >= 25.0:
			continue
		var k2: int = k + (1 if dk > d else -1)          # appui gardé, de l'autre côté du pylône remplacé
		while k2 > 0 and k2 < ap.size() - 1 and absf(float(ap[k2][0]) - d) < 25.0:
			k2 += 1 if dk > d else -1
		var df: float = ap[k2][0]
		if absf(dk - df) > 1.0:
			haut = maxf(haut, float(ap[k2][1]) + (float(ap[k][1]) - float(ap[k2][1])) * (d - df) / (dk - df))
	return haut


## Distances des croisements avec d'autres remontées où un pylône à deux étages peut être posé (tables CROISEMENTS et
## CROISEMENTS_CANDIDATS ; RemonteesDomaine._croisements en décide plus tard, câbles calculés), axe `pt` de longueur L.
static func _croisements_possibles(D: Dictionary, pt: Callable, L: float) -> Array:
	var out: Array = []
	var cle: String = String(D["cle"])
	for t in ["CROISEMENTS", "CROISEMENTS_CANDIDATS"]:
		for c in DonneesStation.table(t):
			if String(c[0]) != cle and String(c[1]) != cle:
				continue
			var autre: String = String(c[1]) if String(c[0]) == cle else String(c[0])
			for E in RemonteesDonnees.LIGNES:
				if String(E["cle"]) != autre:
					continue
				var axe: PackedVector2Array = RemonteesDomaine.axe_de(E)
				# (croisement cherché sur la droite des gares pour une ligne non coudée, comme _point_croisement)
				if not bool(E.get("axe_coude", false)):
					axe = PackedVector2Array([axe[0], axe[-1]])
				var d: float = 0.0
				while d < L:
					var d2: float = minf(d + PAS, L)
					for k in range(axe.size() - 1):
						var p0: Vector2 = pt.call(d)
						var p1: Vector2 = pt.call(d2)
						var x: Variant = Geometry2D.segment_intersects_segment(p0, p1, axe[k], axe[k + 1])
						if x != null:
							var dx: float = d + (d2 - d) * p0.distance_to(x) / maxf(p0.distance_to(p1), 0.01)
							if dx >= 20.0 and dx <= L - 20.0:
								out.append(dx)
					d = d2
	return out


## Valeur en d d'un tableau relevé tous les PAS m le long de la trace.
static func _au_droit(v: PackedFloat32Array, d: float) -> float:
	var f: float = clampf((d - BOUT_AVAL) / PAS, 0.0, v.size() - 1.0)
	return lerpf(v[int(f)], v[mini(int(f) + 1, v.size() - 1)], f - floorf(f))


## Altitude de la tête du pylône de la ligne `cle` posé en (x, z) : la même pour la ligne et pour la trace. Pylône que la
## trace ne connaît pas (croisement posé après elle) : à hauteur du câble qu'elle a prévu là — une seule tête inconnue
## faisait refaire celles de toute la ligne, sur une trace terrassée pour d'autres. NAN sans trace.
func tete(cle: String, x: float, z: float) -> float:
	for c in couloirs:
		if String(c["cle"]) == cle:
			var d: float = (Vector2(x, z) - (c["a"] as Vector2)).dot(c["dir"])
			for ap in c["appuis"]:
				if absf(d - float(ap[0])) < 1.0:
					return float(ap[1])
			return _tete_inconnue(c, d)
	return NAN


## (x, z) est-il sur la trace d'un TKD (à DEMI_TRACE + 1 m de son axe), relevée ou non ? (la ligne y prend le sol
## affiché fin : RemonteesDomaine.sol_garde → ReliefBuilder.hauteur_ligne)
func sur_trace(x: float, z: float) -> bool:
	var lst: Variant = _cases_axe.get(Vector2i(floori(x / CASE), floori(z / CASE)))
	if lst == null:
		return false
	var q: Vector2 = Vector2(x, z)
	for e in lst:
		var pts: PackedVector2Array = couloirs[int(e[0])]["pts"]
		var p0: Vector2 = pts[int(e[1])]
		var ab: Vector2 = pts[int(e[1]) + 1] - p0
		var u: float = clampf((q - p0).dot(ab) / maxf(ab.length_squared(), 1e-6), 0.0, 1.0)
		if q.distance_to(p0 + ab * u) <= DEMI_TRACE + 1.0:
			return true
	return false


## Hauteurs d'une grille (collisions du décor) prises au couloir là où il passe.
func relever_grille(rp: Rect2, pas: float, nx: int, nz: int, hc: PackedFloat32Array) -> void:
	if not _rect_touche(rp):
		return
	# (dans une pièce de gare, la grille porte déjà la trace : appliquée deux fois, le talus s'écartait du sol affiché)
	var pieces: Array = []
	for c in couloirs:
		for pc in c["pieces"]:
			if (pc as Rect2).intersects(rp) and not pc in pieces:
				pieces.append(pc)
	for jj in range(nz + 1):
		for ii in range(nx + 1):
			var x: float = rp.position.x + ii * pas
			var z: float = rp.position.y + jj * pas
			var k: int = jj * (nx + 1) + ii
			if not pieces.is_empty() and _dans(pieces, Vector2(x, z)):
				continue
			var h: float = hauteur(x, z, hc[k])
			if not is_nan(h):
				hc[k] = h


func _rect_touche(rp: Rect2) -> bool:
	for c in couloirs:
		if (c["rect"] as Rect2).intersects(rp):
			return true
	return false


## Maillages des couloirs : par tronçon relevé, une bande en travers de l'axe (talus, trace, talus), une rangée
## tous les PAS m ; le bord extérieur posé un peu sous le relief.
func maillages() -> Array:
	var out: Array = []
	var travers: Array = [-(DEMI_TRACE + TALUS), -(DEMI_TRACE + TALUS * 0.6), -(DEMI_TRACE + TALUS * 0.25), -DEMI_TRACE,
		0.0, DEMI_TRACE, DEMI_TRACE + TALUS * 0.25, DEMI_TRACE + TALUS * 0.6, DEMI_TRACE + TALUS]
	for c in couloirs:
		var pts: PackedVector2Array = c["pts"]
		var t: PackedFloat32Array = c["t"]
		var bandes: Array = []
		# (dans une pièce de gare, le sol de la pièce porte déjà la trace : pas de second maillage)
		var pieces: Array = c["pieces"]
		var i: int = 0
		while i < pts.size():
			if is_nan(t[i]) or _dans(pieces, pts[i]):
				i += 1
				continue
			# tronçon relevé, élargi d'une rangée de chaque côté (raccord le long de l'axe), 80 rangées au plus
			var i0: int = maxi(i - 1, 0)
			var i1: int = i
			while i1 < pts.size() - 1 and not is_nan(t[i1 + 1]) and not _dans(pieces, pts[i1 + 1]) and i1 - i0 < 80:
				i1 += 1
			i1 = mini(i1 + 1, pts.size() - 1)
			bandes.append(_bande(pts, i0, i1, travers, pieces))
			(c["troncons"] as Array).append([i0, i1])
			i = i1 + 1 if i1 > i else i + 1
		if bandes.is_empty():
			continue
		# (un seul maillage par TKD : un appel de dessin par ligne ; les emprises des tronçons restent, pour les collisions)
		var v: PackedVector3Array = PackedVector3Array()
		var uv: PackedVector2Array = PackedVector2Array()
		var ix: PackedInt32Array = PackedInt32Array()
		var bb: Rect2 = bandes[0][3]
		var rects: Array = []
		for bd in bandes:
			var o: int = v.size()
			v.append_array(bd[0])
			uv.append_array(bd[1])
			for k in (bd[2] as PackedInt32Array):
				ix.append(k + o)
			bb = bb.merge(bd[3])
			rects.append((bd[3] as Rect2).grow(DEMI_TRACE + TALUS))
		out.append([v, uv, ix, bb.grow(DEMI_TRACE + TALUS), rects])
		n_pieces += 1
	return out


static func _dans(pieces: Array, q: Vector2) -> bool:
	for rp in pieces:
		if (rp as Rect2).has_point(q):
			return true
	return false


## `q`, dans une pièce de gare, ramené à son bord vers `o`, dehors : le maillage de la trace ne recouvre jamais la pièce.
static func _au_bord(pieces: Array, o: Vector2, q: Vector2) -> Vector2:
	if not _dans(pieces, q):
		return q
	var d0: float = 0.0
	var d1: float = 1.0
	for k in range(9):
		var m: float = (d0 + d1) * 0.5
		if _dans(pieces, o.lerp(q, m)):
			d1 = m
		else:
			d0 = m
	return o.lerp(q, d0)


func _bande(pts: PackedVector2Array, i0: int, i1: int, travers: Array, pieces: Array = []) -> Array:
	var verts: PackedVector3Array = PackedVector3Array()
	var uvs: PackedVector2Array = PackedVector2Array()
	var idx: PackedInt32Array = PackedInt32Array()
	var nt: int = travers.size()
	var bb: Rect2 = Rect2(pts[i0], Vector2.ZERO)
	for i in range(i0, i1 + 1):
		var a: Vector2 = pts[maxi(i - 1, 0)]
		var b: Vector2 = pts[mini(i + 1, pts.size() - 1)]
		var tg: Vector2 = (b - a).normalized()
		var nrm: Vector2 = Vector2(-tg.y, tg.x)
		var qs: PackedVector2Array = PackedVector2Array()
		for k in range(nt):
			qs.append(pts[i] + nrm * float(travers[k]))
		if not pieces.is_empty():
			# rangée dont l'axe est dans la pièce (bout de tronçon) : ramenée vers la rangée voisine, dehors
			if _dans(pieces, pts[i]):
				var dv: Vector2 = pts[clampi(i + (1 if i == i0 else -1), 0, pts.size() - 1)] - pts[i]
				var ax: Vector2 = _au_bord(pieces, pts[i] + dv, pts[i]) - pts[i]
				for k in range(nt):
					qs[k] += ax
			var mil: int = nt / 2
			for k in range(mil + 1, nt):
				qs[k] = _au_bord(pieces, qs[k - 1], qs[k])
			for k in range(mil - 1, -1, -1):
				qs[k] = _au_bord(pieces, qs[k + 1], qs[k])
		for k in range(nt):
			var q: Vector2 = qs[k]
			var base: float = _base(q.x, q.y)
			var h: float = hauteur(q.x, q.y, base)
			if is_nan(h):
				h = base
			var bord: bool = k == 0 or k == nt - 1 or i == i0 or i == i1
			verts.append(Vector3(q.x, h + (-0.02 if bord else LEVE), q.y))
			uvs.append(Vector2((q.x - ReliefDonnees.X_OUEST) / (ReliefDonnees.X_EST - ReliefDonnees.X_OUEST),
				(q.y - ReliefDonnees.Z_NORD) / (ReliefDonnees.Z_SUD - ReliefDonnees.Z_NORD)))
			bb = bb.expand(q)
	var nr: int = i1 - i0 + 1
	for r in range(nr - 1):
		for k2 in range(nt - 1):
			var p: int = r * nt + k2
			idx.append_array(PackedInt32Array([p, p + nt, p + 1, p + 1, p + nt, p + nt + 1]))
	n_sommets += verts.size()
	n_troncons += 1
	return [verts, uvs, idx, bb]


## Masque du relief de base sous les couloirs, en coordonnées d'axe : une bande par TKD dans une texture commune
## (L8, LONG_MASQUE colonnes le long de l'axe, LARG_MASQUE rangées en travers sur ±DEMI_MASQUE). Blanc là où le
## couloir est maillé, à MARGE_MASQUE en deçà de son bord (latéral et bouts des tronçons). Rend [Image, axes
## (origine x, z, direction x, z), dimensions (longueur, demi-largeur, v0, v1)].
const LONG_MASQUE: int = 4096
const LARG_MASQUE: int = 96
const DEMI_MASQUE: float = 24.0
const MARGE_MASQUE: float = 0.5
## (32 : une station de téléskis en a plus de 8 — à 8, le sol restait sous les traces suivantes : « on est sous
## terre entre deux couches », essai à l'écran d'une station relevée, 06/12/2026 ; même nombre dans le nuanceur)
const MAX_TKD: int = 32
## Rangées de l'atlas au plus (taille de texture admise partout, tablettes comprises).
const HAUT_ATLAS: int = 4096


## Toutes les traces ont leur bande, moins fine au-delà de 42 (74 aux Portes du Soleil : 0,87 m par rangée au lieu
## de 0,50) ; le nuanceur reçoit les MAX_TKD plus proches du joueur (proches).
func masque() -> Array:
	var nb: int = couloirs.size()
	if nb == 0:
		return []
	var larg: int = mini(LARG_MASQUE, floori(float(HAUT_ATLAS) / float(nb)))
	var img: Image = Image.create(LONG_MASQUE, larg * nb, false, Image.FORMAT_L8)
	var axes: Array = []
	var dims: Array = []
	for ic in range(nb):
		var c: Dictionary = couloirs[ic]
		var a: Vector2 = c["a"]
		var dirh: Vector2 = c["dir"]
		var L: float = c["L"]
		var lat_m: Vector2 = Vector2(-dirh.y, dirh.x)
		var pts: PackedVector2Array = c["pts"]
		var px_s: float = L / LONG_MASQUE
		var y0: int = ic * larg
		# (tracé à coudes : l'axe droit s'écarte de la trace, la bande s'élargit d'autant)
		var demi: float = DEMI_TRACE + TALUS - MARGE_MASQUE
		var demi_m: float = DEMI_MASQUE
		for q in pts:
			demi_m = maxf(demi_m, absf((q - a).dot(lat_m)) + demi + 1.0)
		var px_t: float = 2.0 * demi_m / larg
		axes.append(Vector4(a.x, a.y, dirh.x, dirh.y))
		dims.append(Vector4(L, demi_m, float(y0) / float(larg * nb), float(y0 + larg) / float(larg * nb)))
		var t_c: PackedFloat32Array = c["t"]
		for tr in c["troncons"]:
			# axe du couloir en coordonnées d'axe : (s, décalage en travers) aux points de la polyligne
			var i0: int = tr[0]
			var i1: int = tr[1]
			# (marge aux vrais bouts seulement : entre deux tronçons qui se suivent, une bande de relief restait en travers de
			# la tranchée, comme un pont de neige — vu le 21/12/2026)
			var bout0: bool = i0 == 0 or is_nan(t_c[i0])
			var bout1: bool = i1 == pts.size() - 1 or is_nan(t_c[i1])
			var s0: float = (pts[i0] - a).dot(dirh) + (PAS * 0.5 + MARGE_MASQUE if bout0 else 0.0)
			var s1: float = (pts[i1] - a).dot(dirh) - (PAS * 0.5 + MARGE_MASQUE if bout1 else 0.0)
			var j0: int = clampi(int(ceil(s0 / px_s)), 0, LONG_MASQUE - 1)
			var j1: int = clampi(int(floor(s1 / px_s)), 0, LONG_MASQUE - 1)
			var k: int = i0
			for j in range(j0, j1 + 1):
				var sj: float = (float(j) + 0.5) * px_s
				while k < i1 - 1 and (pts[k + 1] - a).dot(dirh) < sj:
					k += 1
				var sa: float = (pts[k] - a).dot(dirh)
				var sb: float = (pts[k + 1] - a).dot(dirh)
				var u: float = clampf((sj - sa) / maxf(sb - sa, 0.01), 0.0, 1.0)
				var xc: float = lerpf((pts[k] - a).dot(lat_m), (pts[k + 1] - a).dot(lat_m), u)
				var r0: int = clampi(int(ceil((xc - demi + demi_m) / px_t)), 0, larg - 1)
				# (rangées ENTIÈRES dans la trace : une rangée à cheval perçait le relief au-delà du maillage, une bande vide
				# de 40 cm se voyait le long de la trace)
				var r1: int = clampi(int(floor((xc + demi + demi_m) / px_t)) - 1, 0, larg - 1)
				if r1 >= r0:
					img.fill_rect(Rect2i(j, y0 + r0, 1, r1 - r0 + 1), Color.WHITE)
	return [img, axes, dims]


## Numéros des MAX_TKD traces les plus proches de p (distance au segment de leur axe), dans l'ordre des numéros.
static func proches(axes: Array, dims: Array, p: Vector2) -> Array:
	var ordre: Array = range(axes.size())
	if ordre.size() <= MAX_TKD:
		return ordre
	var dist: Array = ordre.map(func(i: int) -> float:
		var ax: Vector4 = axes[i]
		var a: Vector2 = Vector2(ax.x, ax.y)
		var u: Vector2 = Vector2(ax.z, ax.w)
		return (a + u * clampf((p - a).dot(u), 0.0, float(dims[i].x))).distance_squared_to(p))
	ordre.sort_custom(func(i: int, j: int) -> bool: return dist[i] < dist[j] if dist[i] != dist[j] else i < j)
	ordre = ordre.slice(0, MAX_TKD)
	ordre.sort()
	return ordre
