extends RefCounted
## Gare motrice de type « alpha » d'un télésiège à pinces fixes : poulie, réducteur et moteur dans une capsule vitrée,
## le tout sur UN chariot que des vérins hydrauliques tirent le long de deux longerons — motrice et tension dans la même
## gare ; l'autre bout de la ligne n'a qu'une poulie de renvoi fixe.
##
## Module réutilisable : réglage « gare_alpha » (« aval » ou « amont ») de la ligne, posé par les données de la station
## seulement où une fiche ou une photo la confirme. Dessin d'après des photos de gares de ce type (deux télésièges fixes,
## vues de face, de côté et de dessous) ; toutes les cotes sont ESTIMÉES sur ces photos, aucun plan.
##
## Course du chariot : la ligne chargée pend davantage entre ses pylônes, elle prend donc un peu de câble, que le chariot
## rend en avançant vers la ligne, de la moitié (deux brins). Sur-longueur d'une portée l sous une charge répartie w, à
## tension H tenue par les vérins : w²·l³ / 24H². La position de référence est celle de la mise en place.

const X_LONGERON: float = 4.40               # axe ; hors du passage des sièges (demi-voie 3 m + demi-siège 0,85 m)
const R_LONGERON: float = 0.36
const DY_LONGERON: float = 0.62              # axe au-dessus du câble
const AVANT: float = 4.0                     # longeron devant l'axe de la poulie (vers la ligne), derrière
const ARRIERE: float = 4.4
const L_CAPSULE: float = 6.2                 # en travers de la ligne
const VITRES: int = 6
const COURSE_MAX: float = 0.60               # m, de part et d'autre — ESTIMÉ
const TAU_VERIN: float = 4.0                 # s, réponse de la centrale hydraulique — ESTIMÉ
## Coupe de la capsule (vers l'arrière de la gare, au-dessus du plancher) : verrière bombée derrière, tôle côté ligne.
const VERRIERE: Array = [[1.75, 0.0], [1.98, 0.55], [1.92, 1.15], [1.55, 1.75], [0.92, 2.25], [0.10, 2.55]]
const TOLE: Array = [[0.10, 2.55], [-0.75, 2.10], [-1.35, 1.30], [-1.55, 0.55], [-1.50, 0.0]]

var lg: LigneRemontee = null
var aval: bool = true
var chariot: Node3D = null
var roue: Node3D = null
var course: float = 0.0                      # m, > 0 : vers l'arrière de la gare
var _zc: float = 0.0
var _sg: float = 1.0
var _surlongueur0: float = -1.0
var _cible: float = 0.0
var _t: float = 0.0


func _init(ligne: LigneRemontee, cote_aval: bool) -> void:
	lg = ligne
	aval = cote_aval


static func cote(l: LigneRemontee) -> String:
	return String(l.reglage("gare_alpha", "")) if l.famille.begins_with("siege_fixe") else ""


static func ici(l: LigneRemontee, cote_aval: bool) -> bool:
	return cote(l) == ("aval" if cote_aval else "amont")


## L'autre gare d'une ligne à gare alpha : renvoi fixe, sans moteur ni tension.
static func renvoi(l: LigneRemontee, cote_aval: bool) -> bool:
	return cote(l) == ("amont" if cote_aval else "aval")


# --- dessin --------------------------------------------------------------------------------------------------------

