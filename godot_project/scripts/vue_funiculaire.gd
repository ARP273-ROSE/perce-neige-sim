extends Control
## Funiculaire vu en coupe (terrain réel au-dessus du tunnel, deux rames, gares, évitement) ou en plan (tracé et courbes) :
## les deux vues 2D du programme PC. Molette ou boutons : zoom ; de près, la vue suit la rame. Même échelle en longueur et en
## hauteur.

const N: int = 220
var main: Node = null
var en_plan: bool = false
var zoom: float = 1.0
var _pts: PackedVector3Array = PackedVector3Array()       # voie, du bas vers le haut
var _sol: PackedVector2Array = PackedVector2Array()       # terrain (distance, −altitude), 600 m de plus à chaque bout
const BOUT: float = 600.0
var _d: PackedFloat32Array = PackedFloat32Array()        # distance horizontale cumulée
var _t: float = 0.0


func _ready() -> void:
	custom_minimum_size = Vector2(620, 420)
	clip_contents = true
	mouse_filter = Control.MOUSE_FILTER_STOP


func _gui_input(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.pressed and e.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
		grossir(1.25 if e.button_index == MOUSE_BUTTON_WHEEL_UP else 0.8)
		accept_event()


func grossir(k: float) -> void:
	zoom = clampf(zoom * k, 1.0, 30.0)
	queue_redraw()


func _relever() -> void:
	var tn: Node = main.tunnel
	var h: float = 0.0
	for k in range(N + 1):
		var p: Vector3 = tn.transform_at(PNConstants.LENGTH * float(k) / float(N)).origin
		if k > 0:
			h += Vector2(p.x - _pts[k - 1].x, p.z - _pts[k - 1].z).length()
		_pts.append(p)
		_d.append(h)
	if main.relief == null:
		return
	var bas: Vector2 = Vector2(_pts[0].x - _pts[2].x, _pts[0].z - _pts[2].z).normalized()
	var haut: Vector2 = Vector2(_pts[N].x - _pts[N - 2].x, _pts[N].z - _pts[N - 2].z).normalized()
	for k in range(-30, N + 31):
		var q: Vector3 = _pts[clampi(k, 0, N)]
		var x: float = BOUT * (float(k) / 30.0 if k < 0 else float(k - N) / 30.0 if k > N else 0.0)
		var u: Vector2 = -bas if k < 0 else haut
		var y: float = main.relief.hauteur_partout(q.x + u.x * x, q.z + u.y * x)
		if is_finite(y):
			_sol.append(Vector2(_d[clampi(k, 0, N)] + x, -y))


func _process(dt: float) -> void:
	_t -= dt
	if _t > 0.0 or not is_visible_in_tree() or main == null or main.tunnel == null or main.physics == null:
		return
	_t = 0.1
	if _pts.is_empty():
		_relever()
	queue_redraw()


## Point de la voie à l'abscisse s : en coupe (distance, altitude), en plan (est, sud).
func _voie(s: float) -> Vector2:
	var f: float = clampf(s / PNConstants.LENGTH, 0.0, 1.0) * N
	var i: int = mini(int(f), N - 1)
	var p: Vector3 = _pts[i].lerp(_pts[i + 1], f - i)
	return Vector2(p.x, p.z) if en_plan else Vector2(lerpf(_d[i], _d[i + 1], f - i), -p.y)


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.03, 0.05, 0.08))
	if _pts.is_empty():
		return
	var voie: PackedVector2Array = PackedVector2Array()
	var sol: PackedVector2Array = PackedVector2Array()
	var r: Rect2 = Rect2(_voie(0.0), Vector2.ZERO)
	for k in range(N + 1):
		voie.append(_voie(PNConstants.LENGTH * float(k) / N))
		r = r.expand(voie[k])
	if not en_plan:
		sol = _sol
		for q in sol:
			r = r.expand(Vector2(clampf(q.x, r.position.x, r.end.x), q.y))
	var ph: TrainPhysics = main.physics
	var rame: Vector2 = _voie(ph.s)
	var e: float = minf((size.x - 60.0) / maxf(r.size.x, 1.0), (size.y - 70.0) / maxf(r.size.y, 1.0)) * zoom
	var centre: Vector2 = r.get_center().lerp(rame, clampf((zoom - 1.0) / 1.5, 0.0, 1.0))
	var au: Vector2 = Vector2(size.x * 0.5, size.y * 0.5 + 4.0)
	var pt := func(p: Vector2) -> Vector2: return au + (p - centre) * e
	var v2: PackedVector2Array = PackedVector2Array()
	for p in voie:
		v2.append(pt.call(p))
	if sol.size() > 1:
		var s2: PackedVector2Array = PackedVector2Array()
		for p in sol:
			s2.append(pt.call(p))
		for k in range(s2.size() - 1):                # (bandes : un polygone d'un bloc se croise là où la voie sort du sol)
			var bas: float = maxf(size.y, maxf(s2[k].y, s2[k + 1].y) + 1.0)
			draw_colored_polygon(PackedVector2Array([s2[k], s2[k + 1], Vector2(s2[k + 1].x, bas), Vector2(s2[k].x, bas)]), Color(0.27, 0.25, 0.24))
		draw_polyline(s2, Color(0.95, 0.98, 1.0), 3.0, true)
	draw_polyline(v2, Color(0.42, 0.48, 0.58), clampf(3.0 * e, 7.0, 26.0), true)
	draw_polyline(v2, Color(0.08, 0.10, 0.14), clampf(2.4 * e, 4.0, 21.0), true)
	# évitement, au milieu
	var ev: PackedVector2Array = PackedVector2Array()
	for k in range(9):
		ev.append(pt.call(_voie(lerpf(PNConstants.PASSING_START, PNConstants.PASSING_END, k / 8.0))))
	draw_polyline(ev, Color(1.0, 0.78, 0.30), 3.0, true)
	var f: Font = PolicesJeu.reguliere()
	for g in [[0.0, "Val Claret  %d m" % roundi(_pts[0].y)], [PNConstants.LENGTH, "Grande Motte  %d m" % roundi(_pts[N].y)]]:
		var c: Vector2 = pt.call(_voie(g[0]))
		draw_rect(Rect2(c - Vector2(5, 5), Vector2(10, 10)), Color(0.86, 0.88, 0.94))
		var larg: float = f.get_string_size(g[1], HORIZONTAL_ALIGNMENT_LEFT, -1, PolicesJeu.lisible(14)).x
		var t: Vector2 = Vector2(clampf(c.x - larg * 0.5, 6.0, maxf(6.0, size.x - larg - 6.0)), clampf(c.y + 24.0, 40.0, size.y - 8.0))
		if Rect2(Vector2.ZERO, size).grow(40.0).has_point(c):
			draw_string_outline(f, t, g[1], HORIZONTAL_ALIGNMENT_LEFT, -1, PolicesJeu.lisible(14), 5, Color(0.02, 0.03, 0.05))
			draw_string(f, t, g[1], HORIZONTAL_ALIGNMENT_LEFT, -1, PolicesJeu.lisible(14), Color(0.92, 0.95, 1.0))
	# rames, à leur longueur (32 m) quand le zoom la montre
	for x in [[PNConstants.miroir(ph.s), Color(0.55, 0.75, 0.98), "1" if main._scenario_rame2 else "2"], [ph.s, Color(1.0, 0.85, 0.30), "2" if main._scenario_rame2 else "1"]]:
		var c2: Vector2 = pt.call(_voie(x[0]))
		var a: Vector2 = pt.call(_voie(float(x[0]) - 16.0))
		var b: Vector2 = pt.call(_voie(float(x[0]) + 16.0))
		if a.distance_to(b) > 18.0:
			draw_line(a, b, x[1], clampf(2.6 * e, 8.0, 18.0), true)
		else:
			draw_circle(c2, 9.0, x[1])
		draw_string(PolicesJeu.grasse(), c2 + Vector2(-9.0, 5.0), x[2], HORIZONTAL_ALIGNMENT_CENTER, 18.0, 14, Color(0.03, 0.05, 0.08))
	draw_string(f, Vector2(10.0, 20.0), "%s   s %d m   %.1f m/s" % [("Plan, nord en haut" if en_plan else "Coupe"), roundi(ph.s), absf(ph.v)], HORIZONTAL_ALIGNMENT_LEFT, -1, PolicesJeu.lisible(14), Color(0.80, 0.86, 0.94))
	# échelle
	var m: float = 1000.0
	while m * e > size.x * 0.35:
		m *= 0.5 if m in [1000.0, 100.0, 10.0] else 0.2
	draw_line(Vector2(12, size.y - 10), Vector2(12 + m * e, size.y - 10), Color(0.92, 0.95, 1.0), 2.0)
	draw_string(f, Vector2(18 + m * e, size.y - 5), "%d m" % roundi(m), HORIZONTAL_ALIGNMENT_LEFT, -1, PolicesJeu.lisible(13), Color(0.92, 0.95, 1.0))
