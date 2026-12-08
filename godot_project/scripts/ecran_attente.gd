extends Control
## Écran de chargement plein écran, dessiné en vectoriel (aucune image) : un soir d'hiver en montagne, le profil stylisé
## d'un téléphérique de glacier — gare du bas, pylône, gare du sommet — et une cabine qui monte le câble à mesure que la
## station se prépare ; elle entre en gare du haut quand tout est prêt. Sapins, chamois, guirlandes, flocons.
## Dessous : le titre, l'étape en cours, le pourcentage et une barre.
## Sans dépendance : `avancement` (0 à 1), `etape` (texte) et `titre` se règlent de l'extérieur.
## Une photo peut remplacer le paysage : `attente.jpg` (ou .png) à côté de l'exécutable.

const L: float = 1600.0                 # le dessin est fait pour 1600 × 900, puis mis à l'échelle (il couvre l'écran)
const H: float = 900.0
const GARE_BAS: Vector2 = Vector2(352.0, 632.0)      # points d'appui du câble
const PYLONE: Vector2 = Vector2(770.0, 392.0)
const GARE_HAUT: Vector2 = Vector2(1188.0, 258.0)
const PIED_PYLONE: Vector2 = Vector2(770.0, 590.0)
const AMPOULES: Array = [Color(1.0, 0.25, 0.22), Color(1.0, 0.80, 0.25), Color(0.30, 0.85, 0.40), Color(0.35, 0.65, 1.0)]

var avancement: float = 0.0            # visé ; l'affichage le rejoint sans jamais reculer
var etape: String = ""
var titre: String = "CIMES"
var _montre: float = 0.0
var _t: float = 0.0
var _photo: Texture2D = null


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	for chemin in [OS.get_executable_path().get_base_dir().path_join("attente.jpg"),
			OS.get_executable_path().get_base_dir().path_join("attente.png")]:
		if _photo != null:
			break
		if String(chemin).begins_with("res://"):
			if ResourceLoader.exists(chemin):
				_photo = load(chemin) as Texture2D
		elif not OS.has_feature("web") and FileAccess.file_exists(chemin):
			var img: Image = Image.load_from_file(chemin)
			if img != null and not img.is_empty() and img.get_width() <= 8192 and img.get_height() <= 8192:
				_photo = ImageTexture.create_from_image(img)


func _process(delta: float) -> void:
	# (sous un calque, pas d'ancrage : l'écran prend la taille de la vue et la suit)
	var vue: Vector2 = get_viewport().get_visible_rect().size
	if size != vue or position != Vector2.ZERO:
		position = Vector2.ZERO
		size = vue
	_t += minf(delta, 0.1)
	_montre = minf(maxf(_montre, lerpf(_montre, clampf(avancement, 0.0, 1.0), 1.0 - exp(-2.5 * delta))), 1.0)
	queue_redraw()


# --- outils ----------------------------------------------------------------------------------------------------------

## Nombre pseudo-aléatoire fixe entre 0 et 1 (le décor est le même à chaque image).
static func _alea(i: int, k: int) -> float:
	var v: float = sin(float(i) * 12.9898 + float(k) * 78.233) * 43758.5453
	return v - floor(v)


func _poly(points: Array, couleur: Color) -> void:
	var p: PackedVector2Array = PackedVector2Array()
	for q in points:
		p.append(q if q is Vector2 else Vector2(float(q[0]), float(q[1])))
	draw_colored_polygon(p, couleur)


## Rectangle en dégradé vertical lisse (couleur par sommet).
func _degrade(rect: Rect2, haut: Color, bas: Color) -> void:
	draw_polygon(PackedVector2Array([rect.position, rect.position + Vector2(rect.size.x, 0.0), rect.end, rect.position + Vector2(0.0, rect.size.y)]),
		PackedColorArray([haut, haut, bas, bas]))


func _halo(c: Vector2, r: float, couleur: Color, couches: int = 6) -> void:
	for k in range(couches):
		draw_circle(c, r * (1.0 - float(k) / couches), Color(couleur.r, couleur.g, couleur.b, couleur.a / couches))


## Point du câble porteur à la fraction t du trajet (0 gare du bas, 1 gare du haut), flèche comprise.
func _cable(t: float, fleche: float = 1.0) -> Vector2:
	var l1: float = GARE_BAS.distance_to(PYLONE)
	var l2: float = PYLONE.distance_to(GARE_HAUT)
	var d: float = clampf(t, 0.0, 1.0) * (l1 + l2)
	var a: Vector2 = GARE_BAS
	var b: Vector2 = PYLONE
	var u: float = d / l1
	var creux: float = 30.0
	if d > l1:
		a = PYLONE
		b = GARE_HAUT
		u = (d - l1) / l2
		creux = 24.0
	return a.lerp(b, u) + Vector2(0.0, 4.0 * u * (1.0 - u) * creux * fleche)


# --- dessin ----------------------------------------------------------------------------------------------------------

func _draw() -> void:
	if size.x < 10.0 or size.y < 10.0:
		return
	var k: float = maxf(size.x / L, size.y / H)
	draw_set_transform((size - Vector2(L, H) * k) * 0.5, 0.0, Vector2(k, k))
	if _photo != null:
		var e: float = maxf(L / _photo.get_width(), H / _photo.get_height())
		var tp: Vector2 = Vector2(_photo.get_width(), _photo.get_height()) * e
		draw_texture_rect(_photo, Rect2((Vector2(L, H) - tp) * 0.5, tp), false)
		draw_rect(Rect2(0, 0, L, H), Color(0.03, 0.05, 0.10, 0.30))
	else:
		_ciel()
		_chaines_lointaines()
		_massif()
	_ligne_et_gares()
	if _photo == null:
		_premier_plan()
	_flocons()
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	_bandeau()


