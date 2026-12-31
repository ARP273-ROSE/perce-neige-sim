extends RefCounted
## Téléphérique de l'écran de chargement : une seule courbe de câble, calculée, sur laquelle le chariot roule.
##
## Le porteur est tendu par un contrepoids (tension horizontale constante) : entre deux appuis il pend sous son propre
## poids et s'infléchit sous chacun des huit galets du chariot ; il quitte chaque sabot tangentiellement (l'angle de
## contact est cherché à chaque image). La cabine pend à l'axe du chariot : un vrai pendule, mû par l'accélération de cet
## axe. Le câble tracteur, lui, fait une boucle : poulie motrice en gare du bas, poulies de déviation, galets sous les
## sabots, poulie de renvoi en gare du haut ; il est tendu sur ces appuis comme un vrai fil.
## Une seule grandeur commande tout : `part`, de 0 à 1 — la barre, le pourcentage, les cabines et les poulies la lisent.
## Repère du dessin (1600 × 900, y vers le bas) ; 1 unité = 10 cm. Sans nœud : le banc s'en sert tel quel.

# Mêmes valeurs que outils/attente_objets.py (tests/test_ecran_attente.py les compare).
const ANCRE: Vector2 = Vector2(208.0, 612.0)
const PYLONE: Vector2 = Vector2(770.0, 392.0)
const SABOT_HAUT: Vector2 = Vector2(1180.0, 258.0)
const RAIL_FIN: float = 1306.0
const RAYON_PYLONE: float = 84.0
const RAYON_HAUT: float = 70.0
const GALETS: Array = [3.4, 10.2, 17.0, 23.8]
const CAISSE: float = 1.18
const SUSPENTE: float = 7.0
const SOL_BAS: float = 688.0
const SOL_HAUT: float = 345.0

const QUAI_BAS: float = 268.0            # x du chariot à quai
const QUAI_HAUT: float = 1240.0
const POIDS: float = 6.1e-4              # poids linéique / tension (ESTIMÉ : flèche à vide de 4 % de la portée)
const CHARGE: float = 0.078              # poids cabine + chariot / tension (ESTIMÉ)
const G: float = 98.1                    # 9,81 m/s²
const PENDULE: float = 57.0              # axe → centre de gravité : 5,7 m (ESTIMÉ)
const AMORTI: float = 0.20               # fraction de l'amortissement critique (amortisseurs de suspente, ESTIMÉ)
const ACCEL: float = 2.2                 # accélération transmise à la caisse, au plus (0,22 m/s²) : elle ne penche que de quelques degrés
const DOUX: float = 0.6                  # s : cette accélération s'établit progressivement
const SUIVI: Vector2 = Vector2(1.6, 6.0) # 1/s : souplesse quand l'écart à rattraper est petit, vivacité quand il est grand
const TROU: float = 0.35                 # s : après une image plus longue que cela, le mouvement reprend où il en était
const ARRIVEE: float = 0.55              # s : tout est prêt, la cabine finit son trajet dans ce temps…
const LEVEE: float = 0.7                 # … car l'écran se lève 0,7 s après (porte.gd) et n'attend jamais
const DEMI_CABLE: float = 1.0

# Câble tracteur : boucle motrice → déviation → ligne → déviation → renvoi tendu par son contrepoids, une voie de chaque côté
# des deux grandes poulies. Rayons à l'axe du câble. Les déviations sont données [voie proche, voie du fond], chacune
# dans le repère de sa voie ; les deux grandes poulies, dans celui du dessin.
const LOIN: Vector2 = Vector2(7.0, -7.0)            # deuxième voie, derrière la première
const POULIE: float = 18.0                          # 3,6 m de diamètre (ESTIMÉ)
const DEVIATION: float = 10.0                       # 2 m (ESTIMÉ)
const MOTRICE: Vector2 = Vector2(153.0, 662.0)
const TENDEUR: Vector2 = Vector2(1354.0, 298.0)
const DEV_BAS: Array = [Vector2(181.0, 631.0), Vector2(138.0, 639.0)]
const DEV_HAUT: Array = [Vector2(1326.0, 274.0), Vector2(1355.0, 274.0)]
const SOUS_SABOT: float = 8.8                       # le tracteur passe sous le porteur, sur des galets
const R_GALET: float = 3.0                          # galets du chariot
const R_SUPPORT: float = 2.4                        # galets de support du tracteur
const DEMI_TRACTEUR: float = 0.45
const GALETS_PYLONE: Array = [-0.66, -0.57, -0.48, -0.39, -0.30, -0.21, -0.12, -0.03, 0.06]      # angles sur le sabot
const GALETS_HAUT: Array = [-0.58, -0.48, -0.38, -0.28, -0.18, -0.08, 0.02]
const POIDS_TRACTEUR: float = 9.1e-4                # poids linéique / tension : il pend plus que le porteur (ESTIMÉ)
const ATTACHE: float = 5.0                          # sous le porteur, au chariot

