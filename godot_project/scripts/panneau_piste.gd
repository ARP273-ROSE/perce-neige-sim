class_name PanneauPiste
extends Control
## Face d'un panneau rond de bord de piste, dessinée une fois dans une texture : disque de la couleur de la piste, liseré
## blanc, NOM de la piste en arc en haut, secteur en arc en bas. Au centre, le numéro de balise (Label3D à part : il change
## d'un panneau à l'autre, décroissant vers le bas). C'est le panneau d'origine (09/10/2026), remis le 27/12/2026 à la
## demande de l'utilisateur à la place de celui du 16/12/2026 (queue à pictos sous le disque, sans numéro de balise).

const _LISERE: float = 0.955             # rayon intérieur du liseré / rayon

var nom: String = ""
var couleur: Color = Color.BLACK
var station: String = "TIGNES"

static var _polices: Dictionary = {}


## Nunito à la graisse donnée (police variable), Liberation Sans grasse à défaut.
static func police_arrondie(graisse: int) -> Font:
	if not _polices.has(graisse):
		var base: Font = load("res://fonts/Nunito.ttf") as Font
		if base == null:
			_polices[graisse] = PolicesJeu.grasse()
		else:
			var v: FontVariation = FontVariation.new()
			v.base_font = base
			v.variation_opentype = {TextServerManager.get_primary_interface().name_to_tag("wght"): graisse}
			_polices[graisse] = v
	return _polices[graisse]


func _draw() -> void:
	var t: float = size.x
	var c: Vector2 = Vector2(t, t) * 0.5
	var r: float = t * 0.5
	draw_circle(c, r, Color(0.94, 0.94, 0.92))          # liseré
	draw_circle(c, r * _LISERE, couleur)
	var police: Font = ThemeDB.fallback_font
	var encre: Color = encre_de(couleur)
	# lettres cernées : lisibles de loin (retour d'utilisateur du 23/10/2026) ; fond clair (itinéraire) : texte noir
	var contour: Color = couleur.darkened(0.55) if encre == Color.WHITE else couleur.lightened(0.45)
	# (haute montagne : « NON SÉCURISÉ » en orange à la place du domaine)
	var bas: String = station
	var encre_bas: Color = encre
	if couleur.is_equal_approx(DomaineSkiable.COULEURS[PistesDonnees.HAUTE_MONTAGNE]):
		bas = "NON SÉCURISÉ"
		encre_bas = Color(1.0, 0.58, 0.12)
	_arc(police, nom.to_upper(), c, r * 0.70, true, encre, int(t * 0.19), deg_to_rad(170.0), contour)
	_arc(police, bas, c, r * 0.72, false, encre_bas, int(t * 0.15), deg_to_rad(150.0), contour)


## Couleur du texte et du numéro sur un panneau de cette couleur.
static func encre_de(fond: Color) -> Color:
	return Color(0.06, 0.06, 0.07) if fond.get_luminance() > 0.6 else Color.WHITE


## Taille de lettre minimale encore lisible sur la face (px de la texture) : en dessous, le texte passe sur deux lignes
## ou s'abrège (16/12/2026 : « BABY AUX CHOSALETS » mordait sur le nom de la station).
func _plancher() -> int:
	return maxi(9, int(size.x * 0.085))


