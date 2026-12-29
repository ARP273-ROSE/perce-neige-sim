## Routes de la carte (decor.bin) en une seule surface. Chaque tronçon était dessiné seul, avec sa chaussée et ses quatre
## bandes de neige : aux carrefours tout se croisait (bandes noires, plaques blanches). Ici chaque sommet connaît son
## éloignement du bord de l'ENSEMBLE des chaussées et la hauteur commune du réseau : aux carrefours, les rubans se confondent,
## les coins s'arrondissent et le bourrelet de déneigement s'interrompt de lui-même. Le nuanceur part de celui du terrain :
## la neige du bourrelet est celle du sol voisin. Un carré n'est calculé qu'à portée de vue.
## Hauteurs du bourrelet, neige laissée sur la chaussée, usure : ESTIMÉ.
extends RefCounted

const CASE: float = 16.0               # case de recherche des tronçons voisins
const TALUS: float = 2.6               # du bord de la chaussée au pied du bourrelet
const PAS_FIN: float = 2.0             # au carrefour, devant une entrée, dans un virage serré
const PAS_MAX: float = 9.0             # en ligne droite
const FONDU: float = 14.0              # bout coupé (piste, gare) : la route passe sous la neige sur cette longueur
const ECART_NIVEAU: float = 2.0        # deux chaussées plus écartées que cela en hauteur ne se rejoignent pas
const COINS: float = 2.6               # arrondi des coins de carrefour
const HAUT: float = 0.10               # chaussée au-dessus du sol
const TRAVERS: Array = [-2.6, -1.8, -1.05, -0.4, 0.0]      # sommets en travers, du pied du bourrelet au bord de la chaussée

## Tronçons bout à bout : pts, y (sol lissé), f (1 dessinée, 0 sous la neige), s (abscisse), demi (demi-largeur), imp.
var chaines: Array = []
## Carré de côté `cote` → [[chaîne, tronçon], …].
var carres: Dictionary = {}
var cote: float = 600.0
var _cases: Dictionary = {}            # case → [chaîne << 20 | tronçon, …]
var _entrees: Dictionary = {}          # case → [[pied de la porte, direction vers la rue], …]


## (fil de travail) `lues` : routes de DecorPC._route_preparer ; `entrees` : portes des bâtiments.
func preparer(lues: Array, entrees: Array, cote_: float) -> void:
	cote = cote_
	_chainer(lues)
	for c in range(chaines.size()):
		var ch: Dictionary = chaines[c]
		var pts: PackedVector2Array = ch["pts"]
		var f: PackedFloat32Array = ch["f"]
		for i in range(pts.size() - 1):
			if f[i] <= 0.0 and f[i + 1] <= 0.0:
				continue
			var m: Vector2 = (pts[i] + pts[i + 1]) * 0.5
			var k: Vector2i = Vector2i((m / cote).floor())
			if not carres.has(k):
				carres[k] = []
			(carres[k] as Array).append([c, i])
			var cle: int = (c << 20) | i
			var n: int = int(pts[i].distance_to(pts[i + 1]) / (CASE * 0.5)) + 1
			var avant: Vector2i = Vector2i(1 << 30, 0)
			for j in range(n + 1):
				var kc: Vector2i = Vector2i((pts[i].lerp(pts[i + 1], float(j) / float(n)) / CASE).floor())
				if kc == avant:
					continue
				avant = kc
				if not _cases.has(kc):
					_cases[kc] = []
				(_cases[kc] as Array).append(cle)
	for e in entrees:
		var ke: Vector2i = Vector2i((((e[0] as Vector2) + (e[1] as Vector2) * 4.0) / CASE).floor())
		if not _entrees.has(ke):
			_entrees[ke] = []
		(_entrees[ke] as Array).append(e)


