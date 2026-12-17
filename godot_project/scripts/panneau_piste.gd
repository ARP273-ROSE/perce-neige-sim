class_name PanneauPiste
extends Control
## Face d'un panneau rond de bord de piste, dessinée une fois dans une texture (09/10/2026, retour d'utilisateur :
## « les panneaux des bords de piste sont nuls, ça ressemble à ça en vrai » ; 16/12/2026 : « colle au mieux au
## panneau de piste que je t'ai photographié », panneau n° 35 « Point de Vue / Pylônes / LES GRANDS MONTETS ») :
## disque de la couleur de la piste à liseré blanc ; en haut le NOM de la piste en casse mixte, une ou deux lignes
## cintrées ; au centre le NUMÉRO de la piste, très gros (rien si la piste n'en a pas : le nom descend) ; en bas le
## DOMAINE en capitales, en arc ; sous le disque une queue trapézoïdale de la même couleur, pictos « i » et croix
## rouge, puis un aplat de la couleur du panneau (sur la photo : un numéro de téléphone et un logo, jamais reproduits).
## Police sans empattement arrondie : Nunito (SIL Open Font License 1.1, fonts/).
## Cellule : largeur t = diamètre extérieur D du disque, hauteur t × RAPPORT (disque puis queue).
## Rapports mesurés sur la photo (D = 257 px) :
##   liseré : 6 px, disque intérieur 0,955 r ;
##   nom : 2 lignes, milieux à 0,74 r et 0,50 r au-dessus du centre, interligne 0,12 D, cintrées (rayon ≈ 1,25 r),
##         lettres capitales 0,10 D ;
##   numéro : capitales 0,38 D de haut, « 35 » large de 0,51 D, milieu 0,10 r sous le centre ;
##   domaine : capitales 0,065 D, milieu des lettres à 0,84 r du centre, arc de 140° environ ;
##   queue : 0,665 D sous le disque ; bords concaves : 0,58 D de large au ras du disque, 0,40 D au niveau des pictos,
##           0,22 D en bas (PROFIL_QUEUE) ; pictos carrés de 0,113 D, milieux à 0,17 D sous le disque, à ±0,087 D de
##           l'axe ; poteau de 0,15 D de diamètre.

const RAPPORT: float = 1.665             # hauteur / largeur de la face : disque, puis queue de 0,665 D
## Profil de la queue : [hauteur depuis le haut du disque, largeur], fractions du diamètre ; le premier point est caché
## sous le disque.
const PROFIL_QUEUE: Array = [[0.875, 0.62], [1.0, 0.58], [1.05, 0.50], [1.10, 0.45], [1.17, 0.40], [1.665, 0.22]]
const _LISERE: float = 0.955             # rayon intérieur du liseré / rayon

