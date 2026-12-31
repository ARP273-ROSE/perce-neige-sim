class_name TractionTeleski
extends RefCounted
## Skieur tiré par une perche de téléski : équilibre et démarrage calculés, rien d'imposé (21/12/2026).
##
## Inconnue : x, écart horizontal pince − skieur, et vs, sa vitesse horizontale. Le long de la pente (angle α) :
##       m·a = T·cos(θ − α) − m·g·sin α − μ·N,   N = m·g·cos α − T·sin(θ − α)  (≥ 0)
## T : traction de l'agrès selon la droite appui → pince, d'angle θ avec l'horizontale ; l'appui (rondelle, archet) est
## à RETRAIT derrière le skieur, à la hauteur des fesses : c'est lui la référence, la longueur s'en déduit. Une perche courte
## tire plus à la verticale : le skieur décroche vers l'arrière jusqu'à ce que la corde, plus longue et plus couchée,
## porte son poids ; l'angle sort de cet équilibre (pente forte : perche couchée ; plat : perche redressée).
##   - Enrouleur (TKE, archets) : ressort spiral F0 + K·l (l : corde sortie), frein du tambour C·l' au déroulement (départ
##     sans à-coup) et au rappel, butée raide à la fin de la corde.
##   - Débrayable (TKD) : canne télescopique (ressort doux et amortisseur) jusqu'à sa pleine longueur, puis ressort à spires
##     jointives (raide), puis butée.
## Aucune notice constructeur publique trouvée : toutes les constantes sont ESTIMÉES, réglées pour des tractions de 100 à
## 900 N. Pas interne de 8 ms : même mouvement à 30 et à 120 images par seconde.

const G: float = 9.81
const MASSE: float = 80.0               # kg par skieur équipé
const MU: float = 0.05                  # neige damée (glisse courante : 0,03 à 0,10)
const RETRAIT: float = 0.12             # m, appui derrière le milieu du bassin
const HAUTEUR: float = 0.64             # m, appui au-dessus de la neige (sous les fesses, position de glisse)
const PAS: float = 0.008
# enrouleur
const F0_TKE: float = 60.0              # N, corde rentrée
const K_TKE: float = 150.0              # N/m
const C_TKE: float = 160.0              # N·s/m, frein du tambour
const COURSE_TKE: float = 8.0           # m de corde
## Au-delà (creux profond sous une longue portée) : le tambour glisse, la traction reste sous ce qui décollerait le
## skieur de la neige ; part de son poids portée au plus par la corde, atteinte en 0,5 m (ESTIMÉ).
const PORTE_TKE: float = 0.9
const CORDE_TKE: float = 15.0           # m, corde dessinée au plus dans ce cas
const K_BUTEE: float = 6000.0
# canne et ressort du débrayable
const F0_TKD: float = 30.0
const K_TKD: float = 170.0
const C_TKD: float = 170.0
const K_RESSORT: float = 1500.0
const V_CONTACT: float = 1.0            # m/s au plus, recul du skieur poussé par le tube (ESTIMÉ)
const COT_CONTACT: float = 0.80         # perche rigide contre l'avant du corps : 51° au plus sur l'horizontale

var x: float = 0.0
var vs: float = 0.0
var tension: float = 0.0
var longueur: float = 0.0               # corde sortie (enrouleur) ou articulation → assiette (débrayable)
var image: int = -10
var pret: bool = false
## Débrayable : œil du levier, où tire la perche (m vers l'avant de la pince, m sous elle) : le levier reste d'équerre avec
## le câble, seuls les anneaux et la perche s'alignent sur l'effort.
var oeil: Vector2 = Vector2.ZERO


## Longueur (corde sortie, ou canne) pour une distance pince → appui.
static func longueur_de(dist: float, tkd: bool) -> float:
	return dist - (VehiculeRemontee.TKD_ATTACHE if tkd else VehiculeRemontee.TKE_REPOS + VehiculeRemontee.TKE_PERCHE)


static func longueur_max(tkd: bool) -> float:
	return 3.25 * VehiculeRemontee.PERCHE_TKD_MAX + VehiculeRemontee.TKD_RESSORT_ETIRE if tkd else COURSE_TKE


static func traction(l: float, dl: float, tkd: bool) -> float:
	var f: float
	if tkd:
		var e: float = l - VehiculeRemontee.TKD_REPOS
		if e <= 0.0:
			return 0.0
		var plein: float = 3.25 * VehiculeRemontee.PERCHE_TKD_MAX - VehiculeRemontee.TKD_REPOS
		f = F0_TKD + K_TKD * minf(e, plein) + K_RESSORT * maxf(e - plein, 0.0) + K_BUTEE * maxf(l - longueur_max(true), 0.0)
		return maxf(f + C_TKD * dl * clampf(e / 0.3, 0.0, 1.0), 0.0)
	if l <= 0.0:
		return 0.0
	f = F0_TKE + K_TKE * minf(l, COURSE_TKE)
	return maxf(f + C_TKE * dl * clampf(l / 0.3, 0.0, 1.0), 0.0)


