extends RefCounted
## Cabanes des remontées, d'après photos d'utilisateur du 25/12/2026 (référence seulement ; cotes ESTIMÉES sur ces
## photos, aucune relevée) :
##   teleski()  cabane de départ d'un téléski : bois sombre, toit à deux pans chargé de neige, fronton vers la file
##              avec une enseigne au nom de la remontée (le nom seul), gouttières en zinc, tableau à côté de la porte ;
##   motrice()  cabane d'une gare motrice de télésiège ancien : bois sombre sur soubassement blanc à portes à
##              persiennes, fenêtre à cadre vert, toit à un pan en tuiles métalliques rouges, tableau sur le mur ;
##   tableau()  tableau « ouvert / fermé » à deux volets (remontée, pistes), pastille verte ou rouge, suivi sur l'état
##              du jeu : heures d'exploitation pour les deux volets, panne grave en plus pour la remontée.
## Les emprises restent celles des cabanes qu'elles remplacent (collisions inchangées). Hors Tignes – Val d'Isère.

const PORTEE_DETAIL: float = 120.0       # m — tableau, gouttières, lames
const H_NEIGE: float = 0.45              # m de neige sur le toit de la cabane de téléski — ESTIMÉ
const MOTRICE: Vector3 = Vector3(3.0, 2.5, 3.6)       # m : emprise de la cabine du conducteur qu'elle remplace


static func hors_tignes() -> bool:
	return DonneesStation.id_station != "" and DonneesStation.id_station != "tignes-val-disere"


static func _limiter(g: Node3D, n0: int) -> void:
	for i in range(n0, g.get_child_count()):
		var mi: GeometryInstance3D = g.get_child(i) as GeometryInstance3D
		if mi != null:
			mi.visibility_range_end = PORTEE_DETAIL
			mi.visibility_range_end_margin = 10.0


## Texte figé réduit pour tenir dans `l_max` m de large.
static func _texte(g: Node3D, t: String, taille: int, px: float, coul: Color, pos: Vector3, l_max: float) -> MeshInstance3D:
	var mi: MeshInstance3D = RemonteeKit.texte_fige(g, t, taille, px, coul)
	var l: float = mi.mesh.get_aabb().size.x
	var k: float = minf(1.0, l_max / maxf(l, 0.01))
	mi.transform = Transform3D(Basis.IDENTITY.scaled(Vector3(k, k, 1.0)), pos)
	return mi