## Tronçons de même gabarit mis bout à bout là où deux seulement se touchent, puis allégés en ligne droite.
func _chainer(lues: Array) -> void:
	var bouts: Dictionary = {}
	for r in range(lues.size()):
		var p: PackedVector2Array = lues[r][0]
		for b in [0, 1]:
			var kb: Vector2i = Vector2i((p[0 if b == 0 else p.size() - 1] * 10.0).round())
			if not bouts.has(kb):
				bouts[kb] = []
			(bouts[kb] as Array).append([r, b])
	var pris: PackedByteArray = PackedByteArray()
	pris.resize(lues.size())
	for r0 in range(lues.size()):
		if pris[r0] == 1:
			continue
		# remonter jusqu'au premier tronçon de la file
		var r: int = r0
		var sens: int = 0                      # bout par lequel on entre dans r
		var vus: Dictionary = {r0: true}
		while true:
			var av: Array = _suivant(lues, bouts, pris, r, sens)
			if av.is_empty() or vus.has(av[0]):
				break
			r = av[0]
			sens = 1 - int(av[1])
			vus[r] = true
		var pts: PackedVector2Array = PackedVector2Array()
		var ys: PackedFloat32Array = PackedFloat32Array()
		var ok: Array = []
		var larg: float = float(lues[r][3])
		var imp: int = int(lues[r][4])
		while true:
			pris[r] = 1
			var p: PackedVector2Array = lues[r][0].duplicate()
			var y: PackedFloat32Array = lues[r][1].duplicate()
			var o: Array = (lues[r][2] as Array).duplicate()
			if sens == 1:
				p.reverse()
				y.reverse()
				o.reverse()
			var d: int = 0 if pts.is_empty() else 1
			pts.append_array(p.slice(d))
			ys.append_array(y.slice(d))
			ok.append_array(o.slice(d))
			var ap: Array = _suivant(lues, bouts, pris, r, 1 - sens)
			if ap.is_empty():
				break
			r = ap[0]
			sens = ap[1]
		chaines.append(_alleger(pts, ys, ok, larg, imp))


## Seul autre tronçon au bout `b` de r, de même gabarit : [tronçon, bout touché], ou [].
func _suivant(lues: Array, bouts: Dictionary, pris: PackedByteArray, r: int, b: int) -> Array:
	var p: PackedVector2Array = lues[r][0]
	var t: Array = bouts[Vector2i((p[0 if b == 0 else p.size() - 1] * 10.0).round())]
	if t.size() != 2:
		return []
	var a: Array = t[0] if int(t[1][0]) == r else t[1]
	if int(a[0]) == r or pris[a[0]] == 1 or absf(float(lues[a[0]][3]) - float(lues[r][3])) > 0.7:
		return []
	return a


func _alleger(pts: PackedVector2Array, ys: PackedFloat32Array, ok: Array, larg: float, imp: int) -> Dictionary:
	var n: int = pts.size()
	# éloignement du premier point coupé, le long de la route
	var f: PackedFloat32Array = PackedFloat32Array()
	f.resize(n)
	var d: float = FONDU
	for i in range(n):
		d = 0.0 if not ok[i] else minf(FONDU, d + (pts[i].distance_to(pts[i - 1]) if i > 0 else 0.0))
		f[i] = d
	d = FONDU
	for i in range(n - 1, -1, -1):
		d = 0.0 if not ok[i] else minf(FONDU, d + (pts[i].distance_to(pts[i + 1]) if i < n - 1 else 0.0))
		f[i] = smoothstep(0.0, 1.0, minf(f[i], d) / FONDU)
	var gp: PackedVector2Array = PackedVector2Array()
	var gy: PackedFloat32Array = PackedFloat32Array()
	var gf: PackedFloat32Array = PackedFloat32Array()
	var gs: PackedFloat32Array = PackedFloat32Array()
	var s: float = 0.0
	var i0: int = 0
	while true:
		gp.append(pts[i0])
		gy.append(ys[i0] - 0.12)      # (_route_preparer rend la chaussée, 12 cm au-dessus du sol)
		gf.append(f[i0])
		gs.append(s)
		if i0 >= n - 1:
			break
		var i1: int = i0 + 1
		while i1 < n - 1 and pts[i0].distance_to(pts[i1 + 1]) <= PAS_MAX and _droit(pts, ys, f, i0, i1 + 1):
			i1 += 1
		s += pts[i0].distance_to(pts[i1])
		i0 = i1
	return {"pts": gp, "y": gy, "f": gf, "s": gs, "demi": maxf(larg, 3.0) * 0.5, "imp": imp}


