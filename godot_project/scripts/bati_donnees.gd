## Bâtiments de la station ouverte : fichier `bati.bin` de ses données (entrée moteur/bati.bin du paquet). Par
## bâtiment, 3 entiers 16 bits signés petit-boutistes : x, z du centre (m, repère du jeu : x vers l'est, z vers le
## sud) et la taille (1 maison ou chalet, 2 immeuble ou hôtel). Rien ici n'est propre à un lieu ; une station sans
## ce fichier n'a pas de bâtiments.
class_name BatiDonnees
extends RefCounted

const FICHIER: String = "res://data/station/bati.bin"
const TAILLE_MAX: int = 6 * 200000


## Octets des bâtiments (multiple de 6), vide si la station n'en porte pas ou si le fichier est mal formé.
static func octets() -> PackedByteArray:
	var brut: PackedByteArray = DonneesStation.octets("bati.bin", FICHIER)
	if brut.size() % 6 != 0 or brut.size() > TAILLE_MAX:
		push_error("Bâtiments : bati.bin mal formé, écarté")
		return PackedByteArray()
	return brut
