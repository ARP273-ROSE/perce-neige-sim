class_name ReliefDonnees
extends RefCounted
## Emprise du relief principal de la station ouverte, dans le repère du jeu (x vers l'est, z vers le sud) ; la
## ligne 0 de relief_hauteurs.png est au NORD (Z_NORD). Lue dans les données de la station (tables RELIEF et
## LIEUX_NOMMES de domaine.json) : rien ici n'est propre à un lieu. Sans table, une grille de deux nœuds.

static var NX: int = 2
static var NZ: int = 2
static var X_OUEST: float = 0.0
static var X_EST: float = 25.0
static var Z_NORD: float = 0.0
static var Z_SUD: float = 25.0
static var H_BASE: float = 0.0
static var H_ECHELLE: float = 0.1     # altitude = H_BASE + (256·R + G) × H_ECHELLE
## Altitudes (m) entre lesquelles la neige s'installe en hiver : rien dessous, partout dessus (hors roche raide).
static var LIMITE_NEIGE: Vector2 = Vector2(1750.0, 1950.0)
## Lieux nommés : [nom, x, z, altitude affichée (0 = aucune)]
static var LIEUX: Array = []
static var _amorce: bool = prendre()


## Reprend l'emprise dans les données de la station (appelé à chaque chargement de ces données). Une emprise
## incohérente (moins de deux nœuds, bords inversés) est écartée : la grille par défaut reste.
static func prendre() -> bool:
	var r: Dictionary = DonneesStation.table("RELIEF")
	var nx: int = int(r.get("nx", 2))
	var nz: int = int(r.get("nz", 2))
	var xo: float = float(r.get("x_ouest", 0.0))
	var xe: float = float(r.get("x_est", 25.0))
	var zn: float = float(r.get("z_nord", 0.0))
	var zs: float = float(r.get("z_sud", 25.0))
	var he: float = float(r.get("h_echelle", 0.1))
	var bon: bool = nx >= 2 and nz >= 2 and nx <= 16384 and nz <= 16384 and xe > xo and zs > zn and he > 0.0
	if not bon:
		push_error("ReliefDonnees : emprise du relief incohérente, grille par défaut")
		nx = 2; nz = 2; xo = 0.0; xe = 25.0; zn = 0.0; zs = 25.0; he = 0.1
	NX = nx
	NZ = nz
	X_OUEST = xo
	X_EST = xe
	Z_NORD = zn
	Z_SUD = zs
	H_BASE = float(r.get("h_base", 0.0))
	H_ECHELLE = he
	var en: Dictionary = DonneesStation.table("ENNEIGEMENT")
	var bas: float = float(en.get("bas", 1750.0))
	LIMITE_NEIGE = Vector2(bas, maxf(float(en.get("haut", 1950.0)), bas + 1.0))
	LIEUX = DonneesStation.table("LIEUX_NOMMES")
	return bon