static func _droit(pts: PackedVector2Array, ys: PackedFloat32Array, f: PackedFloat32Array, a: int, b: int) -> bool:
	var l: float = maxf(pts[a].distance_to(pts[b]), 0.01)
	for i in range(a + 1, b):
		var t: float = pts[a].distance_to(pts[i]) / l
		if pts[i].distance_squared_to(pts[a].lerp(pts[b], t)) > 0.0064 or absf(ys[i] - lerpf(ys[a], ys[b], t)) > 0.04 or absf(f[i] - lerpf(f[a], f[b], t)) > 0.05:
			return false
	return true


## Direction de la route en un point (moyenne des deux tronçons).
func _tangente(ch: Dictionary, i: int) -> Vector2:
	var p: PackedVector2Array = ch["pts"]
	var a: Vector2 = (p[i] - p[i - 1]).normalized() if i > 0 else Vector2.ZERO
	var b: Vector2 = (p[i + 1] - p[i]).normalized() if i < p.size() - 1 else Vector2.ZERO
	var t: Vector2 = (a + b).normalized()
	return t if t != Vector2.ZERO else (a if a != Vector2.ZERO else Vector2.RIGHT)


## Points où il faut lire le sol pour ce carré : clé (chaîne << 20 | point) → [à gauche, à droite], au pied des bourrelets.
func points_a_lire(k: Vector2i) -> Dictionary:
	var out: Dictionary = {}
	var vus: Dictionary = {}
	for e in carres.get(k, []):
		var liste: Array = [e]
		var p: PackedVector2Array = chaines[e[0]]["pts"]
		var kc: Vector2i = Vector2i(((p[e[1]] + p[e[1] + 1]) * 0.5 / CASE).floor())
		if not vus.has(kc):
			vus[kc] = true
			for dx in range(-1, 2):
				for dz in range(-1, 2):
					for cle in _cases.get(kc + Vector2i(dx, dz), []):
						liste.append([int(cle) >> 20, int(cle) & 0xFFFFF])
		for q in liste:
			for i in [int(q[1]), int(q[1]) + 1]:
				var cp: int = (int(q[0]) << 20) | i
				if out.has(cp):
					continue
				var ch: Dictionary = chaines[q[0]]
				var t: Vector2 = _tangente(ch, i)
				var o: Vector2 = Vector2(-t.y, t.x) * (float(ch["demi"]) + TALUS)
				out[cp] = [(ch["pts"] as PackedVector2Array)[i] - o, (ch["pts"] as PackedVector2Array)[i] + o]
	return out


## Profil en un point : [hauteur de la chaussée, sol à gauche, sol à droite]. Sur un dévers, la chaussée monte (1 m au plus)
## pour que l'amont ne la recouvre pas.
func _profil(sols: Dictionary, c: int, i: int) -> Vector3:
	var ch: Dictionary = chaines[c]
	var y: float = (ch["y"] as PackedFloat32Array)[i]
	var g: Array = sols.get((c << 20) | i, [])
	if g.is_empty():
		return Vector3(y + HAUT, y, y)
	var demi: float = ch["demi"]
	var t: float = demi / (demi + TALUS)
	return Vector3(maxf(y, minf(maxf(lerpf(y, g[0], t), lerpf(y, g[1], t)), y + 1.0)) + HAUT, g[0], g[1])