func _ciel() -> void:
	# crépuscule d'hiver : bleu nuit, violet, puis une lueur pêche sur l'horizon
	var tons: Array = [[0.0, Color(0.03, 0.05, 0.15)], [0.30, Color(0.07, 0.11, 0.28)], [0.52, Color(0.20, 0.20, 0.42)],
		[0.66, Color(0.50, 0.34, 0.50)], [0.76, Color(0.93, 0.58, 0.46)], [1.0, Color(0.98, 0.78, 0.58)]]
	for j in range(tons.size() - 1):
		_degrade(Rect2(-20.0, 640.0 * float(tons[j][0]), L + 40.0, 640.0 * (float(tons[j + 1][0]) - float(tons[j][0])) + 0.5), tons[j][1], tons[j + 1][1])
	# étoiles qui scintillent, plus rares vers l'horizon
	for i in range(170):
		var y: float = _alea(i, 2) * _alea(i, 5) * 470.0
		var eclat: float = 0.35 + 0.65 * (0.5 + 0.5 * sin(_t * (0.6 + 1.8 * _alea(i, 3)) + _alea(i, 4) * TAU))
		draw_circle(Vector2(_alea(i, 1) * L, y), 0.7 + 1.3 * _alea(i, 6), Color(1.0, 0.97, 0.90, eclat * (1.0 - y / 560.0)))
	# quelques étoiles à branches
	for i in range(7):
		var c2: Vector2 = Vector2(80.0 + _alea(i, 11) * 1150.0, 40.0 + _alea(i, 12) * 260.0)
		var r: float = (5.0 + 5.0 * _alea(i, 13)) * (0.7 + 0.3 * sin(_t * 1.3 + i))
		draw_line(c2 - Vector2(r, 0), c2 + Vector2(r, 0), Color(1, 1, 0.95, 0.8), 1.0, true)
		draw_line(c2 - Vector2(0, r), c2 + Vector2(0, r), Color(1, 1, 0.95, 0.8), 1.0, true)
	# lune et son halo
	var lune: Vector2 = Vector2(985.0, 118.0)
	_halo(lune, 150.0, Color(0.85, 0.88, 1.0, 0.30), 10)
	draw_circle(lune, 44.0, Color(0.98, 0.97, 0.90))
	draw_circle(lune + Vector2(-13.0, -9.0), 8.0, Color(0.90, 0.89, 0.82))
	draw_circle(lune + Vector2(12.0, 11.0), 11.0, Color(0.91, 0.90, 0.83))
	draw_circle(lune + Vector2(15.0, -17.0), 5.0, Color(0.90, 0.89, 0.82))


## Une chaîne : crêtes [x, y] alternant sommets et cols ; versant à l'ombre, versant éclairé par la lune (à droite),
## calotte de neige sur chaque sommet.
func _chaine(crete: Array, bas: float, ombre: Color, clair: Color, neige: Color) -> void:
	var p: Array = [[float(crete[0][0]), bas]]
	p.append_array(crete)
	p.append([float(crete[crete.size() - 1][0]), bas])
	_poly(p, ombre)
	for i in range(1, crete.size() - 1):
		var s: Vector2 = Vector2(float(crete[i][0]), float(crete[i][1]))
		var g: Vector2 = Vector2(float(crete[i - 1][0]), float(crete[i - 1][1]))
		var d: Vector2 = Vector2(float(crete[i + 1][0]), float(crete[i + 1][1]))
		if s.y > g.y or s.y > d.y:
			continue
		# versant droit éclairé : du sommet au col, avec une arête qui descend en zigzag
		var arete: Vector2 = Vector2(s.x + (d.x - s.x) * 0.18, d.y + (bas - d.y) * 0.5)
		_poly([s, d, Vector2(d.x, d.y + (bas - d.y) * 0.5), arete, Vector2(s.x + (d.x - s.x) * 0.10, s.y + (d.y - s.y) * 0.55)], clair)
		# neige : la pointe, dentelée vers le bas
		var hn: float = minf(d.y - s.y, g.y - s.y) * 0.55
		_poly([s, s.lerp(d, 0.55 * hn / maxf(d.y - s.y, 1.0)) + Vector2(0, 0), Vector2(s.x + 14.0, s.y + hn * 0.62), Vector2(s.x + 4.0, s.y + hn * 0.92),
			Vector2(s.x - 8.0, s.y + hn * 0.60), s.lerp(g, 0.55 * hn / maxf(g.y - s.y, 1.0))], neige)