## Cabane de téléski. `b` : centre au sol ; `t` : largeur, hauteur des murs, longueur ; `cote` : côté où elle se tient
## par rapport à la trace (la baie regarde la trace). Fronton et enseigne vers +Z (la file d'attente).
static func teleski(l: LigneRemontee, g: Node3D, b: Vector3, t: Vector3, cote: float, avec_tableau: bool = true) -> void:
	var bois: String = "bois_fonce"
	# (soubassement prolongé de 1,5 m sous terre : en pente, il décollait du sol côté aval)
	RemonteeKit.boite_en(g, Vector3(t.x + 0.12, 1.80, t.z + 0.12), b + Vector3(0, -0.65, 0), "beton")
	RemonteeKit.boite_en(g, Vector3(t.x, t.y - 0.25, t.z), b + Vector3(0, 0.25 + (t.y - 0.25) * 0.5, 0), bois)
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			RemonteeKit.boite_en(g, Vector3(0.10, t.y - 0.25, 0.10), b + Vector3(sx * t.x * 0.5, 0.25 + (t.y - 0.25) * 0.5, sz * t.z * 0.5), "toit_brun")
	# baies à cadre clair : vers la trace et vers l'amont
	RemonteeKit.boite_en(g, Vector3(0.05, 0.85, 1.5), b + Vector3(-cote * (t.x * 0.5 + 0.005), 1.50, -0.15), "vitrage_sombre")
	RemonteeKit.boite_en(g, Vector3(0.07, 0.06, 1.62), b + Vector3(-cote * (t.x * 0.5 + 0.005), 1.05, -0.15), "bois_meleze")
	RemonteeKit.boite_en(g, Vector3(1.25, 0.85, 0.05), b + Vector3(0, 1.50, -(t.z * 0.5 + 0.005)), "vitrage_sombre")
	RemonteeKit.boite_en(g, Vector3(1.37, 0.06, 0.07), b + Vector3(0, 1.05, -(t.z * 0.5 + 0.005)), "bois_meleze")
	# porte sur le pignon de la file, du côté opposé à la trace
	RemonteeKit.boite_en(g, Vector3(0.72, 1.85, 0.05), b + Vector3(cote * 0.52, 0.25 + 0.93, t.z * 0.5 + 0.005), "toit_brun")
	# pignons (frontons) et toit à deux pans, faîtage en long, avancée sur la file
	var hp: float = 0.80
	for sz2 in [-1.0, 1.0]:
		for i in range(5):
			var f: float = 1.0 - (i + 0.5) / 5.0
			RemonteeKit.boite_en(g, Vector3(t.x * f, hp / 5.0 + 0.005, 0.08), b + Vector3(0, t.y + hp * (i + 0.5) / 5.0, sz2 * (t.z * 0.5 - 0.04)), bois)
	var deb: float = 0.35
	var av: float = 0.55                              # avancée du toit au-dessus de la porte
	var pente: float = atan2(hp, t.x * 0.5)
	var lp: float = (t.x * 0.5 + deb) / cos(pente)
	var lz: float = t.z + av + 0.25
	var zt: float = (av - 0.25) * 0.5
	for s in [-1.0, 1.0]:
		var xm: float = s * (t.x * 0.5 + deb) * 0.5
		var pan: Transform3D = Transform3D(Basis(Vector3.BACK, -s * pente), b + Vector3(xm, t.y + hp - absf(xm) * tan(pente) + 0.05, zt))
		RemonteeKit.boite(g, Vector3(lp, 0.08, lz), pan, "toit_brun")
		RemonteeKit.coussin(g, Vector3(lp - 0.04, H_NEIGE, lz - 0.06), pan.translated_local(Vector3(-s * 0.04, 0.04 + H_NEIGE * 0.5, 0)), "neige_damee", 0.12)
	# neige du faîtage : les deux nappes, perpendiculaires aux pans, laissaient un creux en V entre elles
	var l_f: float = 2.0 * H_NEIGE * sin(pente) + 0.60
	RemonteeKit.coussin(g, Vector3(l_f, H_NEIGE, lz - 0.06), Transform3D(Basis.IDENTITY, b + Vector3(0, t.y + hp + 0.11 + H_NEIGE * (cos(pente) - 0.5), zt)), "neige_damee", 0.14)
	var n0: int = g.get_child_count()
	for s2 in [-1.0, 1.0]:
		# gouttière en zinc sous la rive ; descente : coude vers le mur, puis d'aplomb le long du mur jusqu'au sol
		var xr: float = s2 * (t.x * 0.5 + deb + 0.03)
		var yr: float = t.y - deb * tan(pente) + 0.02
		RemonteeKit.barre(g, b + Vector3(xr, yr, zt - lz * 0.5), b + Vector3(xr, yr, zt + lz * 0.5), 0.045, "galva", 6)
		var xm2: float = s2 * (t.x * 0.5 + 0.06)
		var zd: float = -t.z * 0.5 + 0.14
		RemonteeKit.tube(g, PackedVector3Array([b + Vector3(xr, yr - 0.03, zd), b + Vector3(xm2, yr - 0.38, zd), b + Vector3(xm2, -0.6, zd)]), 0.03, "galva", 6)
		for yc in [0.55, 1.45]:
			RemonteeKit.boite_en(g, Vector3(0.09, 0.03, 0.09), b + Vector3(xm2, yc, zd), "galva")      # colliers
	# enseigne sur le fronton : planche sombre, nom de la remontée en lettres claires
	var ye: float = t.y + 0.20
	var ze: float = t.z * 0.5 + 0.03
	RemonteeKit.boite_en(g, Vector3(t.x * 0.56, 0.28, 0.04), b + Vector3(0, ye, ze), "toit_brun")
	_texte(g, l.nom_court(), 96, 0.0020, Color(0.96, 0.94, 0.88), b + Vector3(0, ye, ze + 0.025), t.x * 0.50)
	_limiter(g, n0)
	if avec_tableau:
		tableau(l, g, b + Vector3(-cote * 0.46, 1.45, t.z * 0.5 + 0.02), 0.0)