## (fil de travail) Tableaux d'un carré, comme DecorPC._cuire. `sols` : ce que points_a_lire demandait, lu sur le fil principal.
func calculer(k: Vector2i, sols: Dictionary, boite: Array) -> void:
	var m: Dictionary = {"v": PackedVector3Array(), "n": PackedVector3Array(), "u": PackedVector2Array(), "w": PackedVector2Array(), "c": PackedColorArray(),
		"i": PackedInt32Array()}
	var liste: Array = carres.get(k, [])
	var a: int = 0
	while a < liste.size():
		var b: int = a
		while b + 1 < liste.size() and liste[b + 1][0] == liste[b][0] and int(liste[b + 1][1]) == int(liste[b][1]) + 1:
			b += 1
		_ruban(m, sols, int(liste[a][0]), int(liste[a][1]), int(liste[b][1]))
		a = b + 1
	var centre: Vector3 = Vector3((float(k.x) + 0.5) * cote, 0.0, (float(k.y) + 0.5) * cote)
	var vs: PackedVector3Array = m["v"]
	if vs.is_empty() or (m["i"] as PackedInt32Array).is_empty():
		boite[0] = [centre, []]
		return
	centre.y = vs[0].y
	for i in range(vs.size()):
		vs[i] -= centre
	var arr: Array = []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = vs
	arr[Mesh.ARRAY_NORMAL] = m["n"]
	arr[Mesh.ARRAY_TEX_UV] = m["u"]
	arr[Mesh.ARRAY_TEX_UV2] = m["w"]
	arr[Mesh.ARRAY_COLOR] = m["c"]
	arr[Mesh.ARRAY_INDEX] = m["i"]
	boite[0] = [centre, [["route", arr]]]


## Tronçons voisins de i qui peuvent toucher sa chaussée ou son bourrelet.
func _voisins(sols: Dictionary, c: int, i: int) -> Array:
	var ch: Dictionary = chaines[c]
	var pa: Vector2 = (ch["pts"] as PackedVector2Array)[i]
	var pb: Vector2 = (ch["pts"] as PackedVector2Array)[i + 1]
	var sa: float = (ch["s"] as PackedFloat32Array)[i]
	var y: float = _profil(sols, c, i).x
	var vus: Dictionary = {}
	var out: Array = []
	for q in [pa, pb]:
		var kc: Vector2i = Vector2i((q / CASE).floor())
		for dx in range(-1, 2):
			for dz in range(-1, 2):
				for cle in _cases.get(kc + Vector2i(dx, dz), []):
					if vus.has(cle):
						continue
					vus[cle] = true
					var c2: int = int(cle) >> 20
					var i2: int = int(cle) & 0xFFFFF
					var o: Dictionary = chaines[c2]
					var id: int = c2 * 2
					if c2 == c:
						if absf((o["s"] as PackedFloat32Array)[i2] - sa) < 24.0:
							continue
						id += 1                        # (l'autre branche d'une épingle)
					var qa: Vector2 = (o["pts"] as PackedVector2Array)[i2]
					var qb: Vector2 = (o["pts"] as PackedVector2Array)[i2 + 1]
					var r: PackedVector2Array = Geometry2D.get_closest_points_between_segments(pa, pb, qa, qb)
					if r[0].distance_to(r[1]) > float(ch["demi"]) + float(o["demi"]) + TALUS * 2.0 + 1.0:
						continue
					var ya: float = _profil(sols, c2, i2).x
					var yb: float = _profil(sols, c2, i2 + 1).x
					if minf(absf(ya - y), absf(yb - y)) > ECART_NIVEAU + 1.0:
						continue
					out.append([id, qa, qb, float(o["demi"]), ya, yb, (o["f"] as PackedFloat32Array)[i2], (o["f"] as PackedFloat32Array)[i2 + 1]])
	return out


## Portes qui donnent sur ce tronçon.
func _portes(pa: Vector2, pb: Vector2, demi: float) -> Array:
	var out: Array = []
	var kc: Vector2i = Vector2i(((pa + pb) * 0.5 / CASE).floor())
	for dx in range(-1, 2):
		for dz in range(-1, 2):
			for e in _entrees.get(kc + Vector2i(dx, dz), []):
				var p: Vector2 = Geometry2D.get_closest_point_to_segment(e[0], pa, pb)
				var d: float = p.distance_to(e[0])
				if d > demi and d < demi + 11.0 and (p - (e[0] as Vector2)).dot(e[1]) > 0.75 * d:
					out.append(e)
	return out


