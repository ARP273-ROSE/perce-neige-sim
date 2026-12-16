class_name EntrainementCable
extends RefCounted
## Entraînement par câble élastique, en GDScript : même modèle et même calcul que la brique commune du cœur
## (crates/cimes-coeur/src/entrainement.rs, classe CimesEntrainement du module), pour les plates-formes sans le module
## (page web, moteur sans bibliothèque). Mêmes fonctions, mêmes résultats (flottants GDScript en double précision) :
## tests/test_entrainement_cable.py compare les deux formules.
##
## La poulie motrice impose son mouvement ; le véhicule pend à son brin, ressort de raideur k = EA / L, et s'en écarte
## quand elle accélère :  m·x'' = −k·x − c·x' − m·a_poulie,  c = 2ζ·√(k·m). Le pas est intégré EXACTEMENT
## (oscillateur amorti sous accélération constante sur le pas) : stable et identique quelle que soit la cadence.

## Longueur de brin en dessous de laquelle le câble est tenu pour rigide (m).
const LONGUEUR_MIN: float = 1.0
const VEHICULES_MAX: int = 4096

var _ea: float = 0.0
var _zeta: float = 0.0
var _ea_retour: float = 0.0
var _x: PackedFloat64Array = PackedFloat64Array()
var _v: PackedFloat64Array = PackedFloat64Array()


## L'entraînement du module (CimesEntrainement) s'il est là, sinon celui-ci : mêmes fonctions.
static func creer() -> RefCounted:
	if ClassDB.class_exists(&"CimesEntrainement"):
		var r: RefCounted = ClassDB.instantiate(&"CimesEntrainement")
		if r != null:
			return r
	return EntrainementCable.new()


## Un pas exact de l'oscillateur amorti de pulsation `w` (rad/s), amortissement réduit `zeta`, sous l'accélération
## `a` (forçage −a, m/s²) constante pendant `dt` (s) : [écart, vitesse de l'écart], en double précision. Entrées
## refusées (non finies, w ≤ 0, zeta hors de ]0 ; 1[, dt < 0) : l'état rendu tel quel.
static func pas_d(x: float, v: float, w: float, zeta: float, a: float, dt: float) -> PackedFloat64Array:
	var r: PackedFloat64Array = PackedFloat64Array([x, v])
	if not (is_finite(x) and is_finite(v) and is_finite(a) and is_finite(w) and is_finite(dt)) \
			or w <= 0.0 or dt < 0.0 or zeta <= 0.0 or zeta >= 1.0:
		return r
	var equilibre: float = -a / (w * w)
	var y: float = x - equilibre
	var amorti: float = zeta * w
	var wd: float = w * sqrt(1.0 - zeta * zeta)
	var enveloppe: float = exp(-amorti * dt)
	var b: float = (v + amorti * y) / wd
	r[0] = equilibre + enveloppe * (y * cos(wd * dt) + b * sin(wd * dt))
	r[1] = enveloppe * (v * cos(wd * dt) - (w * w * y + amorti * v) / wd * sin(wd * dt))
	return r


## Règle le câble : rigidité `ea` (N), amortissement réduit `zeta`, rigidité du câble de retour `ea_retour` (N, 0 =
## aucun), nombre de véhicules. Faux si une valeur est refusée.
func regler(ea: float, zeta: float, ea_retour: float, vehicules: int) -> bool:
	_x = PackedFloat64Array()
	_v = PackedFloat64Array()
	_ea = 0.0
	if not (is_finite(ea) and ea > 0.0 and is_finite(zeta) and zeta > 0.0 and zeta < 1.0):
		return false
	if not (is_finite(ea_retour) and ea_retour >= 0.0 and vehicules >= 1 and vehicules <= VEHICULES_MAX):
		return false
	_ea = ea
	_zeta = zeta
	_ea_retour = ea_retour
	_x.resize(vehicules)
	_v.resize(vehicules)
	_x.fill(0.0)
	_v.fill(0.0)
	return true


## Raideur (N/m) du brin de `longueur` m, plus le câble de retour en parallèle.
func raideur(longueur: float, longueur_retour: float) -> float:
	return _ea / maxf(longueur, LONGUEUR_MIN) + _ea_retour / maxf(longueur_retour, LONGUEUR_MIN)


## Avance le véhicule `i` de `dt` secondes et rend son écart (m, positif vers la poulie). Une valeur refusée laisse
## l'écart tel quel.
func avancer(i: int, masse: float, longueur: float, longueur_retour: float, a_poulie: float, dt: float) -> float:
	if _ea <= 0.0 or i < 0 or i >= _x.size():
		return 0.0
	if not (is_finite(longueur) and is_finite(longueur_retour) and is_finite(masse) and masse > 0.0):
		return _x[i]
	var k: float = raideur(longueur, longueur_retour)
	var r: PackedFloat64Array = pas_d(_x[i], _v[i], sqrt(k / masse), _zeta, a_poulie, dt)
	_x[i] = r[0]
	_v[i] = r[1]
	return _x[i]


## Écart courant du véhicule `i` (m).
func ecart(i: int) -> float:
	return _x[i] if i >= 0 and i < _x.size() else 0.0


## Remet tous les véhicules au repos.
func reposer() -> void:
	_x.fill(0.0)
	_v.fill(0.0)


## Période propre (s) d'un véhicule ; 0 si les valeurs sont refusées.
func periode(masse: float, longueur: float) -> float:
	if _ea <= 0.0 or not (is_finite(masse) and masse > 0.0 and is_finite(longueur)):
		return 0.0
	return TAU / sqrt(_ea / maxf(longueur, LONGUEUR_MIN) / masse)