func _chaines_lointaines() -> void:
	_chaine([[-40, 560], [70, 470], [170, 530], [300, 420], [410, 505], [520, 450], [640, 520], [760, 440], [880, 520], [1010, 465],
		[1130, 530], [1260, 455], [1400, 525], [1530, 470], [1650, 540]], 700.0,
		Color(0.36, 0.33, 0.56), Color(0.56, 0.46, 0.64), Color(0.92, 0.84, 0.90))
	# brume entre les deux chaînes
	_degrade(Rect2(-20.0, 500.0, L + 40.0, 130.0), Color(0.85, 0.70, 0.78, 0.0), Color(0.85, 0.70, 0.78, 0.30))
	_chaine([[-40, 640], [90, 520], [200, 600], [330, 470], [470, 590], [600, 540], [700, 610]], 760.0,
		Color(0.20, 0.24, 0.45), Color(0.34, 0.36, 0.60), Color(0.86, 0.88, 0.98))


## Le massif du glacier : épaule de la gare du bas, arête du pylône, replat de la gare du haut, dôme du sommet.
func _massif() -> void:
	var crete: Array = [[120, 900], [200, 730], [262, 672], [300, 662], [420, 662], [470, 690], [560, 668], [650, 628], [735, 592],
		[805, 588], [880, 540], [960, 468], [1040, 392], [1110, 318], [1150, 290], [1250, 288], [1285, 240], [1330, 180],
		[1385, 128], [1440, 112], [1500, 140], [1560, 205], [1640, 300], [1640, 900]]
	_poly(crete, Color(0.16, 0.19, 0.36))
	# glacier : la neige du haut, lisière dentelée
	_poly([[1040, 392], [1110, 318], [1150, 290], [1250, 288], [1285, 240], [1330, 180], [1385, 128], [1440, 112], [1500, 140], [1560, 205],
		[1640, 300], [1640, 520], [1560, 470], [1500, 520], [1430, 450], [1370, 505], [1300, 430], [1230, 470], [1170, 400], [1100, 440]],
		Color(0.80, 0.85, 0.97))
	# versant éclairé par la lune (droite du dôme) et reflets
	_poly([[1440, 112], [1500, 140], [1560, 205], [1640, 300], [1640, 460], [1575, 400], [1525, 300], [1470, 200]], Color(0.95, 0.96, 1.0))
	_poly([[1330, 180], [1385, 128], [1440, 112], [1425, 170], [1380, 215], [1345, 260]], Color(0.90, 0.93, 1.0))
	# séracs et crevasses : quelques traits bleutés
	for q in [[1300, 330, 1370, 350], [1320, 372, 1400, 388], [1210, 345, 1265, 362], [1450, 300, 1510, 330], [1420, 350, 1480, 372]]:
		draw_line(Vector2(q[0], q[1]), Vector2(q[2], q[3]), Color(0.55, 0.66, 0.90, 0.8), 2.0, true)
	# barres rocheuses
	_poly([[960, 468], [1040, 392], [1100, 440], [1070, 500], [1000, 540], [940, 520]], Color(0.11, 0.13, 0.26))
	_poly([[1150, 290], [1250, 288], [1262, 318], [1215, 340], [1160, 330]], Color(0.12, 0.14, 0.27))
	_poly([[650, 628], [735, 592], [805, 588], [790, 640], [720, 668], [660, 660]], Color(0.11, 0.13, 0.26))
	# neige posée sur l'épaule du bas et les vires
	_poly([[262, 672], [300, 662], [420, 662], [470, 690], [430, 684], [380, 676], [320, 678], [280, 690]], Color(0.84, 0.88, 0.98))
	_poly([[560, 668], [650, 628], [735, 592], [700, 618], [640, 650], [600, 672]], Color(0.78, 0.83, 0.96))
	_poly([[805, 588], [880, 540], [960, 468], [935, 520], [880, 572], [830, 600]], Color(0.74, 0.80, 0.95))
	# petits sapins sombres au pied du massif
	for i in range(26):
		var x: float = 150.0 + _alea(i, 21) * 560.0
		var y: float = 742.0 + _alea(i, 22) * 40.0 - (x - 150.0) * 0.06
		_sapin(Vector2(x, y), 26.0 + 22.0 * _alea(i, 23), Color(0.07, 0.13, 0.20), false, false)


func _ligne_et_gares() -> void:
	var acier: Color = Color(0.09, 0.11, 0.18)
	# pylône en treillis : deux membrures qui se rejoignent, croisillons, tête et sabots
	var tete: Vector2 = PYLONE + Vector2(0.0, 8.0)
	var g: Vector2 = PIED_PYLONE + Vector2(-30.0, 4.0)
	var d: Vector2 = PIED_PYLONE + Vector2(30.0, 4.0)
	draw_line(g, tete + Vector2(-7.0, 0.0), acier, 4.0, true)
	draw_line(d, tete + Vector2(7.0, 0.0), acier, 4.0, true)
	var n: int = 7
	for i in range(n):
		var f0: float = float(i) / n
		var f1: float = float(i + 1) / n
		var g0: Vector2 = g.lerp(tete + Vector2(-7.0, 0.0), f0)
		var d0: Vector2 = d.lerp(tete + Vector2(7.0, 0.0), f0)
		var g1: Vector2 = g.lerp(tete + Vector2(-7.0, 0.0), f1)
		var d1: Vector2 = d.lerp(tete + Vector2(7.0, 0.0), f1)
		draw_line(g0, d1, acier, 1.6, true)
		draw_line(d0, g1, acier, 1.6, true)
		draw_line(g1, d1, acier, 1.6, true)
	_poly([PYLONE + Vector2(-46.0, -4.0), PYLONE + Vector2(46.0, -4.0), PYLONE + Vector2(38.0, 8.0), PYLONE + Vector2(-38.0, 8.0)], acier)
	_poly([PYLONE + Vector2(-48.0, -9.0), PYLONE + Vector2(48.0, -9.0), PYLONE + Vector2(46.0, -4.0), PYLONE + Vector2(-46.0, -4.0)], Color(0.92, 0.95, 1.0))
	draw_rect(Rect2(PIED_PYLONE + Vector2(-40.0, 0.0), Vector2(80.0, 10.0)), Color(0.30, 0.31, 0.40))
	# câbles : tracteur (fin, plus creux) et porteur
	var porteur: PackedVector2Array = PackedVector2Array()
	var tracteur: PackedVector2Array = PackedVector2Array()
	for i in range(121):
		porteur.append(_cable(i / 120.0))
		tracteur.append(_cable(i / 120.0, 1.5) + Vector2(0.0, 5.0))
	draw_polyline(tracteur, Color(0.09, 0.11, 0.18, 0.75), 1.2, true)
	draw_polyline(porteur, acier, 2.6, true)
	# cabine descendante, derrière (va-et-vient : elle croise l'autre à mi-course)
	_cabine(_cable(1.0 - _montre) + Vector2(0.0, 5.0), 0.72, Color(0.42, 0.10, 0.14), true)
	_gare(GARE_BAS, false)
	_gare(GARE_HAUT, true)
	_cabine(_cable(_montre), 1.0, Color(0.82, 0.12, 0.13), false)