## Ensemble des chaussées vu d'un point : [éloignement du bord (négatif dessus), hauteur, chaussée dessinée, éloignement du bord des
## AUTRES chaussées]. `propres` : tronçons de la même route, déjà au format des voisins, sous l'identifiant `moi`.
static func _champ(q: Vector2, y0: float, moi: int, propres: Array, voisins: Array) -> Array:
	var par: Dictionary = {}                   # identifiant → [éloignement, direction, hauteur, dessinée]
	for l in [propres, voisins]:
		for t in l:
			var p: Vector2 = Geometry2D.get_closest_point_to_segment(q, t[1], t[2])
			var d: float = q.distance_to(p) - float(t[3])
			if par.has(t[0]) and float(par[t[0]][0]) <= d:
				continue
			var lg: float = (t[1] as Vector2).distance_to(t[2])
			var u: float = (t[1] as Vector2).distance_to(p) / maxf(lg, 0.01)
			var y: float = lerpf(t[4], t[5], u)
			if int(t[0]) != moi and absf(y - y0) > ECART_NIVEAU:
				continue
			par[t[0]] = [d, (q - p).normalized(), y, lerpf(t[6], t[7], u)]
	var v: Array = par.values()
	v.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0] or (a[0] == b[0] and a[2] < b[2]))
	var dm: float = v[0][0]
	var gr: Vector2 = v[0][1]
	var autres: float = INF
	for id in par:
		if int(id) != moi:
			autres = minf(autres, par[id][0])
	var sp: float = 0.0
	var sy: float = 0.0
	var sf: float = 0.0
	for j in range(v.size()):
		var dj: float = v[j][0]
		var w: float = maxf(0.0, 1.0 - (dj - float(v[0][0])) / 4.0)
		w *= w
		sp += w
		sy += w * float(v[j][2])
		sf += w * float(v[j][3])
		if j > 0:
			# deux bords de directions différentes : coin arrondi ; deux chaussées dans le prolongement l'une de l'autre : rien
			var kr: float = COINS * clampf(1.0 - gr.dot(v[j][1]), 0.0, 1.0)
			if kr > 0.01:
				var h: float = maxf(kr - absf(dm - dj), 0.0) / kr
				dm = minf(dm, dj) - h * h * kr * 0.25
	return [dm, sy / sp, sf / sp, autres]


## Un rang de sommets en travers : [position, éloignement du bord, écart à l'axe, carrefour, hauteur du bourrelet, à dessiner ?].
func _rang(m: Dictionary, q: Vector2, t: Vector2, pr: Vector3, f: float, s: float, ch: Dictionary, moi: int, propres: Array, voisins: Array, portes: Array, fin: bool) -> Array:
	var demi: float = ch["demi"]
	var imp: int = ch["imp"]
	var o: Vector2 = Vector2(-t.y, t.x)
	var out: Array = []
	var haut: float = (0.62 if imp <= 3 else 0.5) * (0.78 + 0.30 * sin(s * 0.21 + float(moi)) + 0.12 * sin(s * 0.73))
	for j in range(9):
		var u: float = -demi + float(TRAVERS[j]) if j < 4 else (0.0 if j == 4 else demi - float(TRAVERS[8 - j]))
		var p: Vector2 = q + o * u
		var d: float = absf(u) - demi
		var y: float = pr.x
		var g: float = f
		var loin: float = INF
		if fin:
			var r: Array = _champ(p, pr.x, moi, propres, voisins)
			d = r[0]
			y = r[1]
			g = r[2]
			loin = r[3]
		var sol: float = lerpf(pr.x - HAUT, pr.y if u < 0.0 else pr.z, clampf(absf(u) / (demi + TALUS), 0.0, 1.0))
		var hb: float = haut * g
		for e in portes:
			var ep: Vector2 = p - (e[0] as Vector2)
			if ep.dot(e[1]) > 0.0:
				hb *= smoothstep(1.2, 2.6, absf(ep.dot(Vector2(-(e[1] as Vector2).y, (e[1] as Vector2).x))))
		var h: float = lerpf(y, sol, smoothstep(0.5, TALUS, d)) + hb * smoothstep(-0.1, 1.0, d) * (1.0 - smoothstep(1.15, TALUS, d))
		h += 0.05 * smoothstep(0.0, demi, -d) - 0.3 * smoothstep(1.7, TALUS, d) - 0.6 * (1.0 - g)
		out.append([Vector3(p.x, h, p.y), d, u, 0.0 if loin == INF else clampf(1.0 - loin / 3.0, 0.0, 1.0), g, d if loin == INF else loin])
	return out