var part: float = 0.0                    # part du trajet accomplie : LA grandeur affichée (barre, pourcentage) et jouée
var s: float = 0.0                       # chemin parcouru depuis le quai du bas : part × trajet
var v: float = 0.0
var _acc: float = 0.0
var _acc_b: float = 0.0
var angle: float = 0.0                   # balancement de la cabine (rad)
var angle_b: float = 0.0                 # celui de l'autre cabine, qui descend quand celle-ci monte (va-et-vient)
var _w: float = 0.0
var _wb: float = 0.0
var _t: float = 0.0
var _f1: float = 0.0                     # les deux premiers étages du suivi (le troisième est `part`)
var _f2: float = 0.0
var _vif: float = 1.6
var _fin: float = -1.0                   # temps écoulé depuis que tout est prêt
var _fin_de: Vector3 = Vector3.ZERO      # part et vitesse à ce moment-là, durée de l'arrivée
var _image: float = 0.0                  # durée de l'image précédente
var _contacts_bas: Array = [-0.2, -0.2]  # angle où le tracteur quitte chaque déviation (0 au sommet)
var _contacts_haut: Array = [0.0, 0.0]
var long_totale: float = 1.0

# courbe en cours : portée 1, sabot du pylône, portée 2, sabot du haut, rail
var _charges: PackedFloat64Array = PackedFloat64Array()
var _a1: float = -0.5                    # angles de contact sur les sabots (0 au sommet)
var _a2: float = -0.1
var _a3: float = -0.4
var _p1: Array = []                      # [xa, ya, xb, yb, somme des charges…]
var _p2: Array = []
var _table_s: PackedFloat64Array = PackedFloat64Array()   # à vide : chemin → x, tous les PAS_TABLE
var _table_c: PackedFloat64Array = PackedFloat64Array()   # cosinus de la pente au même endroit
var _dx_table: float = 1.0


func _init() -> void:
	tendre(PackedFloat64Array())
	var n: int = 480
	_dx_table = (QUAI_HAUT - QUAI_BAS) / n
	var l: float = 0.0
	for i in range(n + 1):
		var p: float = pente(QUAI_BAS + _dx_table * i)
		var c: float = 1.0 / sqrt(1.0 + p * p)
		if i > 0:
			l += _dx_table * 0.5 * (1.0 / c + 1.0 / _table_c[i - 1])
		_table_s.append(l)
		_table_c.append(c)
	long_totale = l


# --- câble -------------------------------------------------------------------------------------------------------------

## Portée d'un appui à l'autre : garde ce qu'il faut pour l'évaluer partout.
func _portee(a: Vector2, b: Vector2) -> Array:
	var dans: PackedFloat64Array = PackedFloat64Array()
	var g: float = 0.0
	var d: float = 0.0
	for x in _charges:
		if x > a.x and x < b.x:
			dans.append(x)
			g += b.x - x
			d += x - a.x
	var l: float = b.x - a.x
	var corde: float = (b.y - a.y) / l
	var p: float = CHARGE / 8.0 / l
	# [xa, ya, xb, corde, poids par unité horizontale, charges, p·Σ(xb − xi), p·Σ(xi − xa), p]
	return [a.x, a.y, b.x, corde, POIDS * sqrt(1.0 + corde * corde), dans, p * g, p * d, p]