## Gare : volume de béton et bardage, grande baie d'où sort le câble, fenêtres éclairées, neige sur le toit, guirlande.
func _gare(appui: Vector2, haute: bool) -> void:
	var sens: float = -1.0 if haute else 1.0           # la baie regarde la ligne
	var o: Vector2 = appui + Vector2(-sens * 62.0, 30.0)   # milieu du pied
	var mur: Color = Color(0.20, 0.17, 0.20)
	var bois: Color = Color(0.36, 0.22, 0.16)
	if haute:
		# pilotis sur le rocher
		for x in [-58.0, -20.0, 20.0, 58.0]:
			draw_line(o + Vector2(x, 0.0), o + Vector2(x * 0.85, 34.0), Color(0.10, 0.11, 0.18), 5.0, true)
	_poly([o + Vector2(-78, 0), o + Vector2(78, 0), o + Vector2(78, -62), o + Vector2(-78, -62)], mur)
	_poly([o + Vector2(-78, -62), o + Vector2(78, -62), o + Vector2(78, -30), o + Vector2(-78, -30)], bois)
	for i in range(13):
		draw_line(o + Vector2(-78.0 + i * 13.0, -62.0), o + Vector2(-78.0 + i * 13.0, -30.0), Color(0.27, 0.16, 0.12), 1.0)
	# toit à un pan, débord, neige épaisse et glaçons
	var t0: Vector2 = o + Vector2(-92.0, -62.0 - (16.0 if sens > 0.0 else 34.0))
	var t1: Vector2 = o + Vector2(92.0, -62.0 - (34.0 if sens > 0.0 else 16.0))
	_poly([t0, t1, t1 + Vector2(0, 9), o + Vector2(78, -62), o + Vector2(-78, -62), t0 + Vector2(0, 9)], Color(0.13, 0.12, 0.16))
	_poly([t0 + Vector2(-4, -2), t0.lerp(t1, 0.25) + Vector2(0, -15), t0.lerp(t1, 0.5) + Vector2(0, -13), t0.lerp(t1, 0.78) + Vector2(0, -16),
		t1 + Vector2(4, -3), t1 + Vector2(4, 5), t0 + Vector2(-4, 6)], Color(0.95, 0.97, 1.0))
	for i in range(9):
		var pg: Vector2 = t0.lerp(t1, 0.06 + i * 0.11) + Vector2(0.0, 5.0)
		_poly([pg + Vector2(-2.5, 0), pg + Vector2(2.5, 0), pg + Vector2(0, 8.0 + 9.0 * _alea(i, 31 + int(haute)))], Color(0.85, 0.92, 1.0, 0.9))
	# baie de la ligne : sombre, avec la lueur du quai
	var baie: Vector2 = o + Vector2(sens * 44.0, -30.0)
	_poly([baie + Vector2(-26, 0), baie + Vector2(26, 0), baie + Vector2(26, 30), baie + Vector2(-26, 30)], Color(0.05, 0.05, 0.09))
	_halo(baie + Vector2(0, 16), 30.0, Color(1.0, 0.80, 0.45, 0.35))
	# fenêtres éclairées
	for i in range(3):
		var f: Vector2 = o + Vector2(-sens * (8.0 + i * 24.0) - 9.0, -22.0)
		draw_rect(Rect2(f, Vector2(17, 15)), Color(1.0, 0.84, 0.48))
		draw_line(f + Vector2(8.5, 0), f + Vector2(8.5, 15), mur, 1.5)
		_halo(f + Vector2(8.5, 7.5), 20.0, Color(1.0, 0.80, 0.40, 0.18), 4)
	# guirlande d'ampoules sous le débord du toit
	_guirlande(t0 + Vector2(4.0, 11.0), t1 + Vector2(-4.0, 11.0), 15, 7.0, 3 if haute else 0)
	# congère au pied
	if not haute:
		_poly([o + Vector2(-110, 4), o + Vector2(-70, -8), o + Vector2(-20, -3), o + Vector2(40, -9), o + Vector2(105, 4)], Color(0.90, 0.93, 1.0))