## Tronçons a..b d'une route : un ruban de rangs, serrés là où d'autres routes, une porte ou un virage le demandent.
func _ruban(m: Dictionary, sols: Dictionary, c: int, a: int, b: int) -> void:
	var ch: Dictionary = chaines[c]
	var pts: PackedVector2Array = ch["pts"]
	var ss: PackedFloat32Array = ch["s"]
	var ff: PackedFloat32Array = ch["f"]
	var demi: float = ch["demi"]
	var moi: int = c * 2
	var n: int = pts.size()
	var rangs: Array = []
	var bouts: Array = []                      # (rang, abscisse) pour la matière
	for i in range(a, b + 1):
		var vo: Array = _voisins(sols, c, i)
		var po: Array = _portes(pts[i], pts[i + 1], demi)
		var ta: Vector2 = _tangente(ch, i)
		var tb: Vector2 = _tangente(ch, i + 1)
		var dir: Vector2 = (pts[i + 1] - pts[i]).normalized()
		var fin: bool = not vo.is_empty() or not po.is_empty() or i == 0 or i == n - 2 or ta.dot(dir) < 0.985 or tb.dot(dir) < 0.985
		var pa: Vector3 = _profil(sols, c, i)
		var pb: Vector3 = _profil(sols, c, i + 1)
		var propres: Array = []
		if fin:
			for i2 in range(maxi(i - 5, 0), mini(i + 6, n - 1)):
				if absf(ss[i2] - ss[i]) < 20.0:
					propres.append([moi, pts[i2], pts[i2 + 1], demi, _profil(sols, c, i2).x, _profil(sols, c, i2 + 1).x, ff[i2], ff[i2 + 1]])
		var lg: float = pts[i].distance_to(pts[i + 1])
		var nb: int = maxi(1, int(ceil(lg / PAS_FIN))) if fin else 1
		if i == 0 and i == a:
			for x in [demi + TALUS, (demi + TALUS) * 0.62, (demi + TALUS) * 0.3]:      # bout arrondi
				rangs.append(_rang(m, pts[0] - dir * x, dir, pa, ff[0], -x, ch, moi, propres, vo, po, true))
				bouts.append(-x)
		for j in range(0 if rangs.is_empty() or i == a else 1, nb + 1):
			var u: float = float(j) / float(nb)
			rangs.append(_rang(m, pts[i].lerp(pts[i + 1], u), ta.slerp(tb, u) if fin else (ta if j == 0 else tb), pa.lerp(pb, u),
				lerpf(ff[i], ff[i + 1], u), lerpf(ss[i], ss[i + 1], u), ch, moi, propres, vo, po, fin))
			bouts.append(lerpf(ss[i], ss[i + 1], u))
		if i == n - 2:
			for x in [(demi + TALUS) * 0.3, (demi + TALUS) * 0.62, demi + TALUS]:
				rangs.append(_rang(m, pts[n - 1] + dir * x, dir, pb, ff[n - 1], ss[n - 1] + x, ch, moi, propres, vo, po, true))
				bouts.append(ss[n - 1] + x)
	var v: PackedVector3Array = m["v"]
	var nn: PackedVector3Array = m["n"]
	var uu: PackedVector2Array = m["u"]
	var ww: PackedVector2Array = m["w"]
	var co: PackedColorArray = m["c"]
	var idx: PackedInt32Array = m["i"]
	var base: int = v.size()
	var nr: int = rangs.size()
	for r in range(nr):
		for j in range(9):
			var e: Array = rangs[r][j]
			var du: Vector3 = (rangs[r][mini(j + 1, 8)][0] as Vector3) - (rangs[r][maxi(j - 1, 0)][0] as Vector3)
			var ds: Vector3 = (rangs[mini(r + 1, nr - 1)][j][0] as Vector3) - (rangs[maxi(r - 1, 0)][j][0] as Vector3)
			var no: Vector3 = du.cross(ds).normalized()
			if no.y < 0.0:
				no = -no
			v.append(e[0])
			nn.append(no if no != Vector3.ZERO else Vector3.UP)
			uu.append(Vector2(e[2], e[1]))
			ww.append(Vector2(bouts[r], demi))
			co.append(Color(e[3], e[4], float(ch["imp"]) / 8.0, 1.0))
	for r in range(nr - 1):
		for j in range(8):
			var q: Array = [rangs[r][j], rangs[r][j + 1], rangs[r + 1][j + 1], rangs[r + 1][j]]
			var garde: bool = false
			var visible: bool = false
			for e in q:
				# (sous une autre chaussée plus proche : c'est elle qui dessine)
				garde = garde or absf(float(e[2])) - demi <= float(e[5]) + 0.7
				visible = visible or float(e[4]) > 0.02
			if not garde or not visible:
				continue
			var i0: int = base + r * 9 + j
			var i1: int = i0 + 1
			var i2: int = i0 + 10
			var i3: int = i0 + 9
			for tr in [[i0, i1, i2], [i0, i2, i3]]:
				# (face avant de Godot : sens horaire, vue du ciel)
				if (v[tr[1]] - v[tr[0]]).cross(v[tr[2]] - v[tr[0]]).y > 0.0:
					idx.append_array(PackedInt32Array([tr[0], tr[2], tr[1]]))
				else:
					idx.append_array(PackedInt32Array([tr[0], tr[1], tr[2]]))
	for e in [["v", v], ["n", nn], ["u", uu], ["w", ww], ["c", co], ["i", idx]]:
		m[e[0]] = e[1]