## Largeur du texte telle que _arc_ligne le pose, lettre à lettre (à petite taille, les avances arrondies une à une
## dépassent la largeur de la chaîne entière : la mesure de la chaîne laissait déborder l'arc).
func _largeur(police: Font, texte: String, fs: int) -> float:
	var l: float = 0.0
	for ch in texte:
		l += police.get_string_size(ch, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	return l


## Plus grande taille ≤ taille dont l'arc tient dans `ouverture_max` au rayon donné (0 si aucune ≥ 6 px).
func _taille_arc(police: Font, texte: String, rayon: float, taille: int, ouverture_max: float) -> int:
	var fs: int = taille
	while fs >= 6:
		var l: float = _largeur(police, texte, fs)
		if l / rayon <= ouverture_max:
			return fs
		fs = mini(fs - 1, int(fs * ouverture_max * rayon / l))
	return 0


const _SEPARATEURS: String = "-–—/,"


## Coupures en deux lignes, une par espace (ou trait d'union dans un mot, gardé en fin de ligne), séparateurs de bord retirés (« ZERMATT – » / « CERVINIA » → sans le tiret).
static func _coupures(texte: String) -> Array:
	var out: Array = []
	for k in range(texte.length()):
		# (aussi au trait d'union ou à la barre d'un mot composé : « Cieloalto- » / « Bardoney »)
		var dans_mot: bool = (texte[k] == "-" or texte[k] == "/") and k > 0 and texte[k - 1] != " "
		if texte[k] != " " and not dans_mot:
			continue
		var a: String = texte.left(k + (1 if dans_mot and texte[k] == "-" else 0)).strip_edges()
		var b: String = texte.substr(k + 1).strip_edges()
		while not dans_mot and a.length() > 0 and _SEPARATEURS.contains(a[a.length() - 1]):
			a = a.left(a.length() - 1).strip_edges()
		while b.length() > 0 and _SEPARATEURS.contains(b[0]):
			b = b.substr(1).strip_edges()
		if a != "" and b != "":
			out.append(PackedStringArray([a, b]))
	return out


## Variantes de plus en plus courtes : telle quelle, sans parenthèses, puis le mot le plus long abrégé (4 lettres et
## un point), un mot de plus à chaque fois.
static func _variantes(texte: String) -> PackedStringArray:
	var v: PackedStringArray = PackedStringArray([texte])
	var t: String = RegEx.create_from_string("\\s*\\([^)]*\\)").sub(texte, "", true).strip_edges()
	if t != texte and t != "":
		v.append(t)
	for _k in range(6):
		var mots: PackedStringArray = t.split(" ", false)
		var m: int = -1
		for q in range(mots.size()):
			if mots[q].length() > 5 and not mots[q].ends_with(".") and (m < 0 or mots[q].length() > mots[m].length()):
				m = q
		if m < 0:
			break
		mots[m] = mots[m].left(4) + "."
		t = " ".join(mots)
		v.append(t)
	return v


## Disposition du texte dans son secteur : [lignes, taille]. Une ligne, ou deux (la seconde vers le centre en haut,
## la première en bas : lecture de haut en bas), à la plus grande taille qui tient ; plus courte seulement si rien ne
## tient au plancher lisible ; en dernier recours, tronquée.
func _disposer(police: Font, texte: String, rayon: float, haut: bool, taille: int, ouverture_max: float,
		interligne: float = 1.05) -> Array:
	var plancher: int = _plancher()
	for t in _variantes(texte):
		var fs1: int = _taille_arc(police, t, rayon, taille, ouverture_max)
		var mieux: Array = [PackedStringArray([t]), fs1]
		if fs1 < taille:
			for l2 in _coupures(t):
				# taille au premier ordre (largeurs proportionnelles à la taille), puis ajustée à la mesure exacte
				# (ligne intérieure : la seconde en haut, la première en bas ; l'autre garde le rayon du secteur)
				var interieure: String = l2[1] if haut else l2[0]
				var exterieure: String = l2[0] if haut else l2[1]
				var u_in: float = _largeur(police, interieure, 100) / 100.0
				var u_ex: float = _largeur(police, exterieure, 100) / 100.0
				# (deux lignes : lettres bornées, la ligne intérieure ne mord pas sur le numéro du centre)
				var fs2: int = mini(mini(taille, int(size.x * 0.125)), mini(int(ouverture_max * rayon / (u_in + ouverture_max * interligne)),
						int(ouverture_max * rayon / maxf(u_ex, 0.01))))
				while fs2 >= plancher and (_largeur(police, interieure, fs2) > ouverture_max * (rayon - fs2 * interligne)
						or _largeur(police, exterieure, fs2) > ouverture_max * rayon):
					fs2 -= 1
				# (deux lignes seulement si elles gagnent nettement : une ligne se lit mieux)
				# (à taille égale à un pixel près, la ligne extérieure la plus longue : « Point de Vue » / « Pylônes »)
				var bonus: int = 1 if exterieure.length() >= interieure.length() else 0
				var deux: bool = (mieux[0] as PackedStringArray).size() == 2
				if (deux and fs2 + bonus > int(mieux[1]) + int(mieux[2])) or (not deux and fs2 > int(mieux[1])
						and (int(mieux[1]) < plancher or fs2 * 4 > int(mieux[1]) * 5)):
					mieux = [l2, fs2, bonus]
		if int(mieux[1]) >= plancher:
			return mieux
	var court: String = _variantes(texte)[-1]
	while court.length() > 1 and _largeur(police, court + ".", plancher) / rayon > ouverture_max:
		court = court.left(court.length() - 1).strip_edges()
	return [PackedStringArray([court + "."]), plancher]


## Texte en arc : en haut, lettres tête vers l'extérieur ; en bas, tête vers le centre — toujours lisible de gauche à
## droite, dans son secteur (`ouverture_max`) : voir _disposer.
func _arc(police: Font, texte: String, c: Vector2, rayon: float, haut: bool, col: Color,
		taille: int, ouverture_max: float, contour: Color = Color(0, 0, 0, 0), interligne: float = 1.05,
		centrer: bool = false) -> void:
	if texte == "":
		return
	var d: Array = _disposer(police, texte, rayon, haut, taille, ouverture_max, interligne)
	var lignes: PackedStringArray = d[0]
	var fs: int = d[1]
	if lignes.size() == 1:
		# (centrer : une seule ligne se pose à mi-chemin des deux, comme le nom d'une ligne sur les panneaux)
		_arc_ligne(police, lignes[0], c, rayon - (fs * interligne * 0.5 if centrer else 0.0), haut, col, fs, contour)
		return
	var r_int: float = rayon - fs * interligne
	_arc_ligne(police, lignes[0], c, rayon if haut else r_int, haut, col, fs, contour)
	_arc_ligne(police, lignes[1], c, r_int if haut else rayon, haut, col, fs, contour)


func _arc_ligne(police: Font, texte: String, c: Vector2, rayon: float, haut: bool, col: Color, fs: int,
		contour: Color) -> void:
	var ouverture: float = _largeur(police, texte, fs) / rayon
	var a: float = (-PI * 0.5 - ouverture * 0.5) if haut else (PI * 0.5 + ouverture * 0.5)
	var sens: float = 1.0 if haut else -1.0
	var asc: float = police.get_ascent(fs)
	for ch in texte:
		var w: float = police.get_string_size(ch, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		var am: float = a + sens * (w * 0.5) / rayon
		var p: Vector2 = c + Vector2(cos(am), sin(am)) * rayon
		var rot: float = am + (PI * 0.5 if haut else -PI * 0.5)
		draw_set_transform(p, rot, Vector2.ONE)
		if contour.a > 0.0:
			draw_char_outline(police, Vector2(-w * 0.5, asc * 0.38), ch, fs, maxi(2, fs / 9), contour)
		draw_char(police, Vector2(-w * 0.5, asc * 0.38), ch, fs, col)
		a += sens * w / rayon
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