static func _y(q: Array, x: float) -> float:
	var u: float = x - float(q[0])
	var w: float = float(q[2]) - x
	var y: float = float(q[1]) + float(q[3]) * u + float(q[4]) * 0.5 * u * w
	var c: PackedFloat64Array = q[5]
	if c.is_empty():
		return y
	if x <= c[0]:
		return y + u * float(q[6])
	if x >= c[c.size() - 1]:
		return y + w * float(q[7])
	for xi in c:
		y += float(q[8]) * minf(u * (float(q[2]) - xi), (xi - float(q[0])) * w)
	return y


static func _pente(q: Array, x: float) -> float:
	var p: float = float(q[3]) + float(q[4]) * (0.5 * (float(q[0]) + float(q[2])) - x)
	var c: PackedFloat64Array = q[5]
	for xi in c:
		if absf(x - xi) < 1e-6:
			p += float(q[8]) * 0.5 * ((float(q[2]) - xi) - (xi - float(q[0])))
		else:
			p += float(q[8]) * ((float(q[2]) - xi) if x < xi else -(xi - float(q[0])))
	return p


static func _sur(sommet: Vector2, r: float, a: float) -> Vector2:
	return sommet + Vector2(r * sin(a), r * (1.0 - cos(a)))


## Tend le câble sous ces charges (x des galets, croissants) : angles de contact par approximations successives.
func tendre(charges: PackedFloat64Array) -> void:
	_charges = charges
	for _i in range(6):
		_p1 = _portee(ANCRE, _sur(PYLONE, RAYON_PYLONE, _a1))
		_p2 = _portee(_sur(PYLONE, RAYON_PYLONE, _a2), _sur(SABOT_HAUT, RAYON_HAUT, _a3))
		var b1: float = atan(float(_p1[3]) - float(_p1[4]) * 0.5 * (float(_p1[2]) - float(_p1[0])) - float(_p1[7]))
		var b2: float = atan(float(_p2[3]) + float(_p2[4]) * 0.5 * (float(_p2[2]) - float(_p2[0])) + float(_p2[6]))
		var b3: float = atan(float(_p2[3]) - float(_p2[4]) * 0.5 * (float(_p2[2]) - float(_p2[0])) - float(_p2[7]))
		var ecart: float = absf(b1 - _a1) + absf(b2 - _a2) + absf(b3 - _a3)
		_a1 = b1
		_a2 = maxf(b2, b1)
		_a3 = minf(b3, 0.0)
		if ecart < 1e-6:
			break


## Hauteur (y) de l'axe du câble à l'abscisse x.
func hauteur(x: float) -> float:
	if x <= float(_p1[2]):
		return _y(_p1, x)
	if x < float(_p2[0]):
		var d: float = x - PYLONE.x
		return PYLONE.y + RAYON_PYLONE - sqrt(RAYON_PYLONE * RAYON_PYLONE - d * d)
	if x <= float(_p2[2]):
		return _y(_p2, x)
	if x < SABOT_HAUT.x:
		var e: float = x - SABOT_HAUT.x
		return SABOT_HAUT.y + RAYON_HAUT - sqrt(RAYON_HAUT * RAYON_HAUT - e * e)
	return SABOT_HAUT.y


func pente(x: float) -> float:
	if x <= float(_p1[2]):
		return _pente(_p1, x)
	if x < float(_p2[0]):
		var d: float = x - PYLONE.x
		return d / sqrt(RAYON_PYLONE * RAYON_PYLONE - d * d)
	if x <= float(_p2[2]):
		return _pente(_p2, x)
	if x < SABOT_HAUT.x:
		var e: float = x - SABOT_HAUT.x
		return e / sqrt(RAYON_HAUT * RAYON_HAUT - e * e)
	return 0.0


func point(x: float) -> Vector2:
	return Vector2(x, hauteur(x))


## Tracé du câble, serré là où il tourne (sabots, chariot).
func trace() -> PackedVector2Array:
	var xs: PackedFloat64Array = PackedFloat64Array()
	for i in range(31):
		xs.append(lerpf(ANCRE.x, float(_p1[2]), i / 30.0))
	for i in range(1, 11):
		xs.append(lerpf(float(_p1[2]), float(_p2[0]), i / 10.0))
	for i in range(1, 25):
		xs.append(lerpf(float(_p2[0]), float(_p2[2]), i / 24.0))
	for i in range(1, 9):
		xs.append(lerpf(float(_p2[2]), SABOT_HAUT.x, i / 8.0))
	xs.append(RAIL_FIN)
	xs.append_array(_charges)
	xs.sort()
	var p: PackedVector2Array = PackedVector2Array()
	for x in xs:
		if p.is_empty() or x - p[p.size() - 1].x > 0.05:
			p.append(point(x))
	return p