## Chaussée : UV écart à l'axe et éloignement du bord (m) ; UV2 abscisse et demi-largeur (m) ; COLOR carrefour, dessinée, importance / 8.
## Placé après la neige du terrain, dont il reçoit la couleur `c` déjà éclairée.
const _CHAUSSEE: String = """
	{
		float imp = floor(COLOR.b * 8.0 + 0.5);
		float d = UV.y;
		vec3 n = normalize(nw);
		float jour = 0.36 + 0.74 * max(dot(n, normalize(soleil)), 0.0);
		vec2 q = mod(pw.xz, 1024.0);
		// (finesse d'après l'éloignement : les dérivées changent d'un triangle à l'autre et dessinaient des facettes)
		float px = distance(pw, CAMERA_POSITION_WORLD) * 0.006;
		float net = 1.0 - smoothstep(0.15, 1.2, px);
		float gros = bruit(q * 0.13);
		float moyen = bruit(q * 0.9 + 7.0);
		float petit = mix(0.5, bruit(q * 5.0), net);
		// neige du bord : jamais la photo d'été, même en fond de vallée
		// (mottes de la lame, visibles de près)
		float mottes = net * (0.6 * bruit(q * 2.6) + 0.4 * bruit(q * 9.0) - 0.5) * smoothstep(2.3, 0.9, d);
		vec3 neige_b = vec3(0.74, 0.79, 0.88) * (0.92 + 0.10 * moyen) * jour;
		float blanc_ici = dot(c, vec3(0.333)) / max(jour, 0.05);
		c = mix(c, neige_b, (1.0 - smoothstep(0.55, 0.72, blanc_ici)) * smoothstep(2.5, 1.4, d));
		// neige sale au pied du bourrelet, projetée par la lame
		c *= (1.0 + 0.26 * mottes) * mix(1.0, 0.86 + 0.10 * petit, smoothstep(1.3, 0.1, d));
		// enrobé gris usé, sel et sable
		vec3 enrobe = vec3(0.225, 0.225, 0.23) * (0.84 + 0.20 * gros + 0.16 * petit);
		enrobe = mix(enrobe, vec3(0.38, 0.38, 0.39), 0.35 * smoothstep(0.45, 0.8, moyen));
		// neige tassée : partout sur une desserte, au milieu et sur les bords d'une grande route
		float voies = UV2.y > 2.4 ? abs(abs(UV.x) - UV2.y * 0.5) : abs(UV.x);
		float roues = 1.0 - smoothstep(0.22, 0.62, abs(voies - 0.78));
		roues = mix(roues, 0.45, COLOR.r);
		roues = mix(roues, 0.42, smoothstep(0.35, 1.6, px));
		float tassee = imp <= 2.0 ? 0.22 : imp <= 3.0 ? 0.36 : imp <= 4.0 ? 0.56 : 0.70;
		tassee += 0.42 * (gros - 0.5) + 0.34 * (moyen - 0.5) + 0.20 * (petit - 0.5) - roues * (imp <= 4.0 ? 0.55 : 0.46);
		tassee = max(tassee + 0.10, smoothstep(-0.75, 0.0, d + 0.35 * (moyen - 0.5)));
		float couvert = max(smoothstep(0.22, 0.62, tassee), 1.0 - smoothstep(0.25, 0.9, COLOR.g));
		vec3 piste_b = vec3(0.70, 0.74, 0.81) * (0.84 + 0.14 * petit + 0.08 * moyen);
		piste_b *= 1.0 - 0.13 * roues;
		vec3 dessus = mix(enrobe, piste_b, couvert) * jour;
		c = mix(dessus, c, smoothstep(-0.10, 0.22, d + 0.25 * (petit - 0.5)));
	}
"""


