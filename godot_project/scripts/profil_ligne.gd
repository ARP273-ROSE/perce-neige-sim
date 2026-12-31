class_name ProfilLigne
extends Control
## Vue de profil d'une remontée dans son pupitre (demande du 03/12/2026 : « une vue de profil de la ligne en fonction du
## relief avec les pylônes, comme la vue 2D de Perce-Neige mais pour toutes les remontées », et le schéma de position en
## temps réel du Funival) : neige, câble (ou voie), pylônes, véhicules et joueur, à chaque instant.

const N: int = 90
const H: float = 150.0
var ligne: LigneRemontee = null
var _de: LigneRemontee = null
var _d: Dictionary = {}
var _t: float = 0.0


func _ready() -> void:
	custom_minimum_size = Vector2(0, H)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


## Profil d'une ligne construite : L, altitudes de la neige et du câble tous les L/N, pylônes [d, pied, tête].
static func donnees(lg: LigneRemontee) -> Dictionary:
	if lg == null or not is_instance_valid(lg) or not lg.pret:
		return {}
	var L: float = lg.longueur_h()
	if L < 1.0:
		return {}
	var y0: float = lg.global_position.y
	var sol: Array = []
	var cable: Array = []
	var fu: Funival = lg as Funival
	for k in range(N + 1):
		var d: float = L * float(k) / float(N)
		sol.append(snappedf(y0 + lg.terrain(d), 0.1))
		cable.append(snappedf(y0 + (fu.y_voie(d) if fu != null else lg.y_cable(d)), 0.1))
	var pyl: Array = []
	if fu == null:
		for p in lg.pylones:
			var dp: float = float(p["d"])
			pyl.append([snappedf(dp, 1.0), snappedf(y0 + lg.terrain(dp), 0.1), snappedf(y0 + lg.y_cable(dp), 0.1)])
	return {"L": snappedf(L, 0.1), "sol": sol, "cable": cable, "pyl": pyl,
		"portail": snappedf(fu.portail_d, 1.0) if fu != null else -1.0}


## Abscisses des véhicules en ligne : [d, montée ?] — les cent premiers suffisent au dessin.
static func vehicules(lg: LigneRemontee) -> Array:
	var o: Array = []
	if lg == null or not is_instance_valid(lg) or not lg.pret:
		return o
	for e in lg._vehicules:
		if lg.vaetvient():
			o.append([roundi(float(e[1])), o.is_empty()])
		else:
			var p: Vector3 = lg.point(float(e[1]))[0]
			o.append([roundi(clampf(-p.z, 0.0, lg.longueur_h())), signf(p.x) == signf(lg._x_brin(true))])
		if o.size() >= 100:
			break
	return o


## Abscisse du joueur sur la ligne, NAN s'il en est loin.
static func joueur(lg: LigneRemontee) -> float:
	var dom: Node = lg.get_parent() if lg != null and is_instance_valid(lg) else null
	var sk: Node3D = dom.get("skieur") if dom != null else null
	if sk == null:
		return NAN
	var q: Vector3 = lg.to_local(sk.global_position)
	var L: float = lg.longueur_h()
	return NAN if absf(q.x) > 60.0 or -q.z < -60.0 or -q.z > L + 60.0 else clampf(-q.z, 0.0, L)


func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	_t -= delta
	if _t > 0.0:
		return
	_t = 0.1
	if ligne != _de or _d.is_empty():
		_de = ligne
		_d = donnees(ligne)
	queue_redraw()


