class_name FichesRemontees
extends RefCounted
## Fiche de la vraie remontée (demande du 02/12/2026) : constructeur, année, type, véhicules, longueur, dénivelé, débit…
## Données : remontees-mecaniques.net, Lumiplan, OpenStreetMap (data/remontees/fiches_info.json, une entrée par ligne).
## Une valeur que les sources ne donnent pas n'est pas affichée ; le nombre de véhicules du jeu est donné à part.

const FICHIER: String = "res://data/station/fiches_info.json"
static var _d: Dictionary = {}
static var _lu: String = "?"


## (24/12/2026 : relue quand la station change — la table restait celle de la première station ouverte.)
static func fiche(cle: String) -> Dictionary:
	var chemin: String = DonneesStation.chemin("fiches_info.json", FICHIER)
	if chemin != _lu:
		_lu = chemin
		_d = {}
		var f: FileAccess = FileAccess.open(chemin, FileAccess.READ) if chemin != "" else null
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
		# (24/12/2026, retour d'utilisateur : « plein de fiches manquent ») sans fiche dans la station, ce que la ligne
		# sait d'elle-même plutôt que rien
		var m: PackedStringArray = PackedStringArray()
		if lg.constructeur != "":
			m.append("Constructeur : %s" % lg.constructeur)
		if lg.annee > 0:
			m.append("Année : %d" % lg.annee)
		m.append("Longueur : %s m" % _nb(roundf(lg.longueur_h())))
		m.append("Vitesse : %s m/s" % _nb(lg.vitesse))
		if lg.pret and lg.nombre_vehicules() > 0:
			m.append("Nombre de véhicules : %d dans le jeu" % lg.nombre_vehicules())
		return "\n".join(m)
	var l: PackedStringArray = PackedStringArray()
	for e in [["type", "Type"], ["constructeur", "Constructeur"], ["annee", "Année"], ["secteur", "Secteur"]]:
		if d.has(e[0]):
			l.append("%s : %s" % [e[1], str(int(d[e[0]])) if d[e[0]] is float else str(d[e[0]])])
	for e2 in [["longueur", "Longueur", "m"], ["denivele", "Dénivelé", "m"], ["z_aval", "Altitude du bas", "m"], ["z_amont", "Altitude du haut", "m"],
			["debit", "Débit", "personnes/h"], ["vitesse", "Vitesse", "m/s"], ["capacite", "Places par véhicule", ""]]:
		if d.has(e2[0]) and (d[e2[0]] is float or str(d[e2[0]]).is_valid_float()):
			l.append(("%s : %s %s" % [e2[1], _nb(float(d[e2[0]])), e2[2]]).strip_edges())
	if not d.has("vitesse"):
		l.append("Vitesse : non trouvée (%s m/s dans le jeu)" % _nb(lg.vitesse))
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