func construire(g: Node3D, znez: float, zc: float) -> void:
	_zc = zc
	_sg = signf(zc - znez)
	var H: float = lg.H_CABLE_GARE
	var yl: float = H + DY_LONGERON
	var gris: String = "galva_pylone"
	for sx in [-1.0, 1.0]:
		var x: float = sx * X_LONGERON
		RemonteeKit.barre(g, Vector3(x, yl, zc - _sg * AVANT), Vector3(x, yl, zc + _sg * ARRIERE), R_LONGERON, gris, 20)
		# bouts fermés, sans inscription
		for b in [-AVANT - 0.02, ARRIERE + 0.02]:
			RemonteeKit.cylindre(g, R_LONGERON + 0.03, R_LONGERON + 0.03, 0.06, Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(x, yl, zc + _sg * b)), "peinture_gris", 20)
		# une grosse jambe inclinée de chaque côté, sur son massif
		var pied: Vector3 = Vector3(sx * 5.45, 0.25, zc + _sg * 1.9)
		RemonteeKit.barre(g, pied, Vector3(x, yl - 0.10, zc + _sg * 0.3), 0.40, gris, 20)
		RemonteeKit.boite_en(g, Vector3(1.5, 0.45, 1.7), pied + Vector3(0, -0.10, 0), "beton")
		RemonteeKit.cylindre(g, 0.56, 0.56, 0.08, Transform3D(Basis.IDENTITY, pied + Vector3(0, 0.16, 0)), gris, 16)
		# vérin de tension : corps tenu au longeron, à l'arrière ; la tige est au chariot
		var yv: float = yl + 0.02
		var xv: float = sx * (X_LONGERON - R_LONGERON - 0.16)
		RemonteeKit.barre(g, Vector3(xv, yv, zc + _sg * 4.1), Vector3(xv, yv, zc + _sg * 2.7), 0.10, "jaune_securite", 12)
		RemonteeKit.boite_en(g, Vector3(0.34, 0.22, 0.16), Vector3(xv + sx * 0.10, yv, zc + _sg * 4.05), gris)
	# traverses des longerons, aux deux bouts, au-dessus du câble
	for b2 in [-AVANT + 0.5, ARRIERE - 0.5]:
		RemonteeKit.barre(g, Vector3(-X_LONGERON, yl, zc + _sg * b2), Vector3(X_LONGERON, yl, zc + _sg * b2), 0.17, gris, 12)
	# échelle d'accès, du sol à la passerelle, contre une jambe
	var xe: float = -X_LONGERON - 0.75
	var e0: Vector3 = Vector3(xe - 0.55, 0.0, zc - _sg * 1.5)
	var e1: Vector3 = Vector3(xe, yl + 1.35, zc - _sg * 1.9)
	for dz in [-0.2, 0.2]:
		RemonteeKit.barre(g, e0 + Vector3(0, 0, dz), e1 + Vector3(0, 0, dz), 0.024, "galva", 5)
	for k in range(1, int((e1.y - e0.y) / 0.32)):
		var p: Vector3 = e0.lerp(e1, float(k) * 0.32 / (e1.y - e0.y))
		RemonteeKit.barre(g, p + Vector3(0, 0, -0.2), p + Vector3(0, 0, 0.2), 0.014, "galva", 4)
	_chariot(g, yl)