func _y(tab: Array, d: float) -> float:
	var f: float = clampf(d / float(_d["L"]), 0.0, 1.0) * float(N)
	var i: int = mini(int(f), N - 1)
	return lerpf(float(tab[i]), float(tab[i + 1]), f - float(i))


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.05, 0.08, 0.13, 0.9))
	if _d.is_empty() or ligne == null or not is_instance_valid(ligne):
		return
	var sol: Array = _d["sol"]
	var cable: Array = _d["cable"]
	var y_min: float = INF
	var y_max: float = -INF
	for k in range(N + 1):
		y_min = minf(y_min, minf(sol[k], cable[k]))
		y_max = maxf(y_max, maxf(sol[k], cable[k]))
	var L: float = _d["L"]
	var m: float = 14.0
	# même échelle pour la longueur et l'altitude (24/12/2026, question d'utilisateur : « c'est 1:1 entre la longueur et
	# l'altitude ? » — non : la hauteur était étirée pour remplir le cadre, les pentes paraissaient plus raides) ; le
	# profil est centré dans la largeur quand c'est la hauteur qui limite
	var ex: float = minf((size.x - 2.0 * m) / L, (size.y - 2.0 * m - 12.0) / maxf(y_max - y_min, 1.0))
	var ey: float = ex
	var x0: float = m + (size.x - 2.0 * m - L * ex) * 0.5
	var pt := func(d: float, y: float) -> Vector2: return Vector2(x0 + d * ex, size.y - m - (y - y_min) * ey)
	# neige
	var poly: PackedVector2Array = PackedVector2Array([Vector2(x0, size.y - 4.0)])
	var l_sol: PackedVector2Array = PackedVector2Array()
	var l_cab: PackedVector2Array = PackedVector2Array()
	for k2 in range(N + 1):
		var d2: float = L * float(k2) / float(N)
		poly.append(pt.call(d2, sol[k2]))
		l_sol.append(pt.call(d2, sol[k2]))
		l_cab.append(pt.call(d2, cable[k2]))
	poly.append(Vector2(x0 + L * ex, size.y - 4.0))
	if not Geometry2D.triangulate_polygon(poly).is_empty():
		draw_colored_polygon(poly, Color(0.80, 0.86, 0.93, 0.35))
	draw_polyline(l_sol, Color(0.92, 0.96, 1.0), 1.5)
	for p in _d["pyl"]:
		draw_line(pt.call(float(p[0]), float(p[1])), pt.call(float(p[0]), float(p[2])), Color(0.70, 0.74, 0.80), 1.5)
	draw_polyline(l_cab, Color(1.0, 0.75, 0.25), 1.5)
	if float(_d["portail"]) > 0.0:
		var q: Vector2 = pt.call(float(_d["portail"]), _y(cable, float(_d["portail"])))
		draw_line(q + Vector2(0, -8), q + Vector2(0, 8), Color(0.6, 0.6, 0.65), 2.0)
	var i_v: int = 0
	for v in vehicules(ligne):
		var c: Color = Color(1.0, 0.35, 0.30) if bool(v[1]) else Color(0.40, 0.70, 1.0)
		var b: Vector2 = pt.call(float(v[0]), _y(cable, float(v[0])))
		if ligne.vaetvient():
			draw_rect(Rect2(b - Vector2(8, 6), Vector2(16, 12)), c)
			draw_string(ThemeDB.fallback_font, b + Vector2(-4, 5), str(i_v + 1), HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color.BLACK)
		else:
			draw_circle(b, 2.5, c)
		i_v += 1
	var dj: float = joueur(ligne)
	if is_finite(dj):
		var bj: Vector2 = pt.call(dj, _y(sol, dj))
		draw_circle(bj, 5.0, Color(0.3, 1.0, 0.4))
		draw_arc(bj, 5.0, 0.0, TAU, 16, Color.BLACK, 1.0)
	var f: Font = ThemeDB.fallback_font
	draw_string(f, Vector2(m, 14), "%d m" % roundi(float(sol[0])), HORIZONTAL_ALIGNMENT_LEFT, -1, PolicesJeu.lisible(13), Color(0.8, 0.85, 0.9))
	draw_string(f, Vector2(size.x - m - 70, 14), "%d m" % roundi(float(sol[N])), HORIZONTAL_ALIGNMENT_RIGHT, 70, PolicesJeu.lisible(13), Color(0.8, 0.85, 0.9))