func _guirlande(a: Vector2, b: Vector2, n: int, creux: float, decalage: int) -> void:
	var fil: PackedVector2Array = PackedVector2Array()
	for i in range(n * 2 + 1):
		var u: float = float(i) / (n * 2)
		var feston: float = absf(sin(u * PI * 3.0))
		fil.append(a.lerp(b, u) + Vector2(0.0, creux * feston))
	draw_polyline(fil, Color(0.05, 0.08, 0.06), 1.0, true)
	for i in range(n):
		var u2: float = (i + 0.5) / n
		var p: Vector2 = a.lerp(b, u2) + Vector2(0.0, creux * absf(sin(u2 * PI * 3.0)) + 2.5)
		var c: Color = AMPOULES[(i + decalage) % AMPOULES.size()]
		var vif: float = 0.55 + 0.45 * sin(_t * 2.2 + (i + decalage) * 1.7)
		_halo(p, 9.0, Color(c.r, c.g, c.b, 0.45 * vif), 4)
		draw_circle(p, 2.6, c.lerp(Color.WHITE, 0.35 * vif))


## Cabine : chariot à galets sur le porteur, suspente, caisse à pans coupés, baies éclairées, toit enneigé.
func _cabine(appui: Vector2, e: float, rouge: Color, derriere: bool) -> void:
	var balance: float = sin(_t * 1.1 + (2.0 if derriere else 0.0)) * 0.035
	var acier: Color = Color(0.09, 0.11, 0.18)
	# chariot : aligné sur le câble
	var pente: Vector2 = (GARE_HAUT - GARE_BAS).normalized()
	_poly([appui - pente * 20.0 * e + Vector2(0, -3.0 * e), appui + pente * 20.0 * e + Vector2(0, -3.0 * e),
		appui + pente * 20.0 * e + Vector2(0, 4.0 * e), appui - pente * 20.0 * e + Vector2(0, 4.0 * e)], acier)
	for i in range(4):
		draw_circle(appui + pente * (-15.0 + i * 10.0) * e + Vector2(0, -1.0 * e), 3.2 * e, Color(0.30, 0.32, 0.40))
	# suspente et caisse, qui pendent à la verticale et balancent un peu
	var bas: Vector2 = appui + Vector2(sin(balance), cos(balance)) * 34.0 * e
	draw_line(appui, bas, acier, 3.4 * e, true)
	var x: Vector2 = Vector2(cos(balance), -sin(balance)) * e
	var y: Vector2 = Vector2(sin(balance), cos(balance)) * e
	var c: Vector2 = bas
	var f: Callable = func(px: float, py: float) -> Vector2: return c + x * px + y * py
	_poly([f.call(-34, 0), f.call(34, 0), f.call(40, 10), f.call(40, 50), f.call(32, 60), f.call(-32, 60), f.call(-40, 50), f.call(-40, 10)], rouge)
	_poly([f.call(-36, -4), f.call(36, -4), f.call(38, 2), f.call(-38, 2)], Color(0.95, 0.97, 1.0))      # neige sur le toit
	var vitre: Color = Color(1.0, 0.88, 0.58) if not derriere else Color(0.80, 0.70, 0.50)
	_poly([f.call(-35, 12), f.call(35, 12), f.call(35, 34), f.call(-35, 34)], vitre)
	for px in [-12.0, 12.0]:
		_poly([f.call(px - 1.6, 12), f.call(px + 1.6, 12), f.call(px + 1.6, 34), f.call(px - 1.6, 34)], rouge)
	_poly([f.call(-40, 38), f.call(40, 38), f.call(40, 43), f.call(-40, 43)], Color(0.96, 0.96, 0.96))    # filet blanc
	if not derriere:
		# silhouettes de skieurs derrière les baies, et la lueur de la cabine
		for px in [-24.0, -3.0, 22.0]:
			draw_circle(f.call(px, 20), 4.0 * e, Color(0.25, 0.16, 0.14))
			_poly([f.call(px - 5, 34), f.call(px + 5, 34), f.call(px + 4, 25), f.call(px - 4, 25)], Color(0.25, 0.16, 0.14))
		_halo(f.call(0, 24), 70.0 * e, Color(1.0, 0.82, 0.45, 0.22), 6)