# --- chariot -------------------------------------------------------------------------------------------------------------

func x_du_chemin(l: float) -> float:
	var c: float = clampf(l, 0.0, long_totale)
	var i: int = clampi(_table_s.bsearch(c) - 1, 0, _table_s.size() - 2)
	return QUAI_BAS + _dx_table * (i + (c - _table_s[i]) / maxf(_table_s[i + 1] - _table_s[i], 1e-9))


func _cos_du_chemin(l: float) -> float:
	var q: float = clampf((x_du_chemin(l) - QUAI_BAS) / _dx_table, 0.0, _table_c.size() - 1.0)
	var i: int = mini(int(q), _table_c.size() - 2)
	return lerpf(_table_c[i], _table_c[i + 1], q - i)


## Abscisse à la distance d (signée) de x le long du câble.
func _le_long(x: float, d: float) -> float:
	var p: float = pente(x)
	var m: float = pente(x + 0.5 * d / sqrt(1.0 + p * p))
	return x + d / sqrt(1.0 + m * m)


## Pose le chariot au chemin l et retend le câble sous lui. → points de contact des huit galets.
func poser(l: float) -> PackedVector2Array:
	var x: float = x_du_chemin(l)
	var xs: PackedFloat64Array = PackedFloat64Array()
	for tour in range(2):
		xs = PackedFloat64Array()
		for i in range(3, -1, -1):
			xs.append(_le_long(x, -float(GALETS[i])))
		for i in range(4):
			xs.append(_le_long(x, float(GALETS[i])))
		tendre(xs)
	var c: PackedVector2Array = PackedVector2Array()
	for q in xs:
		c.append(point(q))
	return c


## Repères des pièces du chariot, posées sur le câble : 4 paires de galets, 2 balanciers, le châssis (son origine est
## l'axe de la suspente). Chaque pièce ne tient que par les deux qui la portent.
static func pieces(contacts: PackedVector2Array) -> Array:
	var r: Array = []
	for i in range(4):
		r.append(_entre(contacts[2 * i], contacts[2 * i + 1], DEMI_CABLE))
	for i in range(2):
		r.append(_entre((r[2 * i] as Transform2D).origin, (r[2 * i + 1] as Transform2D).origin, 0.0))
	r.append(_entre((r[4] as Transform2D).origin, (r[5] as Transform2D).origin, 0.0))
	return r


static func _entre(a: Vector2, b: Vector2, dessus: float) -> Transform2D:
	var d: Vector2 = (b - a).normalized()
	return Transform2D(d.angle(), (a + b) * 0.5 + Vector2(d.y, -d.x) * dessus)


# --- câble tracteur ----------------------------------------------------------------------------------------------------------

## Axes des galets de support d'un sabot, et points où le tracteur s'y pose.
static func galets_support(sommet: Vector2, r: float, angles: Array, au_cable: bool) -> PackedVector2Array:
	var p: PackedVector2Array = PackedVector2Array()
	var q: float = r - SOUS_SABOT - (0.0 if au_cable else DEMI_TRACTEUR + R_SUPPORT)
	for a in angles:
		p.append(sommet + Vector2(q * sin(a), r - q * cos(a)))
	return p


## Fil pesant tendu entre deux points par-dessus des galets : l'enveloppe des appuis, une fois sa flèche retirée (entre deux
## appuis, y + ½·poids·x² est une droite). Rend les seuls appuis touchés.
static func _tendu(a: Vector2, appuis: PackedVector2Array, b: Vector2) -> PackedVector2Array:
	var h: PackedVector2Array = PackedVector2Array()
	var tous: PackedVector2Array = PackedVector2Array([a])
	for q in appuis:
		if q.x > a.x + 0.5 and q.x < b.x - 0.5:
			tous.append(q)
	tous.append(b)
	for q in tous:
		var z: Vector2 = Vector2(q.x, q.y + 0.5 * POIDS_TRACTEUR * q.x * q.x)
		while h.size() > 1:
			var u: Vector2 = h[h.size() - 1] - h[h.size() - 2]
			if u.x * (z.y - h[h.size() - 1].y) - u.y * (z.x - h[h.size() - 1].x) > 0.0:
				break
			h.remove_at(h.size() - 1)
		h.append(z)
	return h


