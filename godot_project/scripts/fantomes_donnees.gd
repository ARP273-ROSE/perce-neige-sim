class_name FantomesDonnees
extends RefCounted
## Descentes réelles (GPS) rejouées par les skieurs fantômes de la station ouverte : fichier `fantomes.bin` de ses
## données (entrée moteur/fantomes.bin du paquet). Rien ici n'est propre à un lieu ; une station sans ce fichier
## n'a pas de fantômes.
##
## Positions lissées dans le repère du jeu (x vers l'est, z vers le sud),
## une par seconde depuis le départ ; rien d'autre de la trace d'origine.

const FICHIER: String = "res://data/station/fantomes.bin"
static var _descentes: Array = []
static var _lues: bool = false
## [durée (s), positions à t = 0, 1, 2… s : x0, z0, x1, z1…]. Lues au premier usage.
static var DESCENTES: Array:
	get:
		if not _lues:
			_lues = true
			_descentes = _lire()
		return _descentes


static func _lire() -> Array:
	var lu: Variant = DonneesStation.variant("fantomes.bin", FICHIER)
	var descentes: Array = []
	if lu is Array:
		for d in (lu as Array):
			if d is Array and (d as Array).size() == 2 and (d[0] is int or d[0] is float) and d[1] is Array \
					and (d[1] as Array).size() >= 4 and DonneesStation.nombres(d[1]):
				descentes.append(d)
			else:
				push_error("Fantômes : une descente mal formée écartée")
	return descentes


## Positions (x, z) de la descente k, une par seconde.
static func points(k: int) -> PackedVector2Array:
	var f: Array = DESCENTES[k][1]
	var out: PackedVector2Array = PackedVector2Array()
	for i in range(0, f.size() - 1, 2):
		out.append(Vector2(f[i], f[i + 1]))
	return out