## Écart le plus petit que permettent l'agrès et le corps : canne débrayable à sa longueur de repos, tube contre le corps
## (sans dépasser ce que la canne tirée à fond peut atteindre).
static func x_mini(dy: float, tkd: bool, o: Vector2 = Vector2.ZERO) -> float:
	if not tkd:
		return 0.0
	dy -= o.y
	var l0: float = VehiculeRemontee.TKD_REPOS + VehiculeRemontee.TKD_ATTACHE - o.length()
	var lm: float = longueur_max(true) + VehiculeRemontee.TKD_ATTACHE - o.length() - 0.03
	var c: float = minf(dy * COT_CONTACT, sqrt(maxf(lm * lm - dy * dy, 0.0)))
	return maxf(maxf(sqrt(maxf(l0 * l0 - dy * dy, 0.0)), c) - RETRAIT - o.x, 0.0)


## [somme des forces le long de la pente (N), traction, longueur, cos α], skieur en mouvement ; `n` skieurs.
static func bilan(xa: float, dy: float, dl: float, pente: float, tkd: bool, n: int, o: Vector2 = Vector2.ZERO) -> Array:
	xa += o.x
	dy -= o.y
	var dist: float = maxf(sqrt(xa * xa + dy * dy), 0.01)
	var l: float = longueur_de(dist + o.length(), tkd)
	var t: float = traction(l, dl, tkd)
	var c: float = 1.0 / sqrt(1.0 + pente * pente)
	var s: float = pente * c
	var m: float = MASSE * n
	if not tkd and l > COURSE_TKE:
		var porte: float = PORTE_TKE * m * G * dist / maxf(dy, 0.5)
		t = minf(t, lerpf(maxf(t, porte), porte, clampf((l - COURSE_TKE) / 0.5, 0.0, 1.0)))
	var le_long: float = t * (xa * c + dy * s) / dist
	var nor: float = maxf(m * G * c - t * (dy * c - xa * s) / dist, 0.0)
	return [le_long - m * G * s - MU * nor, t, l, c]


## Équilibre établi (perche rencontrée en ligne, déjà tirée) : par dichotomie. dy0 : pince au-dessus de l'appui s'il
## était juste sous elle (x = 0) ; le sol descend de `pente` par mètre vers l'arrière.
func etablir(dy0: float, pente: float, vc: float, tkd: bool, n: int) -> void:
	var np: RefCounted = LigneRemontee.PerchesNatives.outil()
	if np != null:
		x = np.etablir(dy0, pente, tkd, n, oeil)
		vs = maxf(vc, 0.0)
		pret = true
		return
	var a: float = 0.0
	var b: float = 12.0
	for _k in range(24):
		var m: float = (a + b) * 0.5
		if float(bilan(m + RETRAIT, dy0 + pente * m, 0.0, pente, tkd, n, oeil)[0]) < 0.0:
			a = m
		else:
			b = m
	x = maxf(b, x_mini(dy0 + pente * b, tkd, oeil))
	vs = maxf(vc, 0.0)
	pret = true


## Départ : skieur arrêté à `x0` derrière la pince.
func partir(x0: float) -> void:
	x = x0
	vs = 0.0
	pret = true


## Avance de dt : pince à (vc, vyc) m/s (horizontale, verticale), à dy au-dessus de l'appui, sol de pente `pente`.
func pas(dt: float, vc: float, vyc: float, dy: float, pente: float, tkd: bool, n: int = 1) -> void:
	if dt <= 0.0:
		return
	var nat: RefCounted = LigneRemontee.PerchesNatives.outil()
	if nat != null:
		var e: PackedFloat64Array = nat.pas_traction(x, vs, oeil, dt, vc, vyc, dy, pente, tkd, n)
		x = e[0]
		vs = e[1]
		tension = e[2]
		longueur = e[3]
		return
	var np: int = clampi(int(ceil(dt / PAS)), 1, 32)
	var h: float = dt / np
	var d: float = dy
	var m: float = MASSE * n
	for _k in range(np):
		var xa: float = x + RETRAIT
		var xo: float = xa + oeil.x
		var yo: float = d - oeil.y
		var dist: float = maxf(sqrt(xo * xo + yo * yo), 0.01)
		var dl: float = (xo * (vc - vs) + yo * (vyc - pente * vs)) / dist
		var r: Array = bilan(xa, d, dl, pente, tkd, n, oeil)
		tension = r[1]
		longueur = r[2]
		var acc: float = float(r[0]) / m * float(r[3])
		if vs <= 0.0 and acc < 0.0:
			acc = 0.0                    # (à l'arrêt, carres prises : il ne recule pas)
		vs = maxf(vs + clampf(acc, -12.0, 12.0) * h, 0.0)
		x = x + (vc - vs) * h
		d += (vyc - pente * vs) * h
		var xm: float = x_mini(d, tkd, oeil)
		if x < xm:
			# tube contre le corps : il le repousse vers l'arrière (câble qui monte, skieur qui rattrape la pince)
			var x1: float = minf(xm, x + V_CONTACT * h)
			vs = maxf(minf(vs, vc - (x1 - x) / h), 0.0)
			x = x1
		x = maxf(x, 0.0)
