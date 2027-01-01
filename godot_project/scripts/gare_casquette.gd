extends RefCounted
## Couronnement d'une gare de 1974 dont la halle et le garage ne font qu'un bâtiment (détail « casquette » de la halle aval,
## GareFunitel) : un seul toit bas à quatre pans, un bandeau de lames grises tout autour, en forte saillie côté ligne, qui
## redescend aux deux bouts de la façade en joues inclinées ; sous la saillie, grandes baies à croisillons blancs, linteau de
## béton au pied du passage des cabines et fenêtres de l'étage du bas. D'après photos et vidéo de la façade (hors dépôt) ;
## proportions relevées sur l'image, largeur de la voie pour échelle ; profondeurs ESTIMÉES.
## Décor seul : rien ici n'est à portée de marche, et le bandeau passe au-dessus des pinces.
## Repère de l'enveloppe : z vers le fond, x à droite quand on regarde depuis la gare vers la ligne.

const SAILLIE: float = 1.7            # bandeau devant la façade
const AUTOUR: float = 0.55            # et sur les trois autres côtés
const E: float = 0.14
const LARG_JOUE: float = 1.15
const EVASE: float = 1.7              # la joue s'écarte d'autant vers le bas
const Y_JOUE: float = -0.55           # bas de la joue : on passe dessous
const LAME: float = 0.55
const FLECHE: float = 1.25            # faîte au-dessus de la rive


## d : « y » bas du bandeau, « h » sa hauteur, « m » sa matière.
static func construire(n: Node3D, d: Dictionary, c: Dictionary, f: Dictionary) -> void:
	var xa: float = -float(c["W"]) - 0.2
	var xb: float = float(c["W"]) + 0.2
	var y0: float = float(d["y"])
	var y1: float = y0 + float(d["h"])
	var m: String = d.get("m", "bois_grise")
	var za: float = float(c["z0"]) - 0.5 - SAILLIE
	var zb: float = float(c["zs"]) + AUTOUR
	for a in f.get("ailes", []):
		xa = minf(xa, float(a["x"]) - float(a["l"]) * 0.5 - 0.7)
		xb = maxf(xb, float(a["x"]) + float(a["l"]) * 0.5)
		zb = maxf(zb, float(a["z"]) + float(a["p"]) * 0.5 + 0.65 + AUTOUR)
	var coins: Array = [Vector2(xa, za), Vector2(xb, za), Vector2(xb, zb), Vector2(xa, zb)]
	for k in 4:
		_lames(n, coins[k], coins[(k + 1) % 4], y0, y1, m)
	# sous-face de la saillie, et joues aux deux bouts de la façade
	RemonteeKit.boite_en(n, Vector3(xb - xa - 0.2, 0.08, SAILLIE + 0.3), Vector3((xa + xb) * 0.5, y0 + 0.10, za + (SAILLIE + 0.3) * 0.5), m)
	for s in [-1.0, 1.0]:
		var x: float = xa if s < 0.0 else xb
		var bas: float = x + s * EVASE
		GareFunitel._prisme(n, PackedVector2Array([Vector2(x + s * 0.03, y0 + 0.02), Vector2(x - s * LARG_JOUE, y0 + 0.02),
			Vector2(bas - s * LARG_JOUE * 0.8, Y_JOUE), Vector2(bas, Y_JOUE)]), za + 0.02, float(c["z0"]) + 0.25, m)
		for k in 3:
			var t: float = 0.2 + 0.3 * k
			RemonteeKit.poutre(n, Vector3(x - s * LARG_JOUE * t, y0, za), Vector3(bas - s * LARG_JOUE * 0.8 * t, Y_JOUE + 0.03, za), 0.05, 0.06, m, Vector3.FORWARD)
	_toit(n, coins, y1, String(f.get("toit", "toit_bardeaux")))
	for a in f.get("ailes", []):
		if a.has("garage"):
			_baies(n, a, c)
	_bas(n, c)


static func _lames(n: Node3D, a: Vector2, b: Vector2, y0: float, y1: float, m: String) -> void:
	var l: float = a.distance_to(b)
	var u: Vector3 = Vector3(b.x - a.x, 0, b.y - a.y) / l
	var o: Vector3 = Vector3(u.z, 0, -u.x)
	var mil: Vector3 = Vector3((a.x + b.x) * 0.5, (y0 + y1) * 0.5, (a.y + b.y) * 0.5)
	RemonteeKit.boite(n, Vector3(l + E, y1 - y0, E), Transform3D(Basis(u, Vector3.UP, u.cross(Vector3.UP)), mil), m)
	var k: int = int(l / LAME)
	for i in range(k + 1):
		RemonteeKit.boite(n, Vector3(0.09, y1 - y0 - 0.06, 0.05), Transform3D(Basis(u, Vector3.UP, u.cross(Vector3.UP)),
			Vector3(a.x, mil.y, a.y) + u * (l * float(i) / k) + o * (E * 0.5 + 0.02)), m)


