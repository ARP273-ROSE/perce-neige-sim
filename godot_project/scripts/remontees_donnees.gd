class_name RemonteesDonnees
extends RefCounted
## Lignes de remontées posées dans le jeu : données numériques (profil,
## pylônes et balanciers, vitesse, espacement, voie…) exportées du dossier
## des remontées (fiches techniques remontees-mecaniques.net, positions
## OpenStreetMap). Généré dans data/station/lignes.bin (entrée moteur/lignes.bin du paquet de la station) : un tableau de 0,5 Mo écrit en script
## coûtait 40 Mo de mémoire à la compilation, jamais rendus sur la PWA.

const FICHIER: String = "res://data/station/lignes.bin"
const TAILLE_MAX: int = 64 * 1024 * 1024
const CHAMPS: Array = ["cle", "nom", "famille", "aval", "amont", "profil", "pylones", "vitesse", "espacement", "voie", "sens_droite"]
static var _lignes: Array = []
static var _lues: bool = false
## Lues au premier usage (et non au chargement de la classe) : la porte a alors choisi la station.
static var LIGNES: Array:
	get:
		if not _lues:
			_lues = true
			_lignes = _lire()
		return _lignes


static func _lire() -> Array:
	var brut: PackedByteArray = DonneesStation.octets("lignes.bin", FICHIER)
	if brut.size() < 8:
		push_error("Remontées : lignes.bin absent de la station")
		return []
	var n: int = brut.decode_u32(0)
	if n <= 0 or n > TAILLE_MAX:
		push_error("Remontées : lignes.bin, taille annoncée refusée")
		return []
	var clair: PackedByteArray = brut.slice(4).decompress(n, FileAccess.COMPRESSION_ZSTD)
	# (bytes_to_var ne crée aucun objet ; la forme est contrôlée ligne à ligne, une ligne incomplète est écartée)
	var lu: Variant = bytes_to_var(clair) if clair.size() == n else null
	if not lu is Array:
		push_error("Remontées : lignes.bin illisible")
		return []
	var lignes: Array = []
	for l in (lu as Array):
		if l is Dictionary and (l as Dictionary).has_all(CHAMPS) and l["cle"] is String:
			lignes.append(l)
		else:
			push_error("Remontées : une ligne incomplète écartée")
	# gares amont déplacées (RemonteesDomaine._amont_impose) : pour tous ceux qui lisent les lignes (relief, couloirs,
	# relief fin, pose des lignes)
	RemonteesDomaine.LIGNES_BRUTES = lignes.duplicate()
	for i in range(lignes.size()):
		var ll: Vector2 = RemonteesDomaine._amont_impose(String(lignes[i]["cle"]))
		if ll != Vector2.INF:
			lignes[i] = RemonteesDomaine._deplacer_amont(lignes[i], ll)
	return lignes
