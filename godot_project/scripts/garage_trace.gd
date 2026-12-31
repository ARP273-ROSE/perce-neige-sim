extends RefCounted
## Tracé du rail d'un garage de remontée dans l'emprise réelle d'un bâtiment (BD TOPO, OSM) : aiguillage sur le contour, rangées
## en épingles, retour au contour par un second aiguillage. De la géométrie seule, dans le plan de la gare (x en travers, d
## derrière le bout du câble). Le plan intérieur des garages n'est décrit nulle part : rangées, rayons et place des portes sont
## ESTIMÉS ; l'emprise ne l'est pas. Rien n'est agrandi : si les véhicules ne tiennent pas, le tracé est refusé et le dit.

const R_LIAISON: float = 3.0              # rayon des liaisons — ESTIMÉ
const PAS: float = 0.5
const MARGE: float = 0.35                 # véhicule → mur
const PORTES: int = 2                     # une entrée et une sortie au plus : un tracé qui perce davantage est refusé
const ENTRE: float = 0.5                  # entre deux rangées (passage d'un agent)


## rail : [[point, direction, m depuis l'entrée de la gare], …] ; enc : longueur, largeur d'un véhicule ; n : à loger.
## Rend {"plan", "debut", "fin", "entree", "sortie", "places", "portes"} ou {"refus": raison}.
static func tracer(contour: PackedVector2Array, rail: Array, enc: Vector2, n: int) -> Dictionary:
	if contour.size() < 3 or rail.size() < 4:
		return {"refus": "pas d'emprise"}
	var r: float = maxf(1.6, (enc.y + ENTRE) * 0.5)
	var mieux: Dictionary = {}
	var note: float = INF
	var max_places: int = 0
	var raison: String = "emprise trop petite"
	for ax in _axes(contour):
		for se in _serpentins(contour, ax, enc, r, n):
			max_places = maxi(max_places, int(se["places"]))
			if int(se["places"]) < n:
				continue
			raison = "aucun passage libre du contour au bâtiment"
			for sens in 2:
				var pts: PackedVector2Array = se["pts"].duplicate()
				if sens == 1:
					pts.reverse()
				var t: Dictionary = _relier(pts, rail, contour, enc)
				if not t.is_empty() and float(t["note"]) + 0.02 * float(se["longueur"]) < note:
					note = float(t["note"]) + 0.02 * float(se["longueur"])
					t["places"] = se["places"]
					mieux = t
	return mieux if not mieux.is_empty() else {"refus": raison, "places": max_places}


## Les deux directions du plus petit rectangle posé sur un mur.
static func _axes(p: PackedVector2Array) -> Array:
	var m: float = INF
	var o: Vector2 = Vector2.RIGHT
	for i in p.size():
		var u: Vector2 = p[i] - p[i - 1]
		if u.length() < 0.5:
			continue
		u = u.normalized()
		var a: Vector2 = Vector2(INF, INF)
		var b: Vector2 = -a
		for q in p:
			var w: Vector2 = Vector2(q.dot(u), q.dot(u.orthogonal()))
			a = a.min(w)
			b = b.max(w)
		if (b.x - a.x) * (b.y - a.y) < m:
			m = (b.x - a.x) * (b.y - a.y)
			o = u
	return [o, o.orthogonal()]


## Partie de la droite {v = cste} (repère u, v) tenue dans l'emprise sur toute la largeur d'un véhicule : la plus longue.
static func _travee(p: PackedVector2Array, u: Vector2, v: float, demi: float) -> Vector2:
	var w: Vector2 = u.orthogonal()
	var ok: Vector2 = Vector2(-INF, INF)
	var parts: Array = [ok]
	for dv in [-demi, 0.0, demi]:
		var x: PackedFloat32Array = PackedFloat32Array()
		for i in p.size():
			var a: Vector2 = p[i - 1]
			var b: Vector2 = p[i]
			var va: float = a.dot(w) - v - dv
			var vb: float = b.dot(w) - v - dv
			if (va > 0.0) != (vb > 0.0):
				x.append(lerpf(a.dot(u), b.dot(u), va / (va - vb)))
		x.sort()
		var suite: Array = []
		for k in range(0, x.size() - 1, 2):
			for q in parts:
				var i0: float = maxf(q.x, x[k])
				var i1: float = minf(q.y, x[k + 1])
				if i1 > i0:
					suite.append(Vector2(i0, i1))
		parts = suite
	var m: Vector2 = Vector2.ZERO
	for q in parts:
		if q.y - q.x > m.y - m.x:
			m = q
	return m