const _SINUS: String = "\treturn fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);\n"
const _ENTIER: String = """	uvec2 e = uvec2(ivec2(p));
	uint h = (e.x * 1597334673u) ^ (e.y * 3812015801u);
	h = (h ^ (h >> 15u)) * 2246822519u;
	h ^= h >> 13u;
	return float(h & 16777215u) / 16777216.0;
"""


## Nuanceur : celui du terrain, sans ses découpes, avec la chaussée posée sur sa neige.
static func code(terrain: String) -> String:
	var s: String = terrain
	var a: int = s.find("\t// volumes percés")
	var b: int = s.find("\tvec3 c = texture(ortho, UV).rgb;")
	if a < 0 or b < a:
		return ""
	s = s.substr(0, a) + s.substr(b)
	# (l'entête reste celle du terrain, mot pour mot : ReliefBuilder._shader_ombres s'y accroche)
	s = s.replace("uniform float gamma = 1.0;", "uniform float gamma = 1.0;\nuniform vec4 bloc = vec4(0.0, 0.0, 1.0, 1.0);\nvarying vec2 uvb;")
	s = s.replace("\tnw = (MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz;\n", """	nw = (MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz;
	uvb = (pw.xz - bloc.xy) / (bloc.zw - bloc.xy);
	// un peu ramenée vers l'œil au loin : la maille du relief affiché y est plus grosse que celle de la route
	vec3 vers = CAMERA_POSITION_WORLD - pw;
	float dv = length(vers);
	VERTEX += vers / max(dv, 0.01) * min(max(dv - 60.0, 0.0) * 0.006, 6.0);
""")
	s = s.replace("texture(ortho, UV).rgb", "texture(ortho, uvb).rgb").replace("en_hiver(c, UV, ", "en_hiver(c, uvb, ")
	# (sinus de grands nombres : sur la carte graphique, deux cases voisines du bruit ne se raccordaient plus, d'où des cassures droites)
	s = s.replace(_SINUS, _ENTIER)
	return s.replace("\t// lampes du décor : ajoutées", _CHAUSSEE + "\t// lampes du décor : ajoutées")