static func _pente_z(a: Vector2, b: Vector2, x: float) -> float:
	return (b.y - a.y) / (b.x - a.x) - POIDS_TRACTEUR * x


static func _arc(p: PackedVector2Array, centre: Vector2, r: float, a0: float, a1: float) -> void:
	var n: int = maxi(int(ceilf(absf(a1 - a0) / 0.16)), 1)
	for i in range(n + 1):
		var a: float = lerpf(a0, a1, float(i) / n)
		p.append(centre + Vector2(r * sin(a), -r * cos(a)))


## Tracé du brin de la voie k (0 : la nôtre), du bas de la poulie motrice au bas de la poulie de renvoi, le chariot tenu en
## `attache`. Tangent partout aux poulies : l'angle de contact se déduit de la pente du fil.
func tracteur(k: int, attache: Vector2) -> PackedVector2Array:
	var gauche: PackedVector2Array = galets_support(PYLONE, RAYON_PYLONE, GALETS_PYLONE, true)
	gauche.append_array(galets_support(SABOT_HAUT, RAYON_HAUT, GALETS_HAUT, true))
	var db: Vector2 = DEV_BAS[k]
	var dh: Vector2 = DEV_HAUT[k]
	var avant: PackedVector2Array = PackedVector2Array()
	var apres: PackedVector2Array = PackedVector2Array()
	for _i in range(4):
		var ab: float = _contacts_bas[k]
		var ah: float = _contacts_haut[k]
		avant = _tendu(db + Vector2(sin(ab), -cos(ab)) * DEVIATION, gauche, attache)
		apres = _tendu(attache, gauche, dh + Vector2(sin(ah), -cos(ah)) * DEVIATION)
		_contacts_bas[k] = atan(_pente_z(avant[0], avant[1], avant[0].x))
		_contacts_haut[k] = atan(_pente_z(apres[apres.size() - 2], apres[apres.size() - 1], apres[apres.size() - 1].x))
		if absf(_contacts_bas[k] - ab) + absf(_contacts_haut[k] - ah) < 1e-4:
			break
	var dec: Vector2 = LOIN if k == 1 else Vector2.ZERO
	var p: PackedVector2Array = PackedVector2Array()
	var cote: float = 1.0 if k == 0 else -1.0                # notre brin descend à droite de la motrice, à gauche du renvoi
	_arc(p, MOTRICE - dec, POULIE, cote * PI, cote * PI * 0.5)
	_arc(p, db, DEVIATION, -PI * 0.5, _contacts_bas[k])
	for h in [avant, apres]:
		for i in range((h as PackedVector2Array).size() - 1):
			var a: Vector2 = h[i]
			var b: Vector2 = h[i + 1]
			var n: int = clampi(int((b.x - a.x) / 22.0), 1, 24)
			for j in range(1, n + 1):
				var z: Vector2 = a.lerp(b, float(j) / n)
				p.append(Vector2(z.x, z.y - 0.5 * POIDS_TRACTEUR * z.x * z.x))
	_arc(p, dh, DEVIATION, _contacts_haut[k], PI * 0.5)
	_arc(p, TENDEUR - dec, POULIE, -cote * PI * 0.5, -cote * PI)
	return p


# --- mouvement -------------------------------------------------------------------------------------------------------------