## Rangées en épingles possibles dans une direction : du moins de rangées qui suffit au plus qui tient.
static func _serpentins(p: PackedVector2Array, u: Vector2, enc: Vector2, r: float, n: int) -> Array:
	var w: Vector2 = u.orthogonal()
	var v0: float = INF
	var v1: float = -INF
	for q in p:
		v0 = minf(v0, q.dot(w))
		v1 = maxf(v1, q.dot(w))
	var demi: float = enc.y * 0.5 + MARGE
	var bout: float = enc.x * 0.5 + MARGE
	var sorties: Array = []
	var pas: float = 2.0 * r
	var nmax: int = int((v1 - v0 - 2.0 * demi) / pas) + 1
	for nr in range(1, mini(nmax, 14) + 1):
		var libre: float = (v1 - v0) - 2.0 * demi - pas * (nr - 1)
		var trouve: bool = false
		for cale in [0.0, 0.5, 1.0]:
			var tr: Array = []
			for k in nr:
				tr.append(_travee(p, u, v0 + demi + libre * cale + pas * k, demi))
			if tr.any(func(t: Vector2) -> bool: return t.y - t.x < 2.0 * (r + bout)):
				continue
			for depart in 2:                 # premier demi-tour à droite ou à gauche
				var pts: PackedVector2Array = PackedVector2Array()
				var lon: float = 0.0
				for k in nr:
					var a_droite: bool = (k + depart) % 2 == 0
					var v: float = v0 + demi + libre * cale + pas * k
					var g0: float = tr[k].x + bout
					var g1: float = tr[k].y - bout
					if k > 0:
						g0 = maxf(g0, tr[k - 1].x + bout + r) if a_droite else g0
						g1 = minf(g1, tr[k - 1].y - bout - r) if not a_droite else g1
					if k < nr - 1:
						g0 = maxf(g0, maxf(tr[k + 1].x, tr[k].x) + bout + r) if not a_droite else g0
						g1 = minf(g1, minf(tr[k + 1].y, tr[k].y) - bout - r) if a_droite else g1
					if k > 0:
						# (même abscisse que la fin de la rangée d'avant)
						var fin: float = pts[-1].dot(u)
						if a_droite:
							g0 = fin
						else:
							g1 = fin
						var c: Vector2 = u * fin + w * (v - r)
						for j in range(1, 8):
							var an: float = PI * j / 8.0
							pts.append(c + w * (-cos(an) * r) + u * ((1.0 if not a_droite else -1.0) * sin(an) * r))
					if g1 - g0 < 0.5:
						lon = -INF
						break
					pts.append(u * (g0 if a_droite else g1) + w * v)
					pts.append(u * (g1 if a_droite else g0) + w * v)
				if lon < 0.0 or pts.size() < 2:
					continue
				for k in range(1, pts.size()):
					lon += pts[k - 1].distance_to(pts[k])
				# (un demi-tour écarte un peu les véhicules : place comptée pour 1,25)
				var places: int = int((lon - PI * r * (nr - 1) * 0.25) / (enc.x + 0.05)) + 1
				sorties.append({"pts": pts, "longueur": lon, "places": places})
				trouve = trouve or places >= n
		if trouve:
			break
	return sorties


# --- liaisons ------------------------------------------------------------------------------------------------
static func _relier(pts: PackedVector2Array, rail: Array, contour: PackedVector2Array, enc: Vector2) -> Dictionary:
	var a: Vector2 = pts[0]
	var da: Vector2 = (pts[1] - pts[0]).normalized()
	var b: Vector2 = pts[-1]
	var db: Vector2 = (pts[-1] - pts[-2]).normalized()
	var entrees: Array = []
	var sorties: Array = []
	for i in rail.size():
		for e in _dubins(rail[i][0], rail[i][1], a, da):
			if _libre(e, rail, i, true, pts) and _portes(e, contour).size() <= PORTES:
				entrees.append([_lon(e), i, e])
		for s in _dubins(b, db, rail[i][0], rail[i][1]):
			if _libre(s, rail, i, false, pts) and _portes(s, contour).size() <= PORTES:
				sorties.append([_lon(s), i, s])
	var tri := func(x: Array, y: Array) -> bool: return x[0] < y[0]
	entrees.sort_custom(tri)
	sorties.sort_custom(tri)
	var m: float = INF
	var r: Dictionary = {}
	for e in entrees.slice(0, 40):
		for s in sorties.slice(0, 40):
			if float(e[0]) + float(s[0]) >= m:
				break
			if float(rail[s[1]][2]) < float(rail[e[1]][2]) + enc.x * 2.0 or _croise(e[2], s[2]):
				continue
			var baies: Array = _portes(e[2], contour) + _portes(s[2], contour)
			if baies.size() > PORTES:
				continue
			m = float(e[0]) + float(s[0])
			var plan: PackedVector2Array = (e[2] as PackedVector2Array).duplicate()
			plan.append_array(pts.slice(1))
			plan.append_array((s[2] as PackedVector2Array).slice(1))
			r = {"note": m, "plan": _serre(plan), "debut": float(e[0]), "fin": _lon(plan) - float(s[0]), "entree": rail[e[1]][2], "sortie": rail[s[1]][2],
				"portes": baies}
			break
	return r