## Sapin : tronc, cinq étages de branches, neige sur chaque étage ; décoré : ampoules et étoile.
func _sapin(pied: Vector2, h: float, vert: Color, neige: bool, decore: bool) -> void:
	draw_rect(Rect2(pied + Vector2(-h * 0.025, -h * 0.12), Vector2(h * 0.05, h * 0.12)), Color(0.20, 0.13, 0.10))
	var etages: int = 5
	for i in range(etages - 1, -1, -1):
		var haut: float = pied.y - h + i * h * 0.165
		var demi: float = h * (0.085 + i * 0.058)
		var he: float = h * 0.30
		var c: Color = vert.lightened(0.05 * (etages - 1 - i))
		_poly([[pied.x, haut], [pied.x + demi, haut + he], [pied.x + demi * 0.52, haut + he * 0.87], [pied.x + demi * 0.18, haut + he * 0.98],
			[pied.x - demi * 0.20, haut + he * 0.88], [pied.x - demi * 0.55, haut + he * 0.97], [pied.x - demi, haut + he]], c)
		# moitié droite un peu plus claire (lune)
		_poly([[pied.x, haut], [pied.x + demi, haut + he], [pied.x + demi * 0.52, haut + he * 0.87], [pied.x + demi * 0.18, haut + he * 0.98]], c.lightened(0.10))
		if neige:
			_poly([[pied.x, haut - 1.0], [pied.x + demi * 0.62, haut + he * 0.60], [pied.x + demi * 0.30, haut + he * 0.50], [pied.x + demi * 0.08, haut + he * 0.66],
				[pied.x - demi * 0.22, haut + he * 0.46], [pied.x - demi * 0.58, haut + he * 0.58]], Color(0.94, 0.96, 1.0, 0.96))
	if decore:
		for i in range(16):
			var v: float = 0.14 + 0.80 * _alea(i, 41)
			var p: Vector2 = pied + Vector2((_alea(i, 42) - 0.5) * h * 0.52 * v, -h * (1.0 - v) - h * 0.04)
			var col: Color = AMPOULES[i % AMPOULES.size()]
			var vif: float = 0.5 + 0.5 * sin(_t * 2.6 + i * 2.1)
			_halo(p, h * 0.045, Color(col.r, col.g, col.b, 0.5 * vif), 4)
			draw_circle(p, h * 0.012, col.lerp(Color.WHITE, 0.4 * vif))
		# étoile au sommet
		var s: Vector2 = pied + Vector2(0.0, -h - h * 0.02)
		_halo(s, h * 0.10, Color(1.0, 0.90, 0.45, 0.5 + 0.2 * sin(_t * 1.7)), 6)
		var branche: PackedVector2Array = PackedVector2Array()
		for i in range(10):
			var r: float = h * (0.050 if i % 2 == 0 else 0.021)
			branche.append(s + Vector2(sin(i * TAU / 10.0), -cos(i * TAU / 10.0)) * r)
		draw_colored_polygon(branche, Color(1.0, 0.86, 0.35))


## Chamois en robe d'hiver, de profil, tête levée vers la cabine. `o` : entre les sabots ; e : échelle ; regarde à gauche.
func _chamois(o: Vector2, e: float) -> void:
	var brun: Color = Color(0.17, 0.12, 0.10)
	var sombre: Color = Color(0.10, 0.07, 0.06)
	var clair: Color = Color(0.86, 0.80, 0.70)
	var f: Callable = func(px: float, py: float) -> Vector2: return o + Vector2(px - 125.0, py - 162.0) * e
	# pattes du côté caché, plus sombres
	_poly([f.call(104, 100), f.call(114, 100), f.call(110, 124), f.call(108, 146), f.call(109, 162), f.call(101, 162), f.call(101, 144), f.call(100, 122)], sombre)
	_poly([f.call(152, 104), f.call(166, 100), f.call(178, 122), f.call(182, 140), f.call(182, 162), f.call(174, 162), f.call(173, 142), f.call(162, 124)], sombre)
	# corps, encolure et tête d'un seul trait
	_poly([f.call(17, 55), f.call(24, 46), f.call(34, 38), f.call(44, 34), f.call(54, 36), f.call(62, 46), f.call(70, 60), f.call(84, 70),
		f.call(104, 72), f.call(128, 73), f.call(150, 71), f.call(166, 75), f.call(175, 84), f.call(176, 98), f.call(170, 110), f.call(166, 124),
		f.call(171, 142), f.call(168, 162), f.call(160, 162), f.call(160, 143), f.call(152, 126), f.call(148, 114), f.call(136, 112),
		f.call(112, 113), f.call(98, 108), f.call(95, 122), f.call(93, 142), f.call(93, 162), f.call(85, 162), f.call(84, 142), f.call(82, 120),
		f.call(79, 102), f.call(70, 92), f.call(58, 78), f.call(46, 68), f.call(34, 66), f.call(22, 62)], brun)
	# raie sombre du dos et poitrail
	_poly([f.call(84, 70), f.call(104, 72), f.call(128, 73), f.call(150, 71), f.call(166, 75), f.call(150, 78), f.call(120, 80), f.call(96, 78)], sombre)
	# ventre et miroir de la croupe, clairs
	_poly([f.call(100, 104), f.call(112, 113), f.call(136, 112), f.call(148, 108), f.call(132, 104), f.call(114, 103)], clair.darkened(0.25))
	_poly([f.call(170, 84), f.call(176, 90), f.call(175, 100), f.call(169, 104), f.call(167, 94)], clair)
	# masque : joue et gorge claires, bande sombre du museau à l'œil
	_poly([f.call(22, 60), f.call(30, 50), f.call(42, 46), f.call(52, 52), f.call(54, 64), f.call(46, 68), f.call(34, 66)], clair)
	_poly([f.call(17, 55), f.call(24, 50), f.call(36, 44), f.call(46, 43), f.call(44, 48), f.call(32, 51), f.call(22, 58)], sombre)
	_poly([f.call(40, 34), f.call(50, 35), f.call(48, 41), f.call(38, 40)], clair.darkened(0.1))                    # front
	draw_circle(f.call(42, 45), 2.0 * e, Color(0.02, 0.02, 0.02))
	draw_circle(f.call(41.4, 44.4), 0.6 * e, Color(1, 1, 1, 0.9))
	draw_circle(f.call(18, 55), 1.7 * e, Color(0.03, 0.03, 0.03))                                                 # mufle
	# oreille
	_poly([f.call(54, 37), f.call(66, 26), f.call(63, 41)], brun)
	_poly([f.call(57, 36), f.call(64, 29), f.call(62, 38)], clair.darkened(0.3))
	# cornes : montent droit, puis se recourbent en crochet vers l'arrière
	for dx in [0.0, 5.5]:
		var corne: PackedVector2Array = PackedVector2Array()
		for q in [[45, 35], [43, 24], [42, 14], [43, 6], [47, 1], [52, 1], [55, 5], [55, 10]]:
			corne.append(f.call(float(q[0]) + dx, float(q[1]) + dx * 0.25))
		draw_polyline(corne, sombre if dx == 0.0 else Color(0.05, 0.04, 0.04), 2.6 * e, true)
	# sabots
	for px in [85.0, 101.0, 160.0, 174.0]:
		_poly([f.call(px, 156), f.call(px + 8, 156), f.call(px + 9, 162), f.call(px - 1, 162)], Color(0.03, 0.03, 0.03))


