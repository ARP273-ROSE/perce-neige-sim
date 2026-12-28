extends Control
## Atlas unique des plaques de signalisation (remontées et pistes), dessiné une fois à l'exécution puis relu en une texture à
## niveaux réduits (même méthode que PanneauPiste, une seule cible de rendu, libérée ensuite), et le maillage des plaques.
## Pictogrammes maison (21/12/2026) : formes et couleurs du code de la norme NF X05-100 citée par les règlements
## d'exploitation (rond rouge barré : interdit ; rond bleu : obligation ; triangle jaune : danger ; rectangle : information),
## redessinés, sans marque. Liste, sources et ce qui est ESTIMÉ : docs/SIGNALETIQUE.md.

## Case : 96 × 128 unités (3:4), rond et triangle dans le carré du haut. Les deux premières vont ensemble (banderoles).
const CASES: Array = ["bande_a", "bande_b", "unis", "0", "1", "2", "3", "4", "5", "6",
	"7", "8", "9", "m", "arrivee_siege", "arrivee_perche", "slalom", "pas_lacher", "pas_quitter", "pas_balancer",
	"pas_lever", "batons", "abaisser", "relever", "spatules", "debarquez", "asseyez", "lachez", "paralleles", "enfants",
	"attendez", "stop_vert", "fleche_g", "fleche_d", "interdit", "sens_interdit", "virage_g", "virage_d", "par1", "par2",
	"par3", "par4", "par5", "par6", "par8", "chevron", "danger", "croisement", "croisement_tk", "avalanche",
	"hors_piste", "forte_pente", "petits_noirs",
	"stop_en", "stop_de", "stop_es", "stop_fr", "stop_it", "file", "difficile", "prise", "go",
	"ferme_a", "ferme_b", "unis2", "avis_a", "avis_b", "ralentir_haut", "ruban"]
const RANG_UNIS2: int = 64             # rang de « unis2 » dans CASES (vérifié par banc_ambiance)
## Petits caractères, quatre par rang dans une case (« petits_… ») : valeurs écrites sur les plaques.
const PETITS: String = "0123456789m"
const COL: int = 10
const LIG: int = 7
const UNITE: Vector2 = Vector2(96, 128)
## Panneau d'arrêt d'urgence (photo) : consignes en cinq langues, cinq lignes et la petite ligne du bas.
const STOP_TEXTES: Dictionary = {
	"stop_en": ["IN CASE OF EMERGENCY,", "PRESS TO STOP FOR 1 MN.", "IF NECESSARY,", "PRESS AGAIN.", "", "UNWARRANTED USE IS PUNISHABLE BY LAW."],
	"stop_de": ["BEI GEFAHR DEN KNOPF", "DRÜCKEN, UM 1 MN", "ANZUHALTEN. FALLS", "NÖTIG, BITTE DEN KNOPF", "NOCHMALS DRÜCKEN.", "JEDER MISSBRAUCH WIRD BESTRAFT."],
	"stop_es": ["EN CASO DE EMERGENCIA,", "OPRIMA EL BOTÓN POR", "UNA PARADA DE 1 MN.", "SI ES NECESARIO,", "OPRIMA NUEVAMENTE.", "TODO ABUSO SERÁ CASTIGADO."],
	"stop_fr": ["EN CAS DE DANGER,", "APPUYER POUR UN", "ARRÊT D'1 MN. SI LE", "DANGER SUBSISTE", "APPUYER À NOUVEAU.", "TOUT ABUS SERA PUNI."],
	"stop_it": ["IN CASO DI PERICOLO,", "SPINGERE PER UNA", "FERMATA DI 1 MN.", "SE È NECESSARIO,", "SPINGERE DI NUOVO.", "OGNI ABUSO SARÀ PUNITO."]}
const BLANC: Color = Color(0.95, 0.95, 0.94)
const BLEU: Color = Color(0.04, 0.16, 0.50)
const BLEU_FILE: Color = Color(0.03, 0.33, 0.66)
const ROUGE: Color = Color(0.80, 0.07, 0.07)
const JAUNE: Color = Color(0.98, 0.80, 0.08)
const NOIR: Color = Color(0.05, 0.05, 0.06)
const GRIS: Color = Color(0.55, 0.57, 0.59)
const NUIT: Color = Color(0.02, 0.04, 0.17)
const VERT: Color = Color(0.03, 0.42, 0.22)
const BORDEAUX: Color = Color(0.36, 0.04, 0.06)
const UNIS: Array = [BLANC, BLEU, ROUGE, JAUNE, NOIR, GRIS, VERT, BORDEAUX]
## Suite des unis (rangs 8 à 15, case « unis2 ») : bois clair des mâts, orange des matelas et des banderoles, jaune fluo
## des jalons de crête, acier sombre des chaînes ; le reste libre.
const BOIS_CLAIR: Color = Color(0.80, 0.62, 0.36)
const ORANGE: Color = Color(0.95, 0.36, 0.07)
const FLUO: Color = Color(0.86, 0.96, 0.10)
const ACIER: Color = Color(0.13, 0.13, 0.14)
const UNIS2: Array = [BOIS_CLAIR, ORANGE, FLUO, ACIER, BLANC, BLANC, BLANC, BLANC]

static var _rang: Dictionary = {}
static var _mat: StandardMaterial3D = null
static var _verrou: Mutex = Mutex.new()
static var taille: Vector2i = Vector2i.ZERO        # texture dessinée (bancs)

var _img: int = 0
var _cible: StandardMaterial3D = null
var _dessin: Callable = Callable()


static func rang(nom: String) -> int:
	return CASES.find(nom)


## Matière partagée de toutes les plaques (fil de fond compris) ; l'atlas se dessine au premier usage, sur le fil principal.
static func matiere() -> StandardMaterial3D:
	_verrou.lock()
	var m: StandardMaterial3D = _mat
	_verrou.unlock()
	return m if m != null else FilPrincipal.demander(_matiere_neuve)


static func _matiere_neuve() -> StandardMaterial3D:
	_verrou.lock()
	var neuve: bool = _mat == null
	_verrou.unlock()
	if neuve:
		var m: StandardMaterial3D = matiere_vide("atlas_panneaux")
		_verrou.lock()
		_mat = m
		_verrou.unlock()
		if DisplayServer.get_name() != "headless":
			_demander.call_deferred()
	return _mat


static func _demander() -> void:
	var px: int = 96 if OS.has_feature("web") else 160
	var sv: SubViewport = SubViewport.new()
	sv.size = Vector2i(COL * px, LIG * px * 4 / 3)
	sv.disable_3d = true
	sv.render_target_update_mode = SubViewport.UPDATE_ONCE
	taille = sv.size
	dessiner(sv, _mat, Callable())


## Dessine une cible de rendu une fois (`dessin`, appelé avec le Control ; sans lui, l'atlas des plaques), puis la relit dans
## la matière `m` et la libère. Fil principal.
static func dessiner(sv: SubViewport, m: StandardMaterial3D, dessin: Callable) -> void:
	var c: Control = (load("res://scripts/panneaux_atlas.gd") as GDScript).new()
	c.size = Vector2(sv.size)
	c.set("_cible", m)
	c.set("_dessin", dessin)
	sv.add_child(c)
	(Engine.get_main_loop() as SceneTree).root.add_child(sv)