## Cabane d'une gare motrice ancienne. `c` : centre au sol ; xb : côté de la gare où elle se tient (la fenêtre regarde
## le quai, de l'autre côté) ; sg : vers la poulie. Le toit descend vers l'extérieur.
static func motrice(l: LigneRemontee, g: Node3D, c: Vector3, xb: float, sg: float) -> void:
	var t: Vector3 = MOTRICE
	var hs: float = 1.05                               # soubassement blanc
	RemonteeKit.boite_en(g, Vector3(t.x, hs, t.z), c + Vector3(0, hs * 0.5, 0), "blanc_plaque")
	RemonteeKit.boite_en(g, Vector3(t.x + 0.06, t.y - hs, t.z + 0.06), c + Vector3(0, hs + (t.y - hs) * 0.5, 0), "bois_fonce")
	# portes à persiennes du soubassement, côté extérieur
	var n0: int = g.get_child_count()
	for dz in [-0.75, 0.75]:
		RemonteeKit.boite_en(g, Vector3(0.04, 0.85, 0.70), c + Vector3(xb * (t.x * 0.5 + 0.005), 0.50, dz), "peinture_gris")
		for k in range(6):
			RemonteeKit.boite_en(g, Vector3(0.03, 0.03, 0.60), c + Vector3(xb * (t.x * 0.5 + 0.03), 0.18 + 0.12 * k, dz), "galva")
	# lames horizontales du bardage (ombres), sur les quatre faces
	for yl in [1.40, 1.75, 2.10]:
		for s in [-1.0, 1.0]:
			RemonteeKit.boite_en(g, Vector3(0.02, 0.025, t.z + 0.06), c + Vector3(s * (t.x * 0.5 + 0.035), yl, 0), "toit_brun")
			RemonteeKit.boite_en(g, Vector3(t.x + 0.06, 0.025, 0.02), c + Vector3(0, yl, s * (t.z * 0.5 + 0.035)), "toit_brun")
	_limiter(g, n0)
	# fenêtre à cadre vert, vers le quai ; porte de bois côté poulie
	var xq: float = -xb * (t.x * 0.5 + 0.04)
	RemonteeKit.boite_en(g, Vector3(0.04, 0.95, 1.55), c + Vector3(xq, 1.75, 0), "bois_vert")
	RemonteeKit.boite_en(g, Vector3(0.05, 0.78, 1.38), c + Vector3(xq - xb * 0.005, 1.75, 0), "vitrage_sombre")
	RemonteeKit.boite_en(g, Vector3(0.80, 1.90, 0.05), c + Vector3(0, 1.20, sg * (t.z * 0.5 + 0.04)), "toit_brun")
	# toit à un pan en tuiles métalliques rouges, débordant ; il descend vers l'extérieur ; rive et bandeau sombres
	var pente: float = 0.16
	var lx: float = t.x + 1.0
	var pan: Transform3D = Transform3D(Basis(Vector3.BACK, -xb * pente), c + Vector3(0, t.y + 0.40, 0))
	RemonteeKit.boite(g, Vector3(lx / cos(pente), 0.07, t.z + 0.9), pan, "rouge_rondelle")
	RemonteeKit.boite(g, Vector3(lx / cos(pente) + 0.04, 0.12, t.z + 0.94), pan.translated_local(Vector3(0, -0.08, 0)), "toit_brun")
	n0 = g.get_child_count()
	var nt: int = 9
	for k2 in range(nt):
		# ondes des tuiles : baguettes en travers de la pente
		var u: float = (float(k2) + 0.5) / nt - 0.5
		RemonteeKit.boite(g, Vector3(0.05, 0.045, t.z + 0.9), pan.translated_local(Vector3(u * lx / cos(pente), 0.05, 0)), "rouge_rondelle")
	_limiter(g, n0)
	# remplissage entre les murs et le toit incliné (côté haut)
	RemonteeKit.boite(g, Vector3((t.x + 0.06) / cos(pente), 0.50, t.z + 0.06), pan.translated_local(Vector3(0, -0.36, 0)), "bois_fonce")
	# tableau sur le pignon opposé à la poulie (vers les skieurs du quai)
	tableau(l, g, c + Vector3(0, 1.80, -sg * (t.z * 0.5 + 0.06)), 0.0 if sg < 0.0 else PI)


