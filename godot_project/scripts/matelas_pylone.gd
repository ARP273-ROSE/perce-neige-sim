extends RefCounted
## Matelas de protection au pied d'un pylône (photos prises sur place, 21/12/2026) : housse de section carrée à coins
## ronds, légèrement boudinée, fendue du côté aval et lacée en zigzag par-dessus la fente. Cotes ESTIMÉES sur photos.

const TOURS: int = 5                      # boudins
const LARGE_LACE: float = 0.88            # panneau plat des téléskis à perches débrayables : 2,6 fois le tube (photo)


## Matelas de demi-largeur r et de hauteur h, pied en o (repère du parent), fente vers +Z.
static func poser(parent: Node3D, o: Vector3, r: float, h: float, m: String) -> void:
	_housse(parent, o, r, h, m)


## Téléskis (photos) : un coussin de chaque côté du fût et un derrière, vers l'amont d'où descendent les skieurs ; la face
## aval du fût reste visible, un lacet la croise d'un coussin à l'autre.
static func ouvert(parent: Node3D, o: Vector3, r: float, h: float, m: String) -> void:
	var e: float = 0.12
	for s in [-1.0, 1.0]:
		RemonteeKit.coussin(parent, Vector3(e, h, r * 1.7), Transform3D(Basis.IDENTITY, o + Vector3(s * (r - e * 0.5), h * 0.5, 0)), m, 0.05)
	RemonteeKit.coussin(parent, Vector3(r * 2.0 - e, h, e), Transform3D(Basis.IDENTITY, o + Vector3(0, h * 0.5, -r + e * 0.5)), m, 0.05)
	var n: int = maxi(4, roundi(h / 0.28))
	for k in range(n):
		var s: float = 1.0 if k % 2 == 0 else -1.0
		RemonteeKit.barre(parent, o + Vector3(-s * r * 0.92, h * (k + 0.25) / n, r * 0.87), o + Vector3(s * r * 0.92, h * (k + 0.95) / n, r * 0.87), 0.008, "noir_mat", 4)


## Téléskis à perches débrayables (photos) : panneau plat derrière le tube, côté amont, bien plus large que lui, une oreille à
## chaque coin, tenu par un cordon noir en zigzag passé dans des œillets et croisé sur la face aval du tube. `r` : rayon du tube.
static func lace(parent: Node3D, o: Vector3, r: float, h: float, m: String) -> void:
	var w: float = LARGE_LACE
	var e: float = 0.10
	var zc: float = -r - e * 0.5
	RemonteeKit.coussin(parent, Vector3(w, h, e), Transform3D(Basis.IDENTITY, o + Vector3(0, h * 0.5, zc)), m, 0.04)
	for sx in [-1.0, 1.0]:
		for sy in [-1.0, 1.0]:
			var a: Vector3 = Vector3(sx * 0.80, sy * 0.60, 0.0)
			var b: Basis = Basis(Quaternion(Vector3.UP, a.normalized())) * Basis.from_scale(Vector3(1.0, 1.0, 0.5))
			RemonteeKit.cylindre(parent, 0.055, 0.012, 0.13, Transform3D(b, o + Vector3(sx * (w * 0.5 - 0.005), h * 0.5 + sy * (h * 0.5 - 0.02), zc) + a * 0.04), m, 6)
	var n: int = 5
	var pts: PackedVector3Array = PackedVector3Array()
	var xo: float = w * 0.5 - 0.035
	for k in range(n * 2):
		var s: float = -1.0 if k % 2 == 0 else 1.0
		var y0: float = h * (0.96 - 0.92 * k / (n * 2.0))
		var y1: float = h * (0.96 - 0.92 * (k + 1) / (n * 2.0))
		var q: Vector3 = o + Vector3(s * xo, y0, zc + e * 0.5 + 0.006)
		pts.append(q)
		RemonteeKit.cylindre(parent, 0.018, 0.018, 0.008, Transform3D(Basis(Vector3.RIGHT, PI * 0.5), q), "noir_mat", 8)
		for j in range(5):
			var t: float = -1.0 + j * 0.5            # (demi-tour sur la face aval)
			pts.append(o + Vector3(-s * sin(t * PI * 0.5) * (r + 0.008), lerpf(y0, y1, 0.5 + 0.18 * t), (r + 0.008) * cos(t * PI * 0.5)))
	pts.append(o + Vector3(-xo, h * 0.04, zc + e * 0.5 + 0.006))
	RemonteeKit.tube(parent, pts, 0.007, "noir_mat", 4)


static func _housse(parent: Node3D, o: Vector3, r: float, h: float, m: String) -> void:
	var ang: int = 16
	var niv: int = TOURS * 2 + 1
	var V: PackedVector3Array = PackedVector3Array()
	var N: PackedVector3Array = PackedVector3Array()
	var I: PackedInt32Array = PackedInt32Array()
	for j in range(niv):
		var y: float = h * j / (niv - 1.0)
		var k_r: float = r * (1.0 if j % 2 == 1 else 0.945)
		for k in range(ang + 1):
			var a: float = TAU * k / ang
			var c: Vector2 = Vector2(cos(a), sin(a))
			# superellipse : carré à coins ronds
			var q: float = pow(pow(absf(c.x), 5.0) + pow(absf(c.y), 5.0), -0.2)
			V.append(Vector3(c.x * q * k_r, y, c.y * q * k_r))
			N.append(Vector3(signf(c.x) * pow(absf(c.x), 2.2), 0.35 if j % 2 == 0 and j > 0 else 0.0, signf(c.y) * pow(absf(c.y), 2.2)).normalized())
	for j in range(niv - 1):
		for k in range(ang):
			var i: int = j * (ang + 1) + k
			I.append_array([i, i + 1, i + ang + 1, i + 1, i + ang + 2, i + ang + 1])
	var i0: int = V.size()
	for k in range(ang + 1):
		V.append(V[(niv - 1) * (ang + 1) + k])
		N.append(Vector3.UP)
	V.append(Vector3(0, h + 0.03, 0))
	N.append(Vector3.UP)
	for k in range(ang):
		I.append_array([i0 + k, i0 + k + 1, i0 + ang + 1])
	var arr: Array = []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = V
	arr[Mesh.ARRAY_NORMAL] = N
	arr[Mesh.ARRAY_INDEX] = I
	var am: ArrayMesh = ArrayMesh.new()
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	am.surface_set_material(0, RemonteeKit.mat(m))
	MeshMerge.retenir(am, 0, arr)
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.name = "Matelas"
	mi.mesh = am
	mi.position = o
	parent.add_child(mi)
	# fente sombre et lacet blanc en zigzag
	RemonteeKit.boite_en(parent, Vector3(r * 0.16, h * 0.96, 0.02), o + Vector3(0, h * 0.5, r * 0.985), "noir_mat")
	var n: int = maxi(4, roundi(h / 0.28))
	for k in range(n):
		var s: float = 1.0 if k % 2 == 0 else -1.0
		RemonteeKit.barre(parent, o + Vector3(-s * r * 0.42, h * (k + 0.25) / n, r * 1.015), o + Vector3(s * r * 0.42, h * (k + 1.0) / n, r * 1.015), 0.009, "blanc_plaque", 4)