## Matière d'une face réfléchissante : à contre-jour, sans l'émission, le bleu virait au noir.
static func matiere_vide(nom: String) -> StandardMaterial3D:
	var m: StandardMaterial3D = StandardMaterial3D.new()
	m.resource_name = nom
	m.roughness = 0.55
	m.albedo_color = Color(0.8, 0.8, 0.8)
	m.emission_enabled = true
	m.emission = Color(0, 0, 0)
	m.emission_operator = BaseMaterial3D.EMISSION_OP_MULTIPLY
	m.emission_energy_multiplier = 0.22
	m.set_meta(&"peinture", true)
	RemonteeKit.peinture(m, RemonteeKit.PEINT_TRANSLUCIDE)      # (la nuit, plus rien à réfléchir : elle suit le jour)
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	return m


func _process(_d: float) -> void:
	_img += 1
	if _img < 4:
		return
	set_process(false)
	var sv: SubViewport = get_parent()
	var img: Image = sv.get_texture().get_image()
	sv.queue_free()
	if img == null or img.is_empty():
		return
	img.convert(Image.FORMAT_RGB8)
	img.generate_mipmaps()
	var t: ImageTexture = ImageTexture.create_from_image(img)
	_cible.albedo_color = Color(1, 1, 1)
	_cible.albedo_texture = t
	_cible.emission = Color(1, 1, 1)
	_cible.emission_texture = t


# --- dessin ----------------------------------------------------------------------------------------------------------

func _draw() -> void:
	if _dessin.is_valid():
		_dessin.call(self)
		return
	draw_rect(Rect2(Vector2.ZERO, size), BLANC)
	var e: float = size.x / (COL * UNITE.x)
	for k in range(CASES.size()):
		draw_set_transform(Vector2(k % COL, k / COL) * UNITE * e, 0.0, Vector2(e, e))
		_case(String(CASES[k]))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _texte(t: String, y: float, h: float, coul: Color, x: float = 48.0, l: float = 88.0) -> void:
	var f: Font = PanneauPiste.police_arrondie(800)
	var w: float = f.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, 64).x / 64.0 * h
	var hh: float = h * minf(1.0, l / maxf(w, 0.1))
	w *= hh / h
	# (écrit en grand puis réduit : à la taille de l'unité, les avances s'arrondissent au pixel)
	var tr: Transform2D = Transform2D(0.0, Vector2.ZERO)
	tr = _repere()
	draw_set_transform(tr.origin + Vector2(x - w * 0.5, y) * tr.x.x, 0.0, Vector2.ONE * tr.x.x * hh / 64.0)
	draw_string(f, Vector2.ZERO, t, HORIZONTAL_ALIGNMENT_LEFT, -1, 64, coul)
	draw_set_transform(tr.origin, 0.0, Vector2.ONE * tr.x.x)


var _k_case: int = 0


func _repere() -> Transform2D:
	var e: float = size.x / (COL * UNITE.x)
	return Transform2D(Vector2(e, 0), Vector2(0, e), Vector2(_k_case % COL, _k_case / COL) * UNITE * e)


func _l(pts: Array, coul: Color, w: float) -> void:
	draw_polyline(PackedVector2Array(pts), coul, w, true)
	for p in pts:
		draw_circle(p, w * 0.5, coul)


func _fond(coul: Color, bord: Color) -> void:
	draw_rect(Rect2(0, 0, 96, 128), bord)
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	sb.bg_color = coul
	sb.set_corner_radius_all(9)
	draw_style_box(sb, Rect2(2.5, 2.5, 91, 123))


func _rond_bleu() -> void:
	_fond(BLANC, GRIS)
	draw_circle(Vector2(48, 50), 41, BLEU)


## Rond d'interdiction : blanc cerclé de rouge ; la barre se passe après le pictogramme (_barre).
func _rond_rouge() -> void:
	_fond(BLANC, GRIS)
	draw_circle(Vector2(48, 50), 41, ROUGE)
	draw_circle(Vector2(48, 50), 34, BLANC)


func _barre() -> void:
	var d: Vector2 = Vector2(1, 1).normalized() * 36.0
	draw_line(Vector2(48, 50) - d, Vector2(48, 50) + d, ROUGE, 7.0, true)


func _tri(coul: Color) -> void:
	draw_rect(Rect2(0, 0, 96, 128), NOIR)
	draw_colored_polygon(PackedVector2Array([Vector2(48, 13), Vector2(87, 81), Vector2(9, 81)]), coul)


func _fleche(a: Vector2, b: Vector2, coul: Color, w: float, tete: float) -> void:
	var u: Vector2 = (b - a).normalized()
	var n: Vector2 = Vector2(-u.y, u.x)
	draw_line(a, b - u * tete * 0.8, coul, w, true)
	draw_colored_polygon(PackedVector2Array([b, b - u * tete + n * tete * 0.75, b - u * tete - n * tete * 0.75]), coul)


## Skieur debout vu de dos sur deux skis (tiré par une perche).
func _debout(o: Vector2, k: float, coul: Color) -> void:
	draw_circle(o + Vector2(0, -26) * k, 5.0 * k, coul)
	_l([o + Vector2(0, -19) * k, o + Vector2(0, -4) * k], coul, 9.0 * k)
	_l([o + Vector2(-3, -2) * k, o + Vector2(-4, 14) * k], coul, 5.0 * k)
	_l([o + Vector2(3, -2) * k, o + Vector2(4, 14) * k], coul, 5.0 * k)


## Siège de profil (il va vers la droite) et son passager ; `spat` relève les skis ; `gc` : angle du garde-corps (°, 0 baissé).
func _siege(o: Vector2, coul: Color, spat: float, gc: float, passager: bool = true) -> void:
	_l([o + Vector2(-10, -34), o + Vector2(-15, -30), o + Vector2(-15, 6), o + Vector2(12, 6)], coul, 3.4)
	if passager:
		draw_circle(o + Vector2(-5, -20), 5.4, coul)
		_l([o + Vector2(-7, -11), o + Vector2(-7, 0), o + Vector2(11, 0), o + Vector2(15, 15)], coul, 7.0)
		var u: Vector2 = Vector2(cos(spat), -sin(spat))
		_l([o + Vector2(16, 18) - u * 11.0, o + Vector2(16, 18) + u * 16.0], coul, 3.0)
	if gc > -900.0:
		var piv: Vector2 = o + Vector2(-13, -26)
		var a: float = deg_to_rad(gc)
		var v: Vector2 = Vector2(cos(a), sin(a))
		_l([piv, piv + v * 32.0, piv + v * 32.0 + Vector2(-v.y, v.x) * 7.0], coul, 3.0)


func _main_perche(coul: Color) -> void:
	# perche oblique et sa rondelle, main refermée dessus
	_l([Vector2(62, 20), Vector2(46, 66)], coul, 4.0)
	draw_circle(Vector2(45, 70), 8.0, coul)
	draw_circle(Vector2(52, 48), 7.0, coul)
	_l([Vector2(52, 48), Vector2(34, 44), Vector2(24, 52)], coul, 7.0)