## Local d'exploitation accolé à une gare ancienne (photos du 25/12/2026) : petit local blanc crépi, bandeau de fenêtres
## vers le quai, toit à un pan sombre chargé de neige, qui descend vers l'extérieur. Même emprise que la cabane qu'il
## remplace (collision inchangée). `c` : centre au sol ; xb : côté de la gare où il se tient ; sg : vers la poulie
## (la file d'attente). Cotes ESTIMÉES.
static func local_blanc(l: LigneRemontee, g: Node3D, c: Vector3, xb: float, sg: float) -> void:
	var t: Vector3 = MOTRICE
	RemonteeKit.boite_en(g, Vector3(t.x + 0.10, 1.9, t.z + 0.10), c + Vector3(0, -0.70, 0), "beton")            # socle, sous terre aussi
	RemonteeKit.boite_en(g, t, c + Vector3(0, t.y * 0.5, 0), "blanc_plaque")
	# bandeau de fenêtres vers le quai, fenêtre vers la ligne, porte grise côté file
	var xq: float = -xb * (t.x * 0.5 + 0.012)
	RemonteeKit.boite_en(g, Vector3(0.03, 0.80, t.z - 0.7), c + Vector3(xq, 1.62, 0), "vitrage_sombre")
	RemonteeKit.boite_en(g, Vector3(1.5, 0.80, 0.03), c + Vector3(-xb * 0.3, 1.62, -sg * (t.z * 0.5 + 0.012)), "vitrage_sombre")
	RemonteeKit.boite_en(g, Vector3(0.82, 1.95, 0.04), c + Vector3(xb * 0.85, 0.98, sg * (t.z * 0.5 + 0.012)), "peinture_gris")
	# toit à un pan : tôle sombre débordante, rive, neige
	var pente: float = 0.20
	var lx: float = (t.x + 0.9) / cos(pente)
	var pan: Transform3D = Transform3D(Basis(Vector3.BACK, -xb * pente), c + Vector3(0, t.y + 0.36, 0))
	RemonteeKit.boite(g, Vector3(lx, 0.10, t.z + 0.8), pan, "toit_noir")
	RemonteeKit.coussin(g, Vector3(lx - 0.10, 0.30, t.z + 0.7), pan.translated_local(Vector3(0, 0.19, 0)), "neige_damee", 0.10)
	RemonteeKit.boite(g, Vector3(t.x / cos(pente), 0.64, t.z), pan.translated_local(Vector3(0, -0.36, 0)), "blanc_plaque")      # raccord murs – toit
	var n0: int = g.get_child_count()
	# meneaux et appuis des fenêtres, poignée, grille de ventilation basse
	for k in range(1, 4):
		RemonteeKit.boite_en(g, Vector3(0.045, 0.80, 0.05), c + Vector3(xq, 1.62, -(t.z - 0.7) * 0.5 + (t.z - 0.7) * k / 4.0), "blanc_plaque")
	RemonteeKit.boite_en(g, Vector3(0.07, 0.05, t.z - 0.6), c + Vector3(xq, 1.20, 0), "peinture_gris")
	RemonteeKit.boite_en(g, Vector3(1.6, 0.05, 0.07), c + Vector3(-xb * 0.3, 1.20, -sg * (t.z * 0.5 + 0.012)), "peinture_gris")
	RemonteeKit.boite_en(g, Vector3(0.05, 0.80, 0.045), c + Vector3(-xb * 0.3, 1.62, -sg * (t.z * 0.5 + 0.02)), "blanc_plaque")
	RemonteeKit.boite_en(g, Vector3(0.05, 0.14, 0.05), c + Vector3(xb * 0.55, 1.02, sg * (t.z * 0.5 + 0.05)), "acier_noir")
	RemonteeKit.boite_en(g, Vector3(0.03, 0.30, 0.50), c + Vector3(xb * (t.x * 0.5 + 0.012), 0.45, 0.6), "peinture_gris")
	_limiter(g, n0)
	# tableau « ouvert / fermé » à gauche de la porte, vers la file
	tableau(l, g, c + Vector3(-xb * 0.55, 1.62, sg * (t.z * 0.5 + 0.03)), 0.0 if sg > 0.0 else PI)