var nom: String = ""
var couleur: Color = Color.BLACK
var station: String = "TIGNES"
var numero: String = ""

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
	var blanc: Color = Color(1, 1, 1)
	# queue, puis le disque par-dessus (le liseré passe sur la jonction, comme sur la photo)
	var contour_queue: PackedVector2Array = PackedVector2Array()
	for e in PROFIL_QUEUE:
		contour_queue.append(Vector2(c.x + float(e[1]) * t * 0.5, float(e[0]) * t))
	for k in range(PROFIL_QUEUE.size() - 1, -1, -1):
		contour_queue.append(Vector2(c.x - float(PROFIL_QUEUE[k][1]) * t * 0.5, float(PROFIL_QUEUE[k][0]) * t))
	draw_colored_polygon(contour_queue, couleur)
	var s: float = t * 0.113
	var yp: float = t * 1.17 - s * 0.5
	var p_info: Vector2 = Vector2(c.x - t * 0.087 - s * 0.5, yp)
	var p_croix: Vector2 = Vector2(c.x + t * 0.087 - s * 0.5, yp)
	draw_rect(Rect2(p_info, Vector2(s, s)), blanc)
	draw_rect(Rect2(p_info + Vector2(s, s) * 0.08, Vector2(s, s) * 0.84), Color(0.06, 0.20, 0.55))
	draw_rect(Rect2(p_info.x + s * 0.42, p_info.y + s * 0.40, s * 0.16, s * 0.44), blanc)
	draw_circle(Vector2(p_info.x + s * 0.5, p_info.y + s * 0.25), s * 0.09, blanc)
	draw_rect(Rect2(p_croix, Vector2(s, s)), blanc)
	draw_rect(Rect2(p_croix.x + s * 0.39, p_croix.y + s * 0.16, s * 0.22, s * 0.68), Color(0.85, 0.08, 0.08))
	draw_rect(Rect2(p_croix.x + s * 0.16, p_croix.y + s * 0.39, s * 0.68, s * 0.22), Color(0.85, 0.08, 0.08))
	draw_circle(c, r, Color(0.94, 0.94, 0.92))
	draw_circle(c, r * _LISERE, couleur)
	var contour: Color = couleur.darkened(0.55)      # (lisible de loin, retour d'utilisateur du 23/10/2026)
	# (fond clair — itinéraire jaune : texte noir à liseré clair, comme sur les panneaux d'itinéraire suisses)
	var encre: Color = blanc
	if couleur.get_luminance() > 0.6:
		encre = Color(0.06, 0.06, 0.07)
		contour = couleur.lightened(0.45)
	# (haute montagne : « NON SÉCURISÉ » en orange à la place du domaine)
	var bas: String = station
	var encre_bas: Color = encre
	if couleur.is_equal_approx(DomaineSkiable.COULEURS[PistesDonnees.HAUTE_MONTAGNE]):
		bas = "NON SÉCURISÉ"
		encre_bas = Color(1.0, 0.58, 0.12)
	if numero != "":
		var grasse: Font = police_arrondie(800)
		var fs: int = int(t * 0.53)
		# chiffres resserrés (0,84 en largeur) : ceux de la photo sont plus étroits que Nunito
		const SERRE: float = 0.84
		var l: float = grasse.get_string_size(numero, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x * SERRE
		if l > t * 0.80:
			fs = int(fs * t * 0.80 / l)
			l = grasse.get_string_size(numero, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x * SERRE
		# (milieu des chiffres : 0,10 r sous le centre ; hauteur des chiffres ≈ 0,72 de la taille)
		draw_set_transform(Vector2(c.x - l * 0.5, c.y + 0.10 * r + fs * 0.36), 0.0, Vector2(SERRE, 1.0))
		draw_string(grasse, Vector2.ZERO, numero, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, encre)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	# nom : ligne du haut à 0,74 r au-dessus du centre (0,50 r sans numéro), cintrée (rayon 1,25 r) ; son secteur
	# s'arrête où l'arc sort du cercle de 0,90 r
	var y_nom: float = -r * (0.74 if numero != "" else 0.50)
	var r_nom: float = r * 1.25
	var phi: float = _demi_ouverture(y_nom, r_nom, r * 0.90)
	_arc(police_arrondie(700), nom, Vector2(c.x, c.y + y_nom + r_nom), r_nom, true, encre, int(t * 0.15), 2.0 * phi,
			contour, 0.88, true)
	_arc(police_arrondie(700), bas, c, r * 0.84, false, encre_bas, int(t * 0.092), deg_to_rad(140.0), contour)


## Demi-angle d'un arc de rayon ra dont le sommet est à y_haut du centre du disque (centre de l'arc dessous), jusqu'où
## il reste dans le cercle de rayon r_max.
static func _demi_ouverture(y_haut: float, ra: float, r_max: float) -> float:
	var a: float = 0.0
	var b: float = PI * 0.5
	for _i in range(24):
		var m: float = (a + b) * 0.5
		var p: Vector2 = Vector2(ra * sin(m), y_haut + ra * (1.0 - cos(m)))
		if p.length() <= r_max:
			a = m
		else:
			b = m
	return a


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
				var fs2: int = mini(taille, mini(int(ouverture_max * rayon / (u_in + ouverture_max * interligne)),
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