## Bonhomme de neige : trois boules, carotte, chapeau, écharpe rouge, bras de bois.
func _bonhomme(pied: Vector2, e: float) -> void:
	var blanc: Color = Color(0.96, 0.97, 1.0)
	var ombre: Color = Color(0.74, 0.80, 0.94)
	for q in [[0.0, -20.0, 22.0], [0.0, -52.0, 16.0], [0.0, -77.0, 11.0]]:
		var c: Vector2 = pied + Vector2(float(q[0]), float(q[1])) * e
		draw_circle(c, float(q[2]) * e, ombre)
		draw_circle(c + Vector2(2.0, -1.5) * e, float(q[2]) * e * 0.90, blanc)
	draw_line(pied + Vector2(-14, -56) * e, pied + Vector2(-34, -70) * e, Color(0.25, 0.16, 0.10), 2.0 * e, true)
	draw_line(pied + Vector2(14, -56) * e, pied + Vector2(36, -66) * e, Color(0.25, 0.16, 0.10), 2.0 * e, true)
	_poly([pied + Vector2(-12, -67) * e, pied + Vector2(12, -67) * e, pied + Vector2(13, -62) * e, pied + Vector2(-9, -61) * e], Color(0.82, 0.12, 0.13))
	_poly([pied + Vector2(6, -63) * e, pied + Vector2(12, -63) * e, pied + Vector2(13, -46) * e, pied + Vector2(7, -47) * e], Color(0.82, 0.12, 0.13))
	_poly([pied + Vector2(-13, -86) * e, pied + Vector2(13, -86) * e, pied + Vector2(13, -84) * e, pied + Vector2(-13, -84) * e], Color(0.06, 0.06, 0.08))
	_poly([pied + Vector2(-8, -102) * e, pied + Vector2(8, -102) * e, pied + Vector2(8, -86) * e, pied + Vector2(-8, -86) * e], Color(0.06, 0.06, 0.08))
	_poly([pied + Vector2(0, -78) * e, pied + Vector2(0, -74) * e, pied + Vector2(-14, -75) * e], Color(0.95, 0.50, 0.12))
	for q in [[-4.0, -80.0], [4.0, -80.0], [0.0, -56.0], [0.0, -48.0], [0.0, -30.0]]:
		draw_circle(pied + Vector2(float(q[0]), float(q[1])) * e, 1.5 * e, Color(0.05, 0.05, 0.07))


func _premier_plan() -> void:
	# pente de neige du fond du premier plan, ombres bleues
	_poly([[-20, 900], [-20, 790], [120, 770], [300, 786], [480, 760], [680, 790], [900, 770], [1100, 800], [1300, 770], [1620, 810], [1620, 900]],
		Color(0.78, 0.83, 0.96))
	# sapin de Noël près de la gare du bas
	_sapin(Vector2(520.0, 806.0), 210.0, Color(0.06, 0.20, 0.16), true, true)
	# bosquet de gauche
	_sapin(Vector2(96.0, 856.0), 250.0, Color(0.05, 0.16, 0.15), true, false)
	_sapin(Vector2(-6.0, 900.0), 400.0, Color(0.04, 0.13, 0.13), true, false)
	_sapin(Vector2(180.0, 880.0), 150.0, Color(0.06, 0.19, 0.17), true, false)
	_sapin(Vector2(690.0, 850.0), 120.0, Color(0.06, 0.19, 0.17), true, false)
	_bonhomme(Vector2(612.0, 836.0), 1.0)
	# éperon rocheux du chamois, coiffé de neige
	_poly([[1130, 900], [1160, 800], [1215, 752], [1290, 738], [1400, 742], [1470, 770], [1530, 830], [1560, 900]], Color(0.12, 0.13, 0.22))
	_poly([[1215, 752], [1290, 738], [1400, 742], [1470, 770], [1440, 768], [1390, 756], [1330, 760], [1280, 752], [1235, 764]], Color(0.95, 0.97, 1.0))
	_poly([[1160, 800], [1215, 752], [1235, 764], [1200, 800], [1185, 850]], Color(0.20, 0.22, 0.34))
	_chamois(Vector2(1338.0, 748.0), 1.28)
	# sapins de droite
	_sapin(Vector2(1545.0, 880.0), 300.0, Color(0.05, 0.16, 0.15), true, false)
	_sapin(Vector2(1640.0, 900.0), 380.0, Color(0.04, 0.13, 0.13), true, false)
	_sapin(Vector2(1090.0, 866.0), 130.0, Color(0.06, 0.19, 0.17), true, false)
	# neige du tout premier plan
	_poly([[-20, 900], [-20, 850], [160, 836], [380, 858], [620, 838], [860, 862], [1080, 846], [1250, 868], [1620, 850], [1620, 900]],
		Color(0.93, 0.95, 1.0))