func _chariot(g: Node3D, yl: float) -> void:
	chariot = Node3D.new()
	chariot.name = "ChariotAlpha"
	chariot.position = Vector3(0, 0, _zc)
	g.add_child(chariot)
	var c: Node3D = chariot
	var gris: String = "peinture_gris"
	var xi: float = X_LONGERON - R_LONGERON - 0.05
	# cadre : deux traverses à galets roulant sur les longerons, deux longrines
	for b in [-1.35, 1.65]:
		RemonteeKit.boite_en(c, Vector3(2.0 * xi, 0.42, 0.34), Vector3(0, yl + 0.42, _sg * b), gris)
		for sx in [-1.0, 1.0]:
			RemonteeKit.boite_en(c, Vector3(0.55, 0.30, 0.42), Vector3(sx * (X_LONGERON - 0.12), yl + R_LONGERON + 0.17, _sg * b), gris)
			RemonteeKit.cylindre(c, 0.13, 0.13, 0.34, Transform3D(Basis(Vector3.FORWARD, PI * 0.5), Vector3(sx * X_LONGERON, yl + R_LONGERON + 0.10, _sg * b)), "acier_noir", 12)
	for sx in [-1.0, 1.0]:
		RemonteeKit.boite_en(c, Vector3(0.30, 0.42, 3.0), Vector3(sx * 1.35, yl + 0.42, _sg * 0.15), gris)
		# tige du vérin
		var xv: float = sx * (X_LONGERON - R_LONGERON - 0.16)
		RemonteeKit.barre(c, Vector3(xv, yl + 0.02, _sg * 1.65), Vector3(xv, yl + 0.02, _sg * 3.2), 0.05, "alu_pince", 10)
		RemonteeKit.boite_en(c, Vector3(0.18, 0.50, 0.14), Vector3(xv, yl + 0.18, _sg * 1.65), gris)
	# plancher de la capsule
	var yp: float = yl + 0.68
	RemonteeKit.boite_en(c, Vector3(L_CAPSULE - 0.1, 0.08, 3.3), Vector3(0, yp - 0.04, _sg * 0.15), "caillebotis")
	# réducteur, moteur et frein, vus à travers la verrière et de dessous
	RemonteeKit.boite_en(c, Vector3(1.25, 0.85, 1.15), Vector3(0, yp + 0.42, 0), "bleu_reducteur")
	RemonteeKit.cylindre(c, 0.34, 0.34, 1.35, Transform3D(Basis(Vector3.FORWARD, PI * 0.5), Vector3(1.45, yp + 0.55, 0)), "bleu_moteur", 16)
	RemonteeKit.cylindre(c, 0.40, 0.40, 0.06, Transform3D(Basis(Vector3.FORWARD, PI * 0.5), Vector3(0.72, yp + 0.55, 0)), "acier", 16)
	RemonteeKit.boite_en(c, Vector3(0.75, 1.45, 0.45), Vector3(-1.9, yp + 0.72, -_sg * 0.6), "alu_boitier")
	_capsule(c, yp)
	# passerelle à garde-corps côté ligne
	RemonteeKit.boite_en(c, Vector3(L_CAPSULE + 1.6, 0.05, 0.85), Vector3(-0.4, yp, -_sg * 2.05), "caillebotis")
	var za: float = -_sg * 2.45
	var x0: float = -L_CAPSULE * 0.5 - 1.15
	var x1: float = L_CAPSULE * 0.5 + 0.35
	for y in [0.55, 1.05]:
		RemonteeKit.barre(c, Vector3(x0, yp + y, za), Vector3(x1, yp + y, za), 0.022, "galva", 5)
	for k in range(7):
		var x: float = lerpf(x0, x1, k / 6.0)
		RemonteeKit.barre(c, Vector3(x, yp, za), Vector3(x, yp + 1.05, za), 0.022, "galva", 5)


## Capsule balayée en travers de la ligne : verrière de VITRES vitres entre des montants clairs, tôle blanche côté ligne,
## flancs pleins.
func _capsule(c: Node3D, yp: float) -> void:
	var xm: float = L_CAPSULE * 0.5
	var pans: Array = [["vitrage_sombre", VERRIERE], ["blanc_plaque", TOLE]]
	for e in pans:
		_surface(c, e[1], -xm, xm, yp, String(e[0]))
	var tour: Array = VERRIERE + TOLE.slice(1)
	for sx in [-1.0, 1.0]:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var o: Vector3 = Vector3(sx * xm, yp + 1.1, _sg * 0.1)
		for k in range(tour.size() - 1):
			var p: Vector3 = Vector3(sx * xm, yp + float(tour[k][1]), _sg * float(tour[k][0]))
			var q: Vector3 = Vector3(sx * xm, yp + float(tour[k + 1][1]), _sg * float(tour[k + 1][0]))
			_tri(st, o, p, q, Vector3(sx, 0, 0))
		_tri(st, o, Vector3(sx * xm, yp, _sg * float(TOLE[-1][0])), Vector3(sx * xm, yp, _sg * float(VERRIERE[0][0])), Vector3(sx, 0, 0))
		_poser(c, st, "blanc_plaque")
		# joue : le bord de la coque dépasse des vitres
		for k in range(tour.size() - 1):
			_nervure(c, sx * xm, tour[k], tour[k + 1], yp, 0.14)
	for v in range(1, VITRES):
		for k in range(VERRIERE.size() - 1):
			_nervure(c, lerpf(-xm, xm, float(v) / VITRES), VERRIERE[k], VERRIERE[k + 1], yp, 0.07)


func _nervure(c: Node3D, x: float, a: Array, b: Array, yp: float, l: float) -> void:
	RemonteeKit.poutre(c, Vector3(x, yp + float(a[1]), _sg * float(a[0])), Vector3(x, yp + float(b[1]), _sg * float(b[0])), l, 0.07, "blanc_plaque", Vector3.RIGHT)