## Tableau « ouvert / fermé », centre en `pos` (repère de la gare `g`), face tournée de `rot_y` depuis +Z. Posé à côté de
## la gare (pas dedans : la gare est fusionnée en un seul maillage, le tableau change d'état).
static func tableau(l: LigneRemontee, g: Node3D, pos: Vector3, rot_y: float) -> void:
	var n: Tableau = Tableau.new()
	n.name = "TableauOuvert"
	n.lg = l
	n.transform = g.transform * Transform3D(Basis(Vector3.UP, rot_y), pos)
	RemonteeKit.boite_en(n, Vector3(0.98, 0.70, 0.02), Vector3(0, 0, 0.0), "toit_brun")
	RemonteeKit.boite_en(n, Vector3(0.92, 0.64, 0.02), Vector3(0, 0, 0.008), "blanc_plaque")
	var titres: Array = ["REMONTÉE", "PISTES"]
	var vert: Color = Color(0.05, 0.50, 0.16)
	var rouge: Color = Color(0.74, 0.07, 0.09)
	var a_plat: Basis = Basis(Vector3.RIGHT, PI * 0.5)
	for i in range(2):
		var x: float = -0.23 + 0.46 * i
		RemonteeKit.boite_en(n, Vector3(0.42, 0.58, 0.012), Vector3(x, 0, 0.018), "peinture_gris")
		RemonteeKit.boite_en(n, Vector3(0.40, 0.56, 0.012), Vector3(x, 0, 0.021), "blanc_plaque")
		_texte(n, titres[i], 64, 0.0009, Color(0.10, 0.12, 0.16), Vector3(x, 0.20, 0.030), 0.36)
		for etat in range(2):
			var e: Node3D = Node3D.new()
			e.name = ("Ouvert" if etat == 0 else "Ferme") + str(i)
			e.visible = etat == 0
			n.add_child(e)
			RemonteeKit.cylindre(e, 0.085, 0.085, 0.012, Transform3D(a_plat, Vector3(x, 0.03, 0.030)), "feu_vert" if etat == 0 else "rouge_val", 20)
			_texte(e, "OUVERT" if etat == 0 else "FERMÉ", 64, 0.0011, vert if etat == 0 else rouge, Vector3(x, -0.17, 0.030), 0.36)
			_limiter(e, 0)
			n.etats.append(e)
	_limiter(n, 0)
	# (en fermeture : le câble tourne encore, plus personne n'entre)
	var f: Node3D = Node3D.new()
	f.name = "EnFermeture"
	f.visible = false
	n.add_child(f)
	RemonteeKit.cylindre(f, 0.085, 0.085, 0.012, Transform3D(a_plat, Vector3(-0.23, 0.03, 0.030)), "jaune_securite", 20)
	_texte(f, "DERNIÈRES\nPERCHES" if l.teleski() else "EN\nFERMETURE", 64, 0.0009, Color(0.78, 0.40, 0.02), Vector3(-0.23, -0.17, 0.030), 0.36)
	_limiter(f, 0)
	n.etats.append(f)
	l._enfant(n)


## Suit l'état du jeu une fois par seconde.
class Tableau extends Node3D:
	const PlanPistes = preload("res://scripts/plan_pistes_panneau.gd")
	var lg: LigneRemontee = null
	var etats: Array = []                 # [ouvert 0, fermé 0, ouvert 1, fermé 1, en fermeture]
	var _t: float = 0.0

	func _process(delta: float) -> void:
		_t -= delta
		if _t > 0.0:
			return
		_t = 1.0
		if etats.size() < 5 or lg == null or not is_instance_valid(lg):
			return
		# (le même état que le panneau lumineux de plan des pistes, sans double : heures, panne grave, fermeture par réglage)
		var pistes: bool = PlanPistes.exploitation_ouverte()
		var e: int = PlanPistes.etat_remontee(lg)
		(etats[0] as Node3D).visible = e == OccupationRemontees.OUVERTE
		(etats[1] as Node3D).visible = e == OccupationRemontees.FERMEE
		(etats[4] as Node3D).visible = e == OccupationRemontees.EN_FERMETURE
		(etats[2] as Node3D).visible = pistes
		(etats[3] as Node3D).visible = not pistes
