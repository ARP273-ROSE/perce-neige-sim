class_name ReliefLointainDonnees
extends RefCounted
## Anneau de relief lointain de la station ouverte : carré de N nœuds, maille PAS, ligne 0 de
## relief_lointain_hauteurs.png au NORD. Lu dans les données de la station (table RELIEF_LOINTAIN de
## domaine.json) : rien ici n'est propre à un lieu. Sans table, un carré de deux nœuds.

static var N: int = 2
static var X_OUEST: float = 0.0
static var Z_NORD: float = 0.0
static var PAS: float = 200.0
static var H_ECHELLE: float = 0.25   # altitude = (256·R + G) × H_ECHELLE
static var _amorce: bool = prendre()


## Reprend l'anneau dans les données de la station (appelé à chaque chargement de ces données). Un anneau
## incohérent est écarté : le carré par défaut reste.
static func prendre() -> bool:
	var r: Dictionary = DonneesStation.table("RELIEF_LOINTAIN")
	var n: int = int(r.get("n", 2))
	var pas: float = float(r.get("pas", 200.0))
	var he: float = float(r.get("h_echelle", 0.25))
	var bon: bool = n >= 2 and n <= 16384 and pas > 0.0 and he > 0.0
	if not bon:
		push_error("ReliefLointainDonnees : anneau incohérent, carré par défaut")
		n = 2; pas = 200.0; he = 0.25
	N = n
	X_OUEST = float(r.get("x_ouest", 0.0))
	Z_NORD = float(r.get("z_nord", 0.0))
	PAS = pas
	H_ECHELLE = he
	return bon