func _case(nom: String) -> void:
	_k_case = CASES.find(nom)
	match nom:
		"bande_a":
			# banderole « ralentir » (moitié haute, sur deux cases) et « zone débutants » (moitié basse)
			draw_rect(Rect2(0, 0, 192, 64), BLANC)
			for k in range(16):
				if k % 2 == 0:
					draw_rect(Rect2(k * 12, 0, 12, 5), ROUGE)
					draw_rect(Rect2(k * 12, 59, 12, 5), ROUGE)
			draw_rect(Rect2(0, 5, 192, 54), ROUGE)
			draw_colored_polygon(PackedVector2Array([Vector2(29, 9), Vector2(55, 54), Vector2(3, 54)]), NOIR)
			draw_colored_polygon(PackedVector2Array([Vector2(29, 15), Vector2(50, 51), Vector2(8, 51)]), JAUNE)
			_l([Vector2(29, 28), Vector2(29, 40)], NOIR, 4.5)
			draw_circle(Vector2(29, 46.5), 2.6, NOIR)
			_texte("RALENTIR", 43, 31, NOIR, 123, 126)
			draw_rect(Rect2(0, 64, 192, 64), VERT)
			draw_rect(Rect2(3, 67, 186, 58), BLANC)
			draw_rect(Rect2(5, 69, 182, 54), VERT)
			_texte("ZONE DÉBUTANTS", 94, 20, BLANC, 96, 172)
			_texte("ralentissez", 115, 18, BLANC, 96, 172)
		"bande_b":
			pass
		"unis":
			for k in range(8):
				draw_rect(Rect2((k % 2) * 48, (k / 2) * 32, 48, 32), UNIS[k])
		"unis2":
			for k in range(8):
				draw_rect(Rect2((k % 2) * 48, (k / 2) * 32, 48, 32), UNIS2[k])
		"ferme_a":
			# banderole « fermé » en quatre langues (moitié haute, sur deux cases) : blanche à liseré rouge et blanc,
			# disque rouge au milieu ; moitié basse de la première case : plaque rouge « fermé » du poteau à chaîne
			draw_rect(Rect2(0, 0, 192, 64), BLANC)
			for k in range(16):
				if k % 2 == 0:
					draw_rect(Rect2(k * 12, 0, 12, 4), ROUGE)
					draw_rect(Rect2(k * 12 + 12, 60, 12, 4), ROUGE)
			for k in range(4):
				draw_rect(Rect2(0, k * 16, 4, 8), ROUGE)
				draw_rect(Rect2(188, k * 16 + 8, 4, 8), ROUGE)
			draw_circle(Vector2(96, 32), 21.0, ROUGE)
			draw_circle(Vector2(96, 32), 15.5, BLANC)
			_texte("FERMÉ", 28, 23, NOIR, 40, 62)
			_texte("CLOSED", 53, 23, NOIR, 40, 62)
			_texte("GESPERRT", 28, 23, NOIR, 153, 64)
			_texte("CHIUSO", 53, 23, NOIR, 153, 64)
			draw_rect(Rect2(0, 64, 96, 64), ROUGE)
			draw_rect(Rect2(3, 67, 90, 58), BLANC)
			draw_rect(Rect2(4.5, 68.5, 87, 55), ROUGE)
			_texte("CLOSED", 82, 12, BLANC, 48, 80)
			_texte("GESCHLOSSEN", 94, 12, BLANC, 48, 80)
			draw_rect(Rect2(10, 98, 76, 1.5), BLANC)
			_texte("FERMÉ", 119, 21, BLANC, 48, 80)
		"ferme_b", "avis_b":
			pass
		"avis_a":
			# banderoles orange sur deux cases : « avalanches » à triangle jaune (moitié haute), « passage interdit » à
			# disque de sens interdit (moitié basse)
			draw_rect(Rect2(0, 0, 192, 128), ORANGE)
			draw_colored_polygon(PackedVector2Array([Vector2(96, 5), Vector2(126, 57), Vector2(66, 57)]), NOIR)
			draw_colored_polygon(PackedVector2Array([Vector2(96, 13), Vector2(119, 53), Vector2(73, 53)]), JAUNE)
			draw_colored_polygon(PackedVector2Array([Vector2(80, 52), Vector2(96, 29), Vector2(99, 52)]), NOIR)
			for q in [Vector2(101, 38), Vector2(105, 44), Vector2(103, 49), Vector2(110, 50)]:
				draw_circle(q, 2.3, NOIR)
			_texte("AVALANCHES", 28, 21, NOIR, 33, 60)
			_texte("LAWINEN", 52, 21, NOIR, 33, 60)
			_texte("VALANGHE", 28, 21, NOIR, 159, 60)
			_texte("AVALANCHE", 52, 21, NOIR, 159, 60)
			draw_rect(Rect2(0, 63.5, 192, 1), NOIR)
			draw_circle(Vector2(27, 96), 20.0, ROUGE)
			draw_rect(Rect2(13, 92, 28, 8), BLANC)
			_texte("PASSAGE INTERDIT", 98, 24, NOIR, 119, 134)
			_texte("NO ENTRY · KEIN DURCHGANG", 117, 13, NOIR, 119, 134)
		"ralentir_haut":
			# banderole haute orange : triangle jaune de croisement, « ralentir » en quatre langues
			draw_rect(Rect2(0, 0, 96, 128), NOIR)
			draw_rect(Rect2(2.5, 2.5, 91, 123), ORANGE)
			draw_colored_polygon(PackedVector2Array([Vector2(48, 7), Vector2(82, 65), Vector2(14, 65)]), NOIR)
			draw_colored_polygon(PackedVector2Array([Vector2(48, 16), Vector2(74, 60.5), Vector2(22, 60.5)]), JAUNE)
			_l([Vector2(40, 38), Vector2(56, 54)], NOIR, 4.5)
			_l([Vector2(56, 38), Vector2(40, 54)], NOIR, 4.5)
			_texte("RALENTIR", 84, 18, NOIR, 48, 84)
			_texte("SLOW", 98, 13, NOIR, 48, 84)
			_texte("LANGSAM", 110, 13, NOIR, 48, 84)
			_texte("RALLENTARE", 122, 13, NOIR, 48, 84)
		"ruban":
			draw_rect(Rect2(0, 0, 96, 128), ORANGE)
			_l([Vector2(60, 36), Vector2(36, 64), Vector2(60, 92)], NOIR, 11.0)
		"0", "1", "2", "3", "4", "5", "6", "7", "8", "9", "m":
			draw_rect(Rect2(0, 0, 96, 128), BLEU)
			_texte(nom, 108, 128 if nom != "m" else 100, BLANC, 48, 90)
		"arrivee_siege":
			# plaque bleue : le siège monte le long du câble vers la gare ; la distance vient dessous
			_fond(BLEU, BLANC)
			_l([Vector2(12, 74), Vector2(66, 28), Vector2(88, 28)], BLANC, 3.0)
			_fleche(Vector2(26, 48), Vector2(56, 22), BLANC, 6.0, 15.0)
			_l([Vector2(18, 48), Vector2(18, 62), Vector2(30, 62)], BLANC, 4.0)
			_l([Vector2(68, 14), Vector2(90, 14)], BLANC, 4.0)
			_l([Vector2(79, 14), Vector2(79, 28)], BLANC, 4.0)
		"arrivee_perche":
			draw_rect(Rect2(0, 0, 96, 128), BLEU)
			_texte("ARRIVÉE", 34, 19, BLANC, 48, 68)
			_texte("à", 47, 15, BLANC)
		"slalom":
			_rond_rouge()
			for dx in [0.0, 11.0]:
				var pts: PackedVector2Array = PackedVector2Array()
				for k in range(25):
					var u: float = k / 24.0
					pts.append(Vector2(42 + dx + 9.0 * sin(u * TAU * 1.1 + 0.4), 77 - 54 * u))
				draw_polyline(pts, NOIR, 3.6, true)
			_barre()
			_texte("NE PAS SLALOMER", 113, 15, NOIR)
		"pas_lacher":
			_rond_rouge()
			_main_perche(NOIR)
			_barre()
			_texte("NE PAS LÂCHER", 107, 13, NOIR)
			_texte("AVANT L'ARRIVÉE", 121, 12, NOIR)
		"pas_quitter":
			_rond_rouge()
			_l([Vector2(38, 78), Vector2(38, 26)], NOIR, 2.6)
			_l([Vector2(45, 78), Vector2(45, 26)], NOIR, 2.6)
			draw_arc(Vector2(72, 72), 22, PI, PI * 1.45, 14, NOIR, 3.0, true)
			_fleche(Vector2(56, 52), Vector2(74, 42), NOIR, 5.0, 12.0)
			_barre()
			_texte("RESTEZ DANS", 107, 13, NOIR)
			_texte("LA TRACE", 121, 13, NOIR)
		"pas_balancer":
			_rond_rouge()
			_l([Vector2(48, 22), Vector2(48, 50)], NOIR, 3.0)
			_l([Vector2(34, 50), Vector2(34, 64), Vector2(62, 64)], NOIR, 4.5)
			draw_arc(Vector2(48, 30), 40, PI * 0.30, PI * 0.42, 8, NOIR, 3.0, true)
			draw_arc(Vector2(48, 30), 40, PI * 0.58, PI * 0.70, 8, NOIR, 3.0, true)
			_barre()
			_texte("NE PAS SE", 107, 13, NOIR)
			_texte("BALANCER", 121, 13, NOIR)
		"pas_lever":
			_rond_rouge()
			_l([Vector2(28, 28), Vector2(28, 62), Vector2(48, 62)], NOIR, 4.0)
			draw_circle(Vector2(54, 30), 5.5, NOIR)
			_l([Vector2(52, 40), Vector2(48, 54), Vector2(58, 64), Vector2(56, 76)], NOIR, 6.0)
			_barre()
			_texte("NE PAS SE LEVER", 107, 13, NOIR)
			_texte("NE PAS SAUTER", 121, 13, NOIR)
		"batons":
			# (photo) deux bâtons serrés dans une main, dragonnes pendantes ; ni barre ni texte
			_rond_bleu()
			for m in [-1.0, 1.0]:
				_l([Vector2(48 + m * 9, 15), Vector2(48 + m * 1.5, 50)], BLANC, 2.6)
				_l([Vector2(48 + m * 9 - 4, 14), Vector2(48 + m * 9 + 4, 14)], BLANC, 3.0)
				_l([Vector2(48 + m * 9, 16), Vector2(48 + m * 13, 28), Vector2(48 + m * 11, 36), Vector2(48 + m * 6, 34), Vector2(48 + m * 7, 24), Vector2(48 + m * 9, 16)], BLANC, 1.8)
				_l([Vector2(48 + m * 1.5, 66), Vector2(48 + m * 8, 88)], BLANC, 2.6)
			_l([Vector2(41, 56), Vector2(15, 60)], BLANC, 13.0)
			for k in range(4):
				_l([Vector2(42, 48 + k * 6.2), Vector2(56, 47 + k * 6.2)], BLANC, 5.2)
			_texte("BÂTONS DANS", 107, 13, NOIR)
			_texte("UNE MAIN", 121, 13, NOIR)
		"file":
			# (photo) un par un, en file : silhouette pleine, deux autres au trait derrière elle
			draw_rect(Rect2(0, 0, 96, 128), BLEU_FILE)
			for k in [2, 1, 0]:
				var o: Vector2 = Vector2(38 + k * 11, 64 - k * 5)
				for passe in ([[BLANC, 1.8], [BLEU_FILE, 0.0]] if k > 0 else [[BLANC, 0.0]]):
					var c: Color = passe[0]
					var w: float = passe[1]
					draw_circle(o + Vector2(0, -34), 7.5 + w, c)
					_l([o + Vector2(-4, -18), o + Vector2(-4, 6)], c, 10.0 + w * 2.0)
					_l([o + Vector2(4, -18), o + Vector2(4, 6)], c, 10.0 + w * 2.0)
					_l([o + Vector2(-10, -18), o + Vector2(-14, 4)], c, 5.0 + w * 2.0)
					_l([o + Vector2(10, -18), o + Vector2(13, 4)], c, 5.0 + w * 2.0)
					_l([o + Vector2(-5, 8), o + Vector2(-7, 38), o + Vector2(-12, 40)], c, 7.0 + w * 2.0)
					_l([o + Vector2(5, 8), o + Vector2(5, 40)], c, 7.0 + w * 2.0)
		"go":
			# (photo) avancer sur la planche de départ, puis partir avec la perche
			_fond(NUIT.lerp(BLEU, 0.75), BLANC)
			_texte("GO", 24, 15, BLANC, 58.0, 30.0)
			for k in range(2):
				var y: float = 52.0 + k * 50.0
				var x: float = 34.0 + k * 22.0
				_l([Vector2(10, y - 3), Vector2(52, y - 3), Vector2(86, y + 9)], BLANC, 1.3)
				draw_circle(Vector2(x, y - 30), 3.6, BLANC)
				_l([Vector2(x, y - 24), Vector2(x - 1, y - 14), Vector2(x + 2, y - 5)], BLANC, 4.0)
				_l([Vector2(x + 1, y - 23), Vector2(x + 10, y - 19)], BLANC, 1.8)
				_l([Vector2(x - 9, y - 4), Vector2(x + 12, y - 4 + k * 5)], BLANC, 1.8)
				var xp: float = 78.0 if k == 0 else x + 11.0
				_l([Vector2(xp, y - 42), Vector2(xp - 2, y - 2)], BLANC, 1.0)
				_l([Vector2(xp - 5, y - 1), Vector2(xp + 1, y - 1)], BLANC, 2.6)
				_fleche(Vector2(x + 12, y - 12) if k == 0 else Vector2(x - 26, y - 18), Vector2(x + 26, y - 12) if k == 0 else Vector2(x - 12, y - 18), BLANC, 3.6, 7.0)
				if k == 1:
					_fleche(Vector2(x + 16, y - 18), Vector2(x + 30, y - 18), BLANC, 3.6, 7.0)
		"difficile":
			# (photo) triangle à liseré, coin noir pointe en bas et skieur tiré ; bandeau dessous
			draw_rect(Rect2(0, 0, 96, 128), JAUNE)
			_l([Vector2(48, 12), Vector2(81, 82), Vector2(15, 82), Vector2(48, 12)], NOIR, 2.6)
			draw_colored_polygon(PackedVector2Array([Vector2(26, 46), Vector2(70, 46), Vector2(48, 79)]), NOIR)
			draw_circle(Vector2(41, 50.5), 2.5, JAUNE)
			_l([Vector2(42.5, 55), Vector2(45, 62)], JAUNE, 3.0)
			_l([Vector2(45, 62), Vector2(50.5, 62), Vector2(50, 67.5)], JAUNE, 1.9)
			_l([Vector2(42.5, 55.5), Vector2(51, 55.5)], JAUNE, 1.5)
			_l([Vector2(55, 47.5), Vector2(48.5, 61)], JAUNE, 0.9)
			_l([Vector2(43, 71), Vector2(57.5, 64.5)], JAUNE, 1.3)
			_l([Vector2(9, 91), Vector2(87, 91), Vector2(87, 107), Vector2(9, 107), Vector2(9, 91)], NOIR, 1.4)
			_texte("TÉLÉSKI DIFFICILE", 103, 11, NOIR, 48.0, 74.0)
		"prise":
			# (photo) mode d'emploi : une main prend la perche au magasin, l'autre tient les bâtons, départ au feu vert
			_fond(BLANC, NUIT)
			draw_rect(Rect2(0, 116, 96, 12), NUIT)
			for k in range(8):
				_l([Vector2(17 + k * 3.6, 9), Vector2(11 + k * 3.6, 56)], NUIT, 1.1)
			_l([Vector2(6, 92), Vector2(9, 62), Vector2(30, 58)], NUIT, 1.6)
			for k in range(3):
				draw_arc(Vector2(13 + k * 6, 66), 3.4, 0, TAU, 16, NUIT, 1.4, true)
			_l([Vector2(63, 8), Vector2(58, 36)], NUIT, 1.6)
			draw_circle(Vector2(57, 39), 4.2, JAUNE.darkened(0.25))
			_fleche(Vector2(47, 15), Vector2(57, 15), NUIT, 3.0, 6.0)
			draw_circle(Vector2(47, 36), 7.0, JAUNE)
			_l([Vector2(47, 51), Vector2(46, 70)], JAUNE, 13.0)
			_l([Vector2(41, 49), Vector2(31, 58), Vector2(24, 63)], JAUNE, 5.0)
			_l([Vector2(53, 49), Vector2(61, 60), Vector2(68, 66)], JAUNE, 5.0)
			_l([Vector2(43, 74), Vector2(40, 100)], JAUNE, 6.0)
			_l([Vector2(50, 74), Vector2(50, 97)], JAUNE, 6.0)
			_l([Vector2(30, 111), Vector2(50, 100)], JAUNE, 4.0)
			_l([Vector2(40, 112), Vector2(62, 97)], JAUNE, 4.0)
			_l([Vector2(76, 58), Vector2(54, 82)], NUIT, 1.5)
			_l([Vector2(79, 61), Vector2(57, 85)], NUIT, 1.5)
			_l([Vector2(84, 92), Vector2(84, 24)], JAUNE, 2.4)
			draw_rect(Rect2(76, 20, 14, 28), JAUNE)
			draw_circle(Vector2(83, 27), 4.0, NUIT)
			for k in range(8):
				var a: float = k * TAU / 8.0
				_l([Vector2(83, 40), Vector2(83, 40) + Vector2(cos(a), sin(a)) * 9.0], BLANC, 2.0)
			draw_circle(Vector2(83, 40), 5.0, Color(0.05, 0.60, 0.25))
		"abaisser", "relever":
			_rond_bleu()
			_siege(Vector2(44, 58), BLANC, 0.0, 12.0 if nom == "abaisser" else -28.0)
			var c: Vector2 = Vector2(31, 34)
			draw_arc(c, 42 if nom == "abaisser" else 36, deg_to_rad(-30 if nom == "abaisser" else -18), deg_to_rad(12), 12, BLANC, 3.6, true)
			var af: float = deg_to_rad(20.0 if nom == "abaisser" else -24.0)
			var tg: Vector2 = Vector2(-sin(af), cos(af)) * (1.0 if nom == "abaisser" else -1.0)
			var pf: Vector2 = c + Vector2(cos(af), sin(af)) * (42.0 if nom == "abaisser" else 36.0)
			_fleche(pf - tg * 4.0, pf + tg * 6.0, BLANC, 3.0, 11.0)
			_texte("ABAISSEZ" if nom == "abaisser" else "RELEVEZ", 107, 14, NOIR)
			_texte("LE GARDE-CORPS", 121, 12, NOIR)
		"spatules":
			_rond_bleu()
			_siege(Vector2(38, 54), BLANC, 0.45, -999.0)
			_fleche(Vector2(76, 58), Vector2(76, 36), BLANC, 5.0, 13.0)
			_texte("LEVEZ", 107, 14, NOIR)
			_texte("LES SPATULES", 121, 13, NOIR)
		"debarquez":
			_rond_bleu()
			_l([Vector2(34, 18), Vector2(24, 24), Vector2(24, 62), Vector2(40, 62)], BLANC, 3.6)
			_fleche(Vector2(30, 52), Vector2(46, 44), BLANC, 6.0, 12.0)
			draw_circle(Vector2(66, 32), 6.0, BLANC)
			_l([Vector2(62, 41), Vector2(52, 52), Vector2(60, 62), Vector2(56, 75)], BLANC, 7.5)
			_l([Vector2(62, 43), Vector2(68, 54)], BLANC, 4.0)
			_l([Vector2(20, 79), Vector2(76, 79)], BLANC, 2.6)
			_texte("DÉBARQUEZ ICI", 114, 15, NOIR)
		"asseyez":
			_rond_bleu()
			_siege(Vector2(42, 48), BLANC, 0.0, -999.0)
			_l([Vector2(20, 76), Vector2(76, 76)], BLANC, 2.6)
			_fleche(Vector2(72, 24), Vector2(58, 40), BLANC, 5.0, 12.0)
			_texte("ASSEYEZ-VOUS ICI", 114, 15, NOIR)
		"lachez":
			_rond_bleu()
			_texte("LÂCHEZ", 47, 21, BLANC, 48, 70)
			_texte("ICI", 71, 21, BLANC, 48, 70)
			_texte("LA PERCHE", 114, 15, NOIR)
		"paralleles":
			_rond_bleu()
			_debout(Vector2(48, 50), 1.15, BLANC)
			_l([Vector2(43, 84), Vector2(43, 58)], BLANC, 3.0)
			_l([Vector2(53, 84), Vector2(53, 58)], BLANC, 3.0)
			_texte("SKIS PARALLÈLES", 114, 15, NOIR)
		"enfants":
			_rond_bleu()
			_debout(Vector2(36, 54), 1.15, BLANC)
			_debout(Vector2(62, 62), 0.75, BLANC)
			_l([Vector2(40, 42), Vector2(58, 52)], BLANC, 3.6)
			_texte("ENFANTS < 1,25 m", 107, 13, NOIR)
			_texte("ACCOMPAGNÉS", 121, 13, NOIR)
		"attendez":
			_rond_bleu()
			_debout(Vector2(48, 48), 1.1, BLANC)
			_l([Vector2(22, 72), Vector2(74, 72)], BLANC, 5.0)
			_texte("ATTENDEZ ICI", 114, 15, NOIR)
		"stop_vert":
			# grand carré vert du panneau d'arrêt d'urgence (96 × 117)
			draw_rect(Rect2(0, 0, 96, 128), VERT)
			_texte("EMERGENCY STOP", 10, 7, BLANC, 27, 45)
			_texte("NOTSTOP", 10, 7, BLANC, 81, 23)
			_l([Vector2(17, 15), Vector2(79, 15), Vector2(79, 73), Vector2(17, 73), Vector2(17, 15)], BLANC, 1.6)
			_texte("STOP", 48, 23, BLANC, 48, 54)
			_fleche(Vector2(48, 51), Vector2(48, 70), BLANC, 15.0, 14.0)
			_texte("PARADA", 86, 6.5, BLANC, 25, 42)
			_texte("DE EMERGENCIA", 92.5, 6.5, BLANC, 25, 42)
			_texte("ARRESTO", 86, 6.5, BLANC, 73, 38)
			_texte("DI EMERGENZA", 92.5, 6.5, BLANC, 73, 38)
			_texte("ARRÊT", 105, 7, BLANC)
			_texte("D'URGENCE", 112, 7, BLANC)
		"stop_en", "stop_de", "stop_es", "stop_fr", "stop_it":
			# (cartouche dans le haut de la case : 96 × 70)
			draw_rect(Rect2(0, 0, 96, 128), BLANC)
			_l([Vector2(2, 2), Vector2(94, 2), Vector2(94, 68), Vector2(2, 68), Vector2(2, 2)], VERT, 1.0)
			for k in range(6):
				if STOP_TEXTES[nom][k] != "":
					_texte(STOP_TEXTES[nom][k], 12.5 + k * 10.0 + (2.0 if k == 5 else 0.0), 10.0 if k < 5 else 6.5, NOIR, 48.0, 86.0)
		"fleche_g", "fleche_d":
			draw_rect(Rect2(0, 0, 96, 128), BLANC)
			draw_circle(Vector2(48, 48), 43, BLEU)
			if nom == "fleche_g":
				_fleche(Vector2(76, 48), Vector2(18, 48), BLANC, 13.0, 25.0)
			else:
				_fleche(Vector2(20, 48), Vector2(78, 48), BLANC, 13.0, 25.0)
		"interdit":
			draw_rect(Rect2(0, 0, 96, 128), ROUGE)
			draw_circle(Vector2(48, 48), 37, BLEU)
			draw_line(Vector2(22, 22), Vector2(74, 74), ROUGE, 8.0, true)
		"sens_interdit":
			draw_rect(Rect2(0, 0, 96, 128), BLANC)
			draw_circle(Vector2(48, 48), 43, ROUGE)
			draw_rect(Rect2(17, 40, 62, 16), BLANC)
		"virage_g", "virage_d":
			_tri(JAUNE)
			var s: float = -1.0 if nom == "virage_g" else 1.0
			_l([Vector2(48 - s * 8, 76), Vector2(48 - s * 8, 56), Vector2(48, 49)], NOIR, 6.0)
			_fleche(Vector2(48 - s * 2, 49), Vector2(48 + s * 17, 49), NOIR, 6.0, 13.0)
		"par1", "par2", "par3", "par4", "par5", "par6", "par8":
			var n: int = int(nom.substr(3))
			_fond(BLEU, BLANC)
			_texte("PRÉSENTEZ-VOUS", 22, 13, BLANC)
			for k in range(n):
				_debout(Vector2(48 + (k - (n - 1) * 0.5) * minf(16.0, 78.0 / n), 62), clampf(6.0 / n, 0.62, 1.1), BLANC)
			_texte("%d PAR %d" % [n, n], 114, 26, BLANC)
		"chevron":
			draw_rect(Rect2(0, 0, 96, 128), Color(0.08, 0.32, 0.72))
			draw_rect(Rect2(0, 0, 96, 9), NOIR)
			draw_rect(Rect2(0, 119, 96, 9), NOIR)
			_l([Vector2(36, 34), Vector2(60, 64), Vector2(36, 94)], BLANC, 11.0)
		"danger":
			_tri(JAUNE)
			_l([Vector2(48, 36), Vector2(48, 58)], NOIR, 7.0)
			draw_circle(Vector2(48, 71), 4.4, NOIR)
		"croisement":
			_tri(JAUNE)
			_l([Vector2(48, 38), Vector2(48, 76)], NOIR, 8.0)
			_l([Vector2(29, 60), Vector2(67, 60)], NOIR, 8.0)
		"croisement_tk":
			_tri(JAUNE)
			_debout(Vector2(43, 63), 0.72, NOIR)
			_l([Vector2(43, 60), Vector2(62, 44)], NOIR, 2.6)
			_l([Vector2(34, 76), Vector2(64, 76)], NOIR, 2.6)
		"avalanche":
			_tri(JAUNE)
			draw_colored_polygon(PackedVector2Array([Vector2(20, 77), Vector2(50, 40), Vector2(54, 77)]), NOIR)
			for q in [Vector2(56, 52), Vector2(63, 60), Vector2(58, 66), Vector2(68, 70), Vector2(60, 75), Vector2(74, 77)]:
				draw_circle(q, 4.0, NOIR)
		"forte_pente":
			# plaque jaune entière (photo) : triangle à liseré noir, coin de pente, skieur à la perche ; longueur écrite dessous
			draw_rect(Rect2(0, 0, 96, 128), JAUNE)
			_l([Vector2(48, 11), Vector2(84, 82), Vector2(12, 82), Vector2(48, 11)], NOIR, 5.0)
			draw_colored_polygon(PackedVector2Array([Vector2(18, 82), Vector2(68.5, 48), Vector2(84, 82)]), NOIR)
			_l([Vector2(49, 58.5), Vector2(65, 47.7)], NOIR, 1.1)
			_l([Vector2(57.5, 20), Vector2(54, 38)], NOIR, 1.1)
			draw_circle(Vector2(47.3, 33.5), 2.4, NOIR)
			_l([Vector2(48, 38.5), Vector2(54, 37.5)], NOIR, 1.9)
			_l([Vector2(48, 38.5), Vector2(49.8, 46.5)], NOIR, 3.0)
			_l([Vector2(49.8, 46.5), Vector2(54, 48), Vector2(56.5, 54)], NOIR, 2.2)
			_texte(">50%", 76, 10.5, JAUNE, 62.0, 24.0)
			for v in [Vector2(41, 62), Vector2(60, 66)]:
				draw_circle(v, 1.5, GRIS)
		"petits_noirs":
			draw_rect(Rect2(0, 0, 96, 128), JAUNE)
			for k in range(PETITS.length()):
				_texte(PETITS[k], (k / 4) * 42.0 + 35.0, 40.0, NOIR, (k % 4) * 24.0 + 12.0, 21.0)
		"hors_piste":
			_fond(JAUNE, NOIR)
			_texte("HORS-PISTE", 26, 17, NOIR)
			_l([Vector2(10, 34), Vector2(86, 34)], NOIR, 2.6)
			_texte("NON BALISÉ", 56, 15, NOIR)
			_texte("NON SÉCURISÉ", 76, 15, NOIR)
			_texte("NON SURVEILLÉ", 96, 15, NOIR)
			_texte("risque d'avalanche", 116, 13, ROUGE)