## La liaison ne traverse ni le contour, ni les rangées, ni elle-même.
static func _libre(l: PackedVector2Array, rail: Array, i: int, entree: bool, pts: PackedVector2Array) -> bool:
	for k in range(1, l.size()):
		for j in range(1, rail.size()):
			if absi(j - i) <= 1 or j - 1 == i:
				continue
			if Geometry2D.segment_intersects_segment(l[k - 1], l[k], rail[j - 1][0], rail[j][0]) != null:
				return false
		for j in range(2 if entree else 1, pts.size() if entree else pts.size() - 1):
			if Geometry2D.segment_intersects_segment(l[k - 1], l[k], pts[j - 1], pts[j]) != null:
				return false
	return true


static func _croise(a: PackedVector2Array, b: PackedVector2Array) -> bool:
	for k in range(1, a.size()):
		for j in range(1, b.size()):
			if Geometry2D.segment_intersects_segment(a[k - 1], a[k], b[j - 1], b[j]) != null:
				return true
	return false


## Où la liaison perce un mur : [point, direction].
static func _portes(l: PackedVector2Array, p: PackedVector2Array) -> Array:
	var o: Array = []
	for k in range(1, l.size()):
		for i in p.size():
			var x: Variant = Geometry2D.segment_intersects_segment(l[k - 1], l[k], p[i - 1], p[i])
			if x != null:
				o.append([x, (l[k] - l[k - 1]).normalized()])
	return o


## Plus courts chemins de rayon R_LIAISON (arc, droite, arc) de (p, dp) à (q, dq).
static func _dubins(p: Vector2, dp: Vector2, q: Vector2, dq: Vector2) -> Array:
	var o: Array = []
	var r: float = R_LIAISON
	if p.distance_to(q) > 90.0:
		return o
	for s0 in [1.0, -1.0]:
		for s1 in [1.0, -1.0]:
			var c0: Vector2 = p + dp.rotated(s0 * PI * 0.5) * r
			var c1: Vector2 = q + dq.rotated(s1 * PI * 0.5) * r
			var v: Vector2 = c1 - c0
			var d: float = v.length()
			var h: Vector2
			if s0 == s1:
				if d < 0.05:
					continue
				h = v / d
			else:
				if d < 2.0 * r:
					continue
				h = (v / d).rotated(s0 * asin(2.0 * r / d))
			var t0: Vector2 = c0 + h.rotated(-s0 * PI * 0.5) * r
			var t1: Vector2 = c1 + h.rotated(-s1 * PI * 0.5) * r
			var a0: float = fposmod(s0 * dp.angle_to(h), TAU)
			var a1: float = fposmod(s1 * h.angle_to(dq), TAU)
			a0 = 0.0 if a0 > TAU - 0.01 else a0
			a1 = 0.0 if a1 > TAU - 0.01 else a1
			if a0 > PI * 1.3 or a1 > PI * 1.3:
				continue
			var l: PackedVector2Array = PackedVector2Array([p])
			var m: int = ceili(a0 * r / PAS)
			for k in range(1, m + 1):
				l.append(c0 + (p - c0).rotated(s0 * a0 * k / m))
			l.append(t1)
			m = ceili(a1 * r / PAS)
			for k in range(1, m + 1):
				l.append(c1 + (t1 - c1).rotated(s1 * a1 * k / m))
			if t0.distance_to(l[ceili(a0 * r / PAS)]) < 0.05 and l[-1].distance_to(q) < 0.05:
				o.append(l)
	return o


static func _lon(l: PackedVector2Array) -> float:
	var s: float = 0.0
	for k in range(1, l.size()):
		s += l[k - 1].distance_to(l[k])
	return s


static func _serre(o: PackedVector2Array) -> PackedVector2Array:
	var f: PackedVector2Array = PackedVector2Array([o[0]])
	for k in range(1, o.size()):
		var l: float = o[k - 1].distance_to(o[k])
		if l < 0.02:
			continue
		var m: int = maxi(1, ceili(l / 1.5))
		for j in range(1, m + 1):
			f.append(o[k - 1].lerp(o[k], float(j) / m))
	return f