func _flocons() -> void:
	# trois profondeurs : poussière lointaine, flocons moyens, grands cristaux à six branches devant
	for i in range(150):
		var v: float = 26.0 + 22.0 * _alea(i, 51)
		var p: Vector2 = Vector2(fposmod(_alea(i, 52) * L + sin(_t * 0.5 + i) * 14.0 - _t * 9.0, L),
			fposmod(_alea(i, 53) * H + _t * v, H))
		draw_circle(p, 1.1 + 0.7 * _alea(i, 54), Color(1, 1, 1, 0.55))
	for i in range(80):
		var v2: float = 55.0 + 40.0 * _alea(i, 61)
		var p2: Vector2 = Vector2(fposmod(_alea(i, 62) * L + sin(_t * 0.8 + i * 1.3) * 26.0 - _t * 18.0, L),
			fposmod(_alea(i, 63) * H + _t * v2, H))
		draw_circle(p2, 2.0 + 1.3 * _alea(i, 64), Color(1, 1, 1, 0.8))
	for i in range(22):
		var v3: float = 95.0 + 60.0 * _alea(i, 71)
		var p3: Vector2 = Vector2(fposmod(_alea(i, 72) * (L + 80.0) + sin(_t * 0.9 + i * 2.1) * 40.0 - _t * 30.0, L + 80.0) - 40.0,
			fposmod(_alea(i, 73) * (H + 80.0) + _t * v3, H + 80.0) - 40.0)
		var r: float = 7.0 + 8.0 * _alea(i, 74)
		var a0: float = _t * (0.4 + _alea(i, 75)) * (1.0 if i % 2 == 0 else -1.0)
		var blanc: Color = Color(1, 1, 1, 0.85)
		for b in range(6):
			var dir: Vector2 = Vector2(cos(a0 + b * PI / 3.0), sin(a0 + b * PI / 3.0))
			var lat: Vector2 = Vector2(-dir.y, dir.x)
			draw_line(p3, p3 + dir * r, blanc, 1.5, true)
			draw_line(p3 + dir * r * 0.55, p3 + dir * r * 0.82 + lat * r * 0.24, blanc, 1.2, true)
			draw_line(p3 + dir * r * 0.55, p3 + dir * r * 0.82 - lat * r * 0.24, blanc, 1.2, true)


func _bandeau() -> void:
	var w: float = size.x
	var h: float = size.y
	var u: float = minf(w, h) / 100.0
	# fondu sombre vers le bas, sans cadre
	_degrade(Rect2(0.0, h * 0.66, w, h * 0.16), Color(0.02, 0.03, 0.08, 0.0), Color(0.02, 0.03, 0.08, 0.55))
	_degrade(Rect2(0.0, h * 0.82, w, h * 0.18 + 1.0), Color(0.02, 0.03, 0.08, 0.55), Color(0.02, 0.03, 0.08, 0.88))
	var police: Font = get_theme_default_font()
	var marge: float = w * 0.06
	var y: float = h - 15.5 * u
	draw_string(police, Vector2(marge + 0.25 * u, y + 0.25 * u), titre, HORIZONTAL_ALIGNMENT_LEFT, -1, int(6.4 * u), Color(0, 0, 0, 0.5))
	draw_string(police, Vector2(marge, y), titre, HORIZONTAL_ALIGNMENT_LEFT, -1, int(6.4 * u), Color(0.98, 0.98, 1.0))
	draw_string(police, Vector2(marge, y + 5.2 * u), etape, HORIZONTAL_ALIGNMENT_LEFT, w * 0.66, int(2.9 * u), Color(0.86, 0.90, 0.98))
	draw_string(police, Vector2(w - marge - w * 0.25, y + 5.2 * u), "%d %%" % int(round(_montre * 100.0)), HORIZONTAL_ALIGNMENT_RIGHT, w * 0.25, int(3.4 * u),
		Color(1.0, 0.86, 0.50))
	# barre : fond, remplissage en dégradé chaud, petite lueur au bout
	var barre: Rect2 = Rect2(marge, y + 7.6 * u, w - 2.0 * marge, maxf(0.8 * u, 4.0))
	draw_rect(barre, Color(1, 1, 1, 0.18))
	var plein: float = barre.size.x * _montre
	if plein > 0.5:
		var c0: Color = Color(0.80, 0.14, 0.14)
		var c1: Color = c0.lerp(Color(1.0, 0.78, 0.35), _montre)
		draw_polygon(PackedVector2Array([barre.position, barre.position + Vector2(plein, 0.0), barre.position + Vector2(plein, barre.size.y),
			barre.position + Vector2(0.0, barre.size.y)]), PackedColorArray([c0, c1, c1, c0]))
	if _montre > 0.005:
		_halo(Vector2(barre.position.x + plein, barre.position.y + barre.size.y * 0.5), 2.2 * u, Color(1.0, 0.85, 0.5, 0.7), 5)