# --- maillage --------------------------------------------------------------------------------------------------------

## Lot de plaques, poteaux et brides : un maillage, une matière, un appel de dessin.
class Lot extends RefCounted:
	var o: Vector3 = Vector3.INF             # origine du nœud (centre de portée), première pièce posée
	var V: PackedVector3Array = PackedVector3Array()
	var N: PackedVector3Array = PackedVector3Array()
	var U: PackedVector2Array = PackedVector2Array()
	var I: PackedInt32Array = PackedInt32Array()

	func _p(p: Vector3, n: Vector3, uv: Vector2) -> void:
		if o == Vector3.INF:
			o = p
		V.append(p - o)
		N.append(n)
		U.append(uv)

	static func uv_uni(k: int) -> Vector2:
		var c: int = 2 if k < 8 else RANG_UNIS2  # case « unis », puis « unis2 »
		k = k % 8
		return Vector2((c % COL + (k % 2) * 0.5 + 0.25) / COL, (c / COL + 0.125 + (k / 2) * 0.25) / LIG)

	static func uv(c: int, x: float, y: float) -> Vector2:
		return Vector2((c % COL + x / 96.0) / COL, (c / COL + y / 128.0) / LIG)

	## Plaque convexe d'épaisseur e : `pts` contour (repère de b, x vers la droite, y vers le haut, dans le sens horaire vu de face),
	## `uvs` leurs coordonnées d'atlas ; dos et tranche unis (`dos`). Face vers +Z de b.
	func contour(b: Transform3D, pts: PackedVector2Array, uvs: PackedVector2Array, e: float, dos: int, face_dos: bool = false) -> void:
		var n: int = pts.size()
		var i0: int = V.size()
		var nz: Vector3 = b.basis.z.normalized()
		var gris_: Vector2 = uv_uni(dos)
		for k in range(n):
			_p(b * Vector3(pts[k].x, pts[k].y, e), nz, uvs[k])
		for k in range(n):
			_p(b * Vector3(pts[k].x, pts[k].y, 0.0), -nz, uvs[k] if face_dos else gris_)
		for k in range(1, n - 1):
			I.append_array([i0, i0 + k, i0 + k + 1, i0 + n, i0 + n + k + 1, i0 + n + k])
		for k in range(n):
			var q: int = (k + 1) % n
			var d: Vector2 = pts[q] - pts[k]
			var nn: Vector3 = (b.basis * Vector3(-d.y, d.x, 0.0)).normalized()
			var j: int = V.size()
			for a in [Vector3(pts[k].x, pts[k].y, e), Vector3(pts[q].x, pts[q].y, e), Vector3(pts[q].x, pts[q].y, 0), Vector3(pts[k].x, pts[k].y, 0)]:
				_p(b * (a as Vector3), nn, gris_)
			I.append_array([j, j + 2, j + 1, j, j + 3, j + 2])

	## Plaque rectangulaire à coins ronds, centrée, face de la case c.
	func plaque(b: Transform3D, c: int, w: float, h: float) -> void:
		var pts: PackedVector2Array = PackedVector2Array()
		var uvs: PackedVector2Array = PackedVector2Array()
		var r: float = w * 0.09
		for q in [[1, 1, 90.0], [1, -1, 0.0], [-1, -1, -90.0], [-1, 1, -180.0]]:
			for k in range(3):
				var a: float = deg_to_rad(float(q[2]) - 45.0 * k)
				var p: Vector2 = Vector2(q[0] * (w * 0.5 - r), q[1] * (h * 0.5 - r)) + Vector2(cos(a), sin(a)) * r
				pts.append(p)
				uvs.append(Lot.uv(c, 48.0 + p.x / w * 95.0, 64.0 - p.y / h * 127.0))
		contour(b, pts, uvs, 0.012, 5)

	## Bouton coup-de-poing : disque uni épais de e, tranche comprise.
	func bouton(b: Transform3D, k: int, r: float, e: float) -> void:
		var pts: PackedVector2Array = PackedVector2Array()
		var uvs: PackedVector2Array = PackedVector2Array()
		for j in range(16):
			pts.append(Vector2(cos(-TAU * j / 16.0), sin(-TAU * j / 16.0)) * r)
			uvs.append(Lot.uv_uni(k))
		contour(b, pts, uvs, e, k)

	func disque(b: Transform3D, c: int, r: float) -> void:
		var pts: PackedVector2Array = PackedVector2Array()
		var uvs: PackedVector2Array = PackedVector2Array()
		for k in range(20):
			var a: float = -TAU * k / 20.0
			var u: Vector2 = Vector2(cos(a), sin(a))
			pts.append(u * r)
			uvs.append(Lot.uv(c, 48.0 + u.x * 45.0, 48.0 - u.y * 45.0))
		contour(b, pts, uvs, 0.012, 5)

	## Triangle de danger de côté l, pointe en haut.
	func triangle(b: Transform3D, c: int, l: float) -> void:
		var h: float = l * 0.866
		var k: float = 96.0 / l * 0.96
		var pts: PackedVector2Array = PackedVector2Array([Vector2(0, h * 0.62), Vector2(l * 0.5, -h * 0.38), Vector2(-l * 0.5, -h * 0.38)])
		var uvs: PackedVector2Array = PackedVector2Array()
		for p in pts:
			uvs.append(Lot.uv(c, 48.0 + p.x * k, 54.0 - p.y * k))
		contour(b, pts, uvs, 0.012, 5)

	## Rectangle plat d'une région de case (posé 3 mm devant une plaque) ; dos compris si `double`.
	func quad(b: Transform3D, c: int, r: Rect2, w: float, h: float, double: bool = false) -> void:
		var nz: Vector3 = b.basis.z.normalized()
		for f in ([1.0, -1.0] if double else [1.0]):
			var j: int = V.size()
			for q in [Vector2(-1, 1), Vector2(1, 1), Vector2(1, -1), Vector2(-1, -1)]:
				_p(b * Vector3(q.x * w * 0.5, q.y * h * 0.5, 0.0), nz * f,
						Lot.uv(c, r.position.x + r.size.x * (q.x * f + 1.0) * 0.5, r.position.y + r.size.y * (1.0 - q.y) * 0.5))
			I.append_array([j, j + 1, j + 2, j, j + 2, j + 3] if f > 0.0 else [j, j + 2, j + 1, j, j + 3, j + 2])

	## Nombre écrit en chiffres sur la plaque bleue, centré, hauteur h ; suffixe « m » si `metres`. Renvoie la largeur.
	func nombre(b: Transform3D, n: int, h: float, metres: bool) -> float:
		var s: String = str(n)
		var w: float = h * 0.60
		var wm: float = w if metres else 0.0
		var x: float = -(w * s.length() + wm) * 0.5 + w * 0.5
		for ch in s:
			quad(b * Transform3D(Basis.IDENTITY, Vector3(x, 0, 0)), CASES.find(ch), Rect2(9, 4, 78, 120), w, h)
			x += w
		if metres:
			quad(b * Transform3D(Basis.IDENTITY, Vector3(x, -h * 0.05, 0)), CASES.find("m"), Rect2(2, 10, 92, 112), w * 0.8, h * 0.8)
		return w * s.length()

	## Petits caractères (PETITS) de la case `nom`, centrés, hauteur h.
	func petits(b: Transform3D, s: String, nom: String, h: float) -> void:
		var w: float = h * 0.56
		for k in range(s.length()):
			var c: int = PETITS.find(s[k])
			quad(b * Transform3D(Basis.IDENTITY, Vector3((k - (s.length() - 1) * 0.5) * w, 0, 0)), CASES.find(nom),
					Rect2((c % 4) * 24 + 1, (c / 4) * 42 + 2, 22, 38), w, h)

	## Boîte unie de a à b (poteau, bride), section w (dans le sens `large`) × e, k : rang d'UNIS.
	func barre(a: Vector3, b: Vector3, w: float, e: float, k: int, large: Vector3 = Vector3.RIGHT) -> void:
		var y: Vector3 = (b - a).normalized()
		var x: Vector3 = large if absf(y.dot(large)) < 0.9 else Vector3.UP
		var z: Vector3 = x.cross(y).normalized()
		x = y.cross(z).normalized()
		var uvk: Vector2 = uv_uni(k)
		for q in [[x, z, w, e], [-x, -z, w, e], [z, -x, e, w], [-z, x, e, w]]:
			var n: Vector3 = q[0]
			var t: Vector3 = q[1]
			var j: int = V.size()
			for s in [-1.0, 1.0]:
				_p(a + n * float(q[2]) * 0.5 + t * s * float(q[3]) * 0.5, n, uvk)
				_p(b + n * float(q[2]) * 0.5 + t * s * float(q[3]) * 0.5, n, uvk)
			# (sens vérifié par banc_panneaux_remontees : normale du triangle = normale de la face)
			var g: Vector3 = (V[j + 1] - V[j]).cross(V[j + 2] - V[j])
			I.append_array([j, j + 2, j + 1, j + 1, j + 2, j + 3] if g.dot(n) > 0.0 else [j, j + 1, j + 2, j + 1, j + 3, j + 2])

	## Collier : bande de rayon r et de hauteur h autour de l'axe Y de b (12 pans, extérieur seul).
	func collier(b: Transform3D, r: float, h: float, coul: int = 5) -> void:
		var uvk: Vector2 = uv_uni(coul)
		var j: int = V.size()
		for k in range(13):
			var a: float = TAU * k / 12.0
			var n: Vector3 = Vector3(cos(a), 0, sin(a))
			for y in [-0.5, 0.5]:
				_p(b * (n * r + Vector3(0, y * h, 0)), (b.basis * n).normalized(), uvk)
		for k in range(12):
			var i: int = j + k * 2
			I.append_array([i, i + 2, i + 1, i + 1, i + 2, i + 3])

	func triangles() -> int:
		return I.size() / 3

	## Contour de la plaque « forte pente », de largeur w, centrée : triangle à pointe ronde prolongé par une bande à coins
	## ronds (case de 96 × HAUT_PENTE).
	const HAUT_PENTE: float = 118.0
	func plaque_pente(b: Transform3D, c: int, w: float) -> void:
		var pts: PackedVector2Array = PackedVector2Array()
		var uvs: PackedVector2Array = PackedVector2Array()
		for q in [[48.0, 6.5, 6.0, 153.0, 27.0], [89.5, 88.0, 6.0, 27.0, 0.0], [87.5, 109.5, 8.0, 0.0, -90.0], [8.5, 109.5, 8.0, -90.0, -180.0], [6.5, 88.0, 6.0, -180.0, -207.0]]:
			for k in range(4):
				var a: float = deg_to_rad(lerpf(q[3], q[4], k / 3.0))
				var u: Vector2 = Vector2(q[0] + cos(a) * q[2], q[1] - sin(a) * q[2])
				pts.append(Vector2(u.x - 48.0, HAUT_PENTE * 0.5 - u.y) * w / 96.0)
				uvs.append(Lot.uv(c, u.x, u.y))
		contour(b, pts, uvs, 0.012, 5)

	## Jalon rond planté en p : bandes [bas, haut, rang d'UNIS] (m au-dessus de p).
	func jalon(p: Vector3, r: float, bandes: Array) -> void:
		for e in bandes:
			collier(Transform3D(Basis.IDENTITY, p + Vector3(0, (float(e[0]) + float(e[1])) * 0.5, 0)), r, float(e[1]) - float(e[0]), e[2])
		bouton(Transform3D(Basis(Vector3.RIGHT, -PI * 0.5), p + Vector3(0, float(bandes[-1][1]) - 0.004, 0)), bandes[-1][2], r, 0.004)

	## Maillage plat (texte) enroulé sur un tube d'axe Y de b, de rayon r : peinture unie de rang k, face vers +Z.
	func peinture(b: Transform3D, arr: Array, r: float, k: int) -> void:
		if arr.size() <= Mesh.ARRAY_VERTEX or arr[Mesh.ARRAY_VERTEX] == null:
			return
		var j: int = V.size()
		for v in (arr[Mesh.ARRAY_VERTEX] as PackedVector3Array):
			var n: Vector3 = Vector3(sin(v.x / r), 0, cos(v.x / r))
			_p(b * (n * r + Vector3(0, v.y, 0)), (b.basis * n).normalized(), uv_uni(k))
		if arr[Mesh.ARRAY_INDEX] != null and not (arr[Mesh.ARRAY_INDEX] as PackedInt32Array).is_empty():
			for i in (arr[Mesh.ARRAY_INDEX] as PackedInt32Array):
				I.append(j + i)
		else:
			for i in range(V.size() - j):
				I.append(j + i)

	## Rectangle plat d'une région `r` (fractions) d'un autre atlas.
	func quad_uv(b: Transform3D, r: Rect2, w: float, h: float) -> void:
		var nz: Vector3 = b.basis.z.normalized()
		var j: int = V.size()
		for q in [Vector2(-1, 1), Vector2(1, 1), Vector2(1, -1), Vector2(-1, -1)]:
			_p(b * Vector3(q.x * w * 0.5, q.y * h * 0.5, 0.0), nz, r.position + r.size * Vector2((q.x + 1.0) * 0.5, (1.0 - q.y) * 0.5))
		I.append_array([j, j + 1, j + 2, j, j + 2, j + 3])

	func noeud(nom: String, portee: float, m: Material = null) -> MeshInstance3D:
		var arr: Array = []
		arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX] = V
		arr[Mesh.ARRAY_NORMAL] = N
		arr[Mesh.ARRAY_TEX_UV] = U
		arr[Mesh.ARRAY_INDEX] = I
		var am: ArrayMesh = ArrayMesh.new()
		am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		am.surface_set_material(0, m if m != null else (load("res://scripts/panneaux_atlas.gd") as GDScript).matiere())
		var mi: MeshInstance3D = MeshInstance3D.new()
		mi.name = nom
		mi.mesh = am
		mi.position = o
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.visibility_range_end = portee
		mi.set_meta("portee_max", portee)
		return mi
