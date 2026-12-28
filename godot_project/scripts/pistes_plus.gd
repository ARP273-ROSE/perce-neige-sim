class_name PistesPlus
extends RefCounted
## Pistes en plus de celles du relevé : itinéraires de haute montagne d'une station rangée dans le moteur, anciennes
## pistes. Même forme, avec un quatrième champ facultatif {"avec": clé d'une remontée} : la piste n'est là que si cette
## remontée est posée (époque choisie, VersionsRemontees) ; elle est alors dite ancienne.
const FICHIER_PLUS: String = "pistes_plus.json"
## Indices, dans PistesDonnees.PISTES, des anciennes pistes présentes.
static var anciennes: Dictionary = {}


static func ajouter(pistes: Array) -> void:
	anciennes = {}
	var brut: PackedByteArray = DonneesStation.octets(FICHIER_PLUS, "res://data/station/" + FICHIER_PLUS)
	if brut.is_empty() or brut.size() > PistesDonnees.JSON_MAX:
		return
	var lu: Variant = JSON.parse_string(brut.get_string_from_utf8())
	if not lu is Array:
		return
	for q in (lu as Array).slice(0, 4096):
		if not (q is Array and (q as Array).size() in [3, 4] and q[0] is String and (q[1] is float or q[1] is int) and is_finite(float(q[1])) \
				and q[2] is Array and (q[2] as Array).size() >= 4 and (q[2] as Array).size() % 2 == 0 and DonneesStation.nombres(q[2])):
			push_error("Pistes : une piste en plus mal formée écartée")
			continue
		if (q as Array).size() == 4:
			var avec: Variant = (q[3] as Dictionary).get("avec") if q[3] is Dictionary else null
			if not avec is String or VersionsRemontees.ecartee(avec):
				continue
			anciennes[pistes.size()] = true
		pistes.append([(q[0] as String).left(80), clampi(int(q[1]), -1, PistesDonnees.HAUTE_MONTAGNE), q[2]])


## Neige damée de la station (pistes_masque.png de l'emprise du relief), plus celle des anciennes pistes présentes.
static func masque(chemin_dossier: String) -> Image:
	if DonneesStation.fichiers != null and DonneesStation.chemin("pistes_masque.png", "") == "" and not (DonneesStation.fichiers as Dictionary).has("pistes_masque.png"):
		return null
	var im: Image = DonneesStation.image("pistes_masque.png", chemin_dossier)
	if im == null or PistesDonnees.PISTES.is_empty() or anciennes.is_empty():
		return im
	if im.is_compressed():
		im.decompress()
	im.convert(Image.FORMAT_L8)
	var l: int = im.get_width()
	var h: int = im.get_height()
	var kx: float = float(l) / (ReliefDonnees.X_EST - ReliefDonnees.X_OUEST)
	var kz: float = float(h) / (ReliefDonnees.Z_SUD - ReliefDonnees.Z_NORD)
	for i in anciennes:
		if int(PistesDonnees.PISTES[i][1]) >= PistesDonnees.ITINERAIRE:
			continue
		var pts: PackedVector2Array = PistesDonnees.axe(i)
		for s in range(pts.size() - 1):
			var r: Rect2 = Rect2(pts[s], Vector2.ZERO).expand(pts[s + 1]).grow(PistesDonnees.LARGEUR * 0.5 + 4.0)
			for py in range(maxi(int((r.position.y - ReliefDonnees.Z_NORD) * kz), 0), mini(int((r.end.y - ReliefDonnees.Z_NORD) * kz) + 1, h)):
				for px in range(maxi(int((r.position.x - ReliefDonnees.X_OUEST) * kx), 0), mini(int((r.end.x - ReliefDonnees.X_OUEST) * kx) + 1, l)):
					var p: Vector2 = Vector2(ReliefDonnees.X_OUEST + (px + 0.5) / kx, ReliefDonnees.Z_NORD + (py + 0.5) / kz)
					var d: float = Geometry2D.get_closest_point_to_segment(p, pts[s], pts[s + 1]).distance_to(p)
					var v: float = clampf((PistesDonnees.LARGEUR * 0.5 + 3.0 - d) / 6.0, 0.0, 1.0)
					if v > im.get_pixel(px, py).r:
						im.set_pixel(px, py, Color(v, v, v))
	return im


## Couloirs sans arbres des anciennes pistes, dans la forme de ceux des remontées : x0, z0, x1, z1, demi-largeur, raccord.
static func couloirs() -> PackedFloat32Array:
	var out: PackedFloat32Array = PackedFloat32Array()
	if PistesDonnees.PISTES.is_empty():
		return out
	for i in anciennes:
		var pts: PackedVector2Array = PistesDonnees.axe(i)
		for s in range(pts.size() - 1):
			out.append_array(PackedFloat32Array([pts[s].x, pts[s].y, pts[s + 1].x, pts[s + 1].y, PistesDonnees.LARGEUR * 0.5 + 2.0, PistesDonnees.LARGEUR * 0.5 + 2.0]))
	return out


static var _glaciers: Array = []
static var _glaciers_lus: bool = false


## Contours des glaciers (glaciers.json, outils/haute_montagne.py) : [[contour (x, z), triangles (indices)], …].
static func glaciers() -> Array:
	if _glaciers_lus:
		return _glaciers
	_glaciers_lus = true
	var brut: PackedByteArray = DonneesStation.octets("glaciers.json", "res://data/station/glaciers.json")
	if brut.is_empty() or brut.size() > PistesDonnees.JSON_MAX:
		return _glaciers
	var lu: Variant = JSON.parse_string(brut.get_string_from_utf8())
	if lu is Array:
		for g in (lu as Array).slice(0, 2048):
			if not (g is Array and (g as Array).size() >= 6 and (g as Array).size() % 2 == 0 and (g as Array).size() < 20000 and DonneesStation.nombres(g)):
				continue
			var pts: PackedVector2Array = PackedVector2Array()
			for k in range(0, (g as Array).size(), 2):
				pts.append(Vector2(g[k], g[k + 1]))
			if pts[0] == pts[pts.size() - 1]:
				pts.remove_at(pts.size() - 1)
			if pts.size() < 3:
				continue
			var tri: PackedInt32Array = Geometry2D.triangulate_polygon(pts)
			if not tri.is_empty():
				_glaciers.append([pts, tri])
	return _glaciers


static var _principaux: Variant = null


## Itinéraires de haute montagne montrés d'office (itineraires_principaux.json) : {nom: true} ; vide = tous.
static func principaux() -> Dictionary:
	if _principaux == null:
		_principaux = {}
		var brut: PackedByteArray = DonneesStation.octets("itineraires_principaux.json", "res://data/station/itineraires_principaux.json")
		if not brut.is_empty() and brut.size() < 65536:
			var lu: Variant = JSON.parse_string(brut.get_string_from_utf8())
			if lu is Array:
				for n in (lu as Array).slice(0, 256):
					if n is String:
						_principaux[(n as String).left(80)] = true
	return _principaux