## Toit à quatre pans : rive sombre qui dépasse, puis la neige, en retrait.
static func _toit(n: Node3D, coins: Array, y: float, m: String) -> void:
	for q in [[m, 0.16, y, FLECHE], ["neige_damee", -0.45, y + 0.16, FLECHE]]:
		var g: float = q[1]
		var xa: float = (coins[0] as Vector2).x - g
		var za: float = (coins[0] as Vector2).y - g
		var xb: float = (coins[2] as Vector2).x + g
		var zb: float = (coins[2] as Vector2).y + g
		var r: float = minf(xb - xa, zb - za) * 0.36
		var b: float = float(q[2])
		var h: float = b + 0.14
		var bas: Array = [Vector3(xa, h, za), Vector3(xb, h, za), Vector3(xb, h, zb), Vector3(xa, h, zb)]
		var haut: Array = [Vector3(xa + r, h + float(q[3]), za + r), Vector3(xb - r, h + float(q[3]), za + r), Vector3(xb - r, h + float(q[3]), zb - r), Vector3(xa + r, h + float(q[3]), zb - r)]
		var st: SurfaceTool = SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for k in 4:
			var j: int = (k + 1) % 4
			_quad(st, bas[k], bas[j], haut[j], haut[k])
			_quad(st, bas[k] + Vector3(0, b - h, 0), bas[j] + Vector3(0, b - h, 0), bas[j], bas[k])
		_quad(st, haut[0], haut[1], haut[2], haut[3])
		if g > 0.0:
			_quad(st, bas[3] + Vector3(0, b - h, 0), bas[2] + Vector3(0, b - h, 0), bas[1] + Vector3(0, b - h, 0), bas[0] + Vector3(0, b - h, 0))
		st.set_material(RemonteeKit.mat(String(q[0])))
		var mi: MeshInstance3D = MeshInstance3D.new()
		mi.mesh = st.commit()
		n.add_child(mi)


static func _quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3) -> void:
	# (coins donnés de gauche à droite puis en remontant, vus de dehors : face avant dans le sens des aiguilles d'une montre)
	var o: Vector3 = (c - a).cross(b - a).normalized() * -1.0
	for v in [a, b, c, a, c, d]:
		st.set_normal(o)
		st.set_uv(Vector2(v.x, v.z + v.y))
		st.add_vertex(v)


## Croisillons des grandes baies du garage, devant et derrière ; derrière, un panneau de crépi les coupe en deux (photo).
static func _baies(n: Node3D, a: Dictionary, _c: Dictionary) -> void:
	var y: float = float(a.get("y", 0.0))
	var e: float = 0.0
	var v: Dictionary = {}
	for b in a["murs"]:
		if String(b["m"]) == "vitre":
			v = b
			break
		y += float(b["h"])
		e += float(b.get("dx", 0.0))
	if v.is_empty():
		return
	var hx: float = float(a["l"]) * 0.5
	var hz: float = float(a["p"]) * 0.5
	var cx: float = float(a["x"])
	var dx: float = float(v.get("dx", 0.0))
	var plein: Array = (a["garage"] as Dictionary).get("plein", [0.0, 0.0])
	for s in [-1.0, 1.0]:
		var x1: float = cx + hx - (float(plein[0]) if s < 0.0 else 0.0)
		for t in [0.27, 0.72]:
			var z: float = float(a["z"]) + s * (hz + e + dx * t + 0.08)
			RemonteeKit.boite_en(n, Vector3(x1 - cx + hx, 0.09, 0.10), Vector3((cx - hx + x1) * 0.5, y + float(v["h"]) * t, z), "blanc_plaque")
	# pans de crépi : à l'aplomb du haut de la baie, qui penche vers le dehors
	var zv: float = hz + e + dx + 0.16
	RemonteeKit.boite_en(n, Vector3(3.6, float(v["h"]) + 0.5, 0.75), Vector3(cx - 1.0, y + float(v["h"]) * 0.5 - 0.05, float(a["z"]) + zv - 0.375), "crepi_gris")
	if float(plein[0]) > 0.5:
		var bas: float = float(a.get("y", 0.0))
		RemonteeKit.boite_en(n, Vector3(float(plein[0]) + 0.06, y + float(v["h"]) + 0.1 - bas, 0.75),
			Vector3(cx + hx - float(plein[0]) * 0.5 + 0.03, (y + float(v["h"]) + 0.1 + bas) * 0.5, float(a["z"]) - zv + 0.375), String(a["garage"].get("plein_m", "beton")))


## Pied du passage des cabines : linteau de béton en saillie, et dessous un vitrage à montants blancs.
static func _bas(n: Node3D, c: Dictionary) -> void:
	var w: float = float(c["W"]) - 0.4
	var z: float = float(c["z0"]) - 0.16
	RemonteeKit.boite_en(n, Vector3(2.0 * w, 0.34, 1.0), Vector3(0, -0.49, z - 0.42), "beton")
	RemonteeKit.boite_en(n, Vector3(2.0 * w - 2.2, 1.75, 0.10), Vector3(0, -1.55, z - 0.02), "vitrage_sombre")
	for i in 7:
		RemonteeKit.boite_en(n, Vector3(0.10, 1.75, 0.10), Vector3(lerpf(-w + 1.1, w - 1.1, i / 6.0), -1.55, z - 0.08), "blanc_plaque")
	for y in [-0.70, -2.42]:
		RemonteeKit.boite_en(n, Vector3(2.0 * w - 2.1, 0.10, 0.12), Vector3(0, y, z - 0.08), "blanc_plaque")