func _surface(c: Node3D, prof: Array, x0: float, x1: float, yp: float, m: String) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for k in range(prof.size() - 1):
		var a: Vector3 = Vector3(x0, yp + float(prof[k][1]), _sg * float(prof[k][0]))
		var b: Vector3 = Vector3(x0, yp + float(prof[k + 1][1]), _sg * float(prof[k + 1][0]))
		var n: Vector3 = Vector3.RIGHT.cross(b - a).normalized()
		if n.dot((a + b) * 0.5 - Vector3(x0, yp + 1.1, _sg * 0.1)) < 0.0:
			n = -n
		var dx: Vector3 = Vector3(x1 - x0, 0, 0)
		_tri(st, a, b, b + dx, n)
		_tri(st, a, b + dx, a + dx, n)
	_poser(c, st, m)


## Triangle tourné vers `n` (face avant de Godot : sens des aiguilles d'une montre, vue de l'avant).
static func _tri(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, n: Vector3) -> void:
	var l: Array = [a, b, c] if (b - a).cross(c - a).dot(n) < 0.0 else [a, c, b]
	for p in l:
		st.set_normal(n)
		st.set_uv(Vector2.ZERO)
		st.add_vertex(p)


static func _poser(c: Node3D, st: SurfaceTool, m: String) -> void:
	var mi := MeshInstance3D.new()
	st.set_material(RemonteeKit.mat(m))
	mi.mesh = st.commit()
	c.add_child(mi)


## Pièces fixes de la poulie (arbre, bâti) : elles vont avec le chariot.
func prendre_poulie(roue_n: Node3D, fixes: Array) -> void:
	roue = roue_n
	for n in fixes:
		chariot.add_child(n)
		(n as Node3D).position += Vector3(roue_n.position.x, roue_n.position.y, 0.0)
	MeshMerge.merge(chariot, [], "Chariot")


## Boîtes de collision [taille, centre], repère de la gare (sol à y = 0).
func collisions() -> Array:
	var out: Array = []
	for sx in [-1.0, 1.0]:
		out.append([Vector3(1.5, 1.4, 1.7), Vector3(sx * 5.40, 0.7, _z(1.75))])
		out.append([Vector3(1.0, 2.6, 1.1), Vector3(sx * 4.85, 2.7, _z(0.95))])
	return out


func _z(b: float) -> float:
	var L: float = lg.longueur_h()
	return (lg.l_gare if aval else -L - lg.l_gare) + (1.0 if aval else -1.0) * b


# --- marche --------------------------------------------------------------------------------------------------------

## Sur-longueur (m) prise par les chaînettes des deux brins, à la charge du moment.
func surlongueur() -> float:
	var H: float = lg._tension
	if H <= 0.0 or lg._n_appuis < 2:
		return 0.0
	var e: float = maxf(lg.espacement, 8.0)
	var g: float = 9.81
	var w0: float = 0.0039 * lg.diametre_cable * lg.diametre_cable * g + lg.masse_vehicule() * g / e
	var w1: float = OccupationRemontees.PAX_KG * lg.places_vehicule() * g / e
	var s: float = 0.0
	for j in range(lg._n_appuis - 1):
		var l: float = lg._appuis[j + 1] - lg._appuis[j]
		var d: float = (lg._appuis[j + 1] + lg._appuis[j]) * 0.5
		for montee in [true, false]:
			var w: float = w0 + w1 * lg.occupation_en(d, montee)
			s += w * w * l * l * l / (24.0 * H * H)
	return s


func avancer(delta: float) -> void:
	if chariot == null or roue == null or not is_instance_valid(chariot) or not is_instance_valid(roue):
		return
	_t += delta
	if _surlongueur0 < 0.0 or _t >= 1.0:
		_t = 0.0
		var s: float = surlongueur()
		if _surlongueur0 < 0.0:
			_surlongueur0 = s
		_cible = clampf((_surlongueur0 - s) * 0.5, -COURSE_MAX, COURSE_MAX)
	if absf(_cible - course) < 1e-5:
		return
	course += (_cible - course) * (1.0 - exp(-delta / TAU_VERIN))
	chariot.position.z = _zc + _sg * course
	roue.position.z = _zc + _sg * course
