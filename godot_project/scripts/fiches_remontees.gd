class_name FichesRemontees
extends RefCounted
## Fiche de la vraie remontée (demande du 02/12/2026) : constructeur, année, type, véhicules, longueur, dénivelé, débit…
## Données : remontees-mecaniques.net, Lumiplan, OpenStreetMap (data/remontees/fiches_info.json, une entrée par ligne).
## Une valeur que les sources ne donnent pas n'est pas affichée ; le nombre de véhicules du jeu est donné à part.

const FICHIER: String = "res://data/station/fiches_info.json"
static var _d: Dictionary = {}


static func fiche(cle: String) -> Dictionary:
	if _d.is_empty():
		var f: FileAccess = FileAccess.open(DonneesStation.chemin("fiches_info.json", FICHIER), FileAccess.READ)
		if f != null:
			var j: Variant = JSON.parse_string(f.get_as_text())
			if j is Dictionary:
				_d = j
	return _d.get(cle, {})


static func _nb(x: Variant) -> String:
	var t: String = "%.1f" % float(x) if not is_equal_approx(float(x), roundf(float(x))) else str(int(roundf(float(x))))
	if t.length() > 3 and not t.contains("."):
		t = t.substr(0, t.length() - 3) + " " + t.substr(t.length() - 3)
	return t.replace(".", ",")


static func texte(lg: LigneRemontee) -> String:
	var d: Dictionary = fiche(String(lg.name))
	if d.is_empty():
		return "Pas de fiche pour cette remontée."
	var l: PackedStringArray = PackedStringArray()
	for e in [["type", "Type"], ["constructeur", "Constructeur"], ["annee", "Année"], ["secteur", "Secteur"]]:
		if d.has(e[0]):
			l.append("%s : %s" % [e[1], str(int(d[e[0]])) if d[e[0]] is float else str(d[e[0]])])
	for e2 in [["longueur", "Longueur", "m"], ["denivele", "Dénivelé", "m"], ["z_aval", "Altitude du bas", "m"], ["z_amont", "Altitude du haut", "m"],
			["debit", "Débit", "personnes/h"], ["vitesse", "Vitesse", "m/s"]]:
		if d.has(e2[0]) and (d[e2[0]] is float or str(d[e2[0]]).is_valid_float()):
			l.append("%s : %s %s" % [e2[1], _nb(float(d[e2[0]])), e2[2]])
	if d.has("duree") and str(d["duree"]).is_valid_float():
		var s: int = int(float(d["duree"]))
		l.append("Durée : %d min %02d" % [s / 60, s % 60])
	if d.has("vehicule"):
		l.append("Véhicules : %s" % str(d["vehicule"]))
	if d.has("nb_vehicules") and str(d["nb_vehicules"]).is_valid_float():
		l.append("Nombre de véhicules : %s" % _nb(float(d["nb_vehicules"])))
	elif lg.pret and lg.nombre_vehicules() > 0:
		l.append("Nombre de véhicules : non trouvé (%d dans le jeu)" % lg.nombre_vehicules())
	for e3 in [["pylones", "Pylônes"], ["pince", "Pince"], ["puissance", "Puissance du moteur"], ["cable", "Diamètre du câble"],
			["pente_max", "Pente maximale"], ["motrice", "Gare motrice"], ["tension", "Gare de tension"]]:
		if d.has(e3[0]):
			l.append("%s : %s" % [e3[1], str(int(d[e3[0]])) if d[e3[0]] is float else str(d[e3[0]])])
	return "\n".join(l)
