extends RefCounted
## Téléphérique de l'écran de chargement : une seule courbe de câble, calculée, sur laquelle le chariot roule.
##
## Le porteur est tendu par un contrepoids (tension horizontale constante) : entre deux appuis il pend sous son propre
## poids et s'infléchit sous chacun des huit galets du chariot ; il quitte chaque sabot tangentiellement (l'angle de
## contact est cherché à chaque image). La cabine pend à l'axe du chariot : un vrai pendule, mû par l'accélération de cet
## axe. Repère du dessin (1600 × 900, y vers le bas) ; 1 unité = 10 cm. Sans nœud : le banc s'en sert tel quel.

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
const ACCEL: float = 4.0                 # accélération (0,4 m/s²) : la caisse ne penche que de deux degrés et demi
const VITESSE_SABOT: float = 25.0        # ralentissement au passage d'un sabot (2,5 m/s)
const AVANCE: float = 1.18               # la cabine vise un peu plus loin que la barre : elle est à quai quand tout est prêt
const DOUCEUR: float = 1.2               # s : l'effort de la machine s'établit progressivement
const DEMI_CABLE: float = 1.0

var s: float = 0.0                       # chemin parcouru depuis le quai du bas
var v: float = 0.0
var _acc: float = 0.0
var angle: float = 0.0                   # balancement de la cabine (rad)
var angle_b: float = 0.0                 # celui de l'autre cabine, qui descend quand celle-ci monte (va-et-vient)
var _w: float = 0.0
var _wb: float = 0.0
var _t: float = 0.0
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
var _sabots: Array = []                  # chemins [début, fin] où la vitesse est réduite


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
	# passages de sabot, pour l'une ou l'autre cabine (elles sont sur la même boucle de câble tracteur)
	for z in [Vector2(720.0, 800.0), Vector2(1150.0, 1185.0)]:
		var a: float = _table_s[int((z.x - QUAI_BAS) / _dx_table)]
		var b: float = _table_s[int((z.y - QUAI_BAS) / _dx_table)]
		_sabots.append(Vector2(a, b))
		_sabots.append(Vector2(l - b, l - a))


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


# --- mouvement -------------------------------------------------------------------------------------------------------------

## Avance vers `cible` (0 à 1) pendant duree secondes, par petits pas : le mouvement est le même que les images
## arrivent toutes les 16 ms ou par à-coups de 300 ms.
func avancer(cible: float, duree: float) -> void:
	var reste: float = minf(duree, 3.0)
	var but: float = clampf(cible * AVANCE, 0.0, 1.0) * long_totale
	while reste > 1e-5:
		var h: float = minf(reste, 1.0 / 60.0)
		reste -= h
		_t += h
		var d: float = maxf(but - s, 0.0)
		var c0: float = _cos_du_chemin(s)
		var b0: float = _cos_du_chemin(long_totale - s)
		var v0: float = v
		var voulue: float = minf(0.4 * d, 0.75 * sqrt(2.0 * ACCEL * d))
		for z in _sabots:
			if s < z.y:
				voulue = minf(voulue, sqrt(VITESSE_SABOT * VITESSE_SABOT + 1.5 * ACCEL * maxf(z.x - s, 0.0)))
		_acc += (clampf((voulue - v) / 0.8, -ACCEL, ACCEL) - _acc) * (1.0 - exp(-h / DOUCEUR))
		v = maxf(v + _acc * h, 0.0)
		# (la barre s'arrête : la cabine finit de ralentir, un peu au-delà s'il le faut — jamais d'arrêt net, sauf au quai)
		s += 0.5 * (v0 + v) * h
		if s >= long_totale:
			s = long_totale
			v = 0.0
			_acc = 0.0
		# accélération horizontale de l'axe de chaque cabine
		var ax: float = (v * _cos_du_chemin(s) - v0 * c0) / h
		var bx: float = -(v * _cos_du_chemin(long_totale - s) - v0 * b0) / h
		# vent léger, nul à quai où la cabine est guidée
		var libre: float = smoothstep(0.0, 45.0, minf(s, long_totale - s))
		var am: float = 2.0 * lerpf(0.6, AMORTI, libre) * sqrt(G / PENDULE)
		var vent: float = libre * 0.014 * (sin(0.83 * _t) + 0.6 * sin(2.17 * _t + 1.0))
		var vent_b: float = libre * 0.014 * (sin(0.79 * _t + 2.0) + 0.6 * sin(2.05 * _t))
		_w += (-(G / PENDULE) * sin(angle) + ax / PENDULE * cos(angle) + vent - am * _w) * h
		angle += _w * h
		_wb += (-(G / PENDULE) * sin(angle_b) + bx / PENDULE * cos(angle_b) + vent_b - am * _wb) * h
		angle_b += _wb * h
