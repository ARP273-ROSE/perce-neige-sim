class_name GareBeton74
extends RefCounted
## Halle en béton brut des années 1970 (réglage « interieur » : « beton_1974 » d'une halle, GareFunitel), à la place des portiques
## d'acier : plafond de béton coffré, grosses nervures en travers qui descendent en courbe sur des poteaux carrés, contre les
## murs. D'après la vidéo d'arrivée et les photos de la gare du haut de la Perdrix ; cotes ESTIMÉES. Repère : l'enveloppe.

const M: String = "beton_banche"


## `np` : travées de l'ancien portique ; les poteaux gardent leurs places (le rail du garage passe entre eux).
static func halle(n: Node3D, W: float, H: float, z0: float, zf: float, np: int) -> void:
	var y: float = H - 0.12
	RemonteeKit.boite_en(n, Vector3(2.0 * W - 0.16, 0.04, zf - z0 - 0.2), Vector3(0, y, (z0 + zf) * 0.5), M)
	for i in range(1, 2 * np):
		var z: float = lerpf(z0, zf, i / (2.0 * np))
		RemonteeKit.boite_en(n, Vector3(2.0 * W - 0.2, 0.40, 0.34), Vector3(0, y - 0.20, z), M)
		if i % 2 == 1:
			continue
		for sx in [-1.0, 1.0]:
			RemonteeKit.boite_en(n, Vector3(0.42, y + 0.6, 0.42), Vector3(sx * (W - 0.29), (y - 0.6) * 0.5, z), M)
			# gousset courbe : quart de rond de 1,7 m, en cinq facettes
			var o: Vector2 = Vector2(W - 0.50 - 1.7, y - 0.40 - 1.7)
			var a: Vector2 = o + Vector2(1.7, 0.0)
			for k in range(1, 6):
				var b: Vector2 = o + Vector2.from_angle(PI * 0.5 * k / 5.0) * 1.7
				_facette(n, sx, a, b, Vector2(W - 0.50, y - 0.40), z)
				a = b


## Prisme mince entre l'arc et le coin : trois points dans le plan de la nervure, 34 cm d'épaisseur.
static func _facette(n: Node3D, sx: float, a: Vector2, b: Vector2, c: Vector2, z: float) -> void:
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var p: Array = []
	for q in [a, b, c]:
		p.append(Vector3(sx * (q as Vector2).x, (q as Vector2).y, 0))
	var e: Vector3 = Vector3(0, 0, 0.17)
	var tris: Array = [[p[0] + e, p[1] + e, p[2] + e], [p[0] - e, p[2] - e, p[1] - e], [p[0] - e, p[1] - e, p[1] + e], [p[0] - e, p[1] + e, p[0] + e]]
	var g: Vector3 = (p[0] + p[1] + p[2]) / 3.0
	for t in tris:
		var nr: Vector3 = ((t[2] as Vector3) - t[0]).cross((t[1] as Vector3) - t[0]).normalized()
		if nr.dot(((t[0] + t[1] + t[2]) as Vector3) / 3.0 - g) < 0.0:
			nr = -nr
			t = [t[0], t[2], t[1]]
		for v in t:
			st.set_normal(nr)
			st.add_vertex(v)
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = RemonteeKit.mat(M)
	mi.position = Vector3(0, 0, z)
	n.add_child(mi)