## Suit `cible` (0 à 1) pendant duree secondes. Trois retards successifs : la part ne recule jamais, ne dépasse jamais la
## cible, et sa vitesse est continue ; le résultat ne dépend pas du nombre d'images. Quand tout est prêt (cible = 1), la
## cabine finit son trajet en ARRIVEE, à temps pour la levée de l'écran, même à trois images par seconde.
func avancer(cible: float, duree: float) -> void:
	var suivante: float = minf(duree, _image if _image > 0.0 else duree)    # (un trou isolé n'annonce pas une machine lente)
	_image = duree
	if _fin >= 0.0:
		_pas(cible, minf(duree, 3.0))
	else:
		_pas(cible, minf(duree, TROU))
		if cible >= 1.0:
			_fin = 0.0
			_fin_de = Vector3(part, v / long_totale, ARRIVEE)
			if _fin_de.y > 1e-6:
				_fin_de.z = minf(ARRIVEE, 2.0 * (1.0 - part) / _fin_de.y)
	if _fin >= 0.0 and _fin + suivante >= LEVEE - 0.02:
		part = 1.0                       # (dernière image avant la levée)
		v = 0.0
	s = part * long_totale


## Part et vitesse à l'instant t de l'arrivée : partie avec sa vitesse, elle se pose sans choc.
func _arriver(t: float) -> Vector2:
	var d: float = 1.0 - _fin_de.x
	if t >= _fin_de.z or d <= 0.0:
		return Vector2(1.0, 0.0)
	var u: float = t / _fin_de.z
	var w: float = _fin_de.y * _fin_de.z
	var c3: float = 10.0 * d - 6.0 * w
	var c4: float = -15.0 * d + 8.0 * w
	var c5: float = 6.0 * d - 3.0 * w
	return Vector2(_fin_de.x + u * (w + u * u * (c3 + u * (c4 + u * c5))), (w + u * u * (3.0 * c3 + u * (4.0 * c4 + u * 5.0 * c5))) / _fin_de.z)


func _pas(cible: float, duree: float) -> void:
	if duree <= 1e-6:
		return
	var n: int = int(ceilf(duree * 60.0))
	var h: float = duree / n
	var but: float = clampf(cible, 0.0, 1.0)
	for _i in range(n):
		_t += h
		var v0: float = v
		var c0: float = _cos_du_chemin(s)
		var b0: float = _cos_du_chemin(long_totale - s)
		if _fin >= 0.0:
			_fin += h
			var r: Vector2 = _arriver(_fin)
			part = clampf(r.x, part, 1.0)
			v = maxf(r.y, 0.0) * long_totale
		elif but > part:
			_vif += (lerpf(SUIVI.x, SUIVI.y, smoothstep(0.02, 0.22, but - part)) - _vif) * (1.0 - exp(-4.0 * h))
			var q: float = _vif * h
			var e: float = exp(-q)
			var d1: float = maxf(but - _f1, 0.0)
			var d2: float = but - _f2
			var d3: float = but - part
			_f1 = but - d1 * e
			_f2 = maxf(_f2, but - (d2 + q * d1) * e)
			part = clampf(but - (d3 + q * d2 + 0.5 * q * q * d1) * e, part, 1.0)
			v = _vif * maxf(_f2 - part, 0.0) * long_totale
		else:
			v = 0.0
		s = part * long_totale
		# accélération horizontale de l'axe de chaque cabine, bornée : le voyage est accéléré, la caisse doit rester droite
		var k: float = 1.0 - exp(-h / DOUX)
		_acc += (clampf((v * _cos_du_chemin(s) - v0 * c0) / h, -ACCEL, ACCEL) - _acc) * k
		_acc_b += (clampf(-(v * _cos_du_chemin(long_totale - s) - v0 * b0) / h, -ACCEL, ACCEL) - _acc_b) * k
		# vent léger, nul à quai où la cabine est guidée
		var libre: float = smoothstep(0.0, 45.0, minf(s, long_totale - s))
		var am: float = 2.0 * lerpf(0.6, AMORTI, libre) * sqrt(G / PENDULE)
		var vent: float = libre * 0.014 * (sin(0.83 * _t) + 0.6 * sin(2.17 * _t + 1.0))
		var vent_b: float = libre * 0.014 * (sin(0.79 * _t + 2.0) + 0.6 * sin(2.05 * _t))
		_w += (-(G / PENDULE) * sin(angle) + _acc / PENDULE * cos(angle) + vent - am * _w) * h
		angle += _w * h
		_wb += (-(G / PENDULE) * sin(angle_b) + _acc_b / PENDULE * cos(angle_b) + vent_b - am * _wb) * h
		angle_b += _wb * h
