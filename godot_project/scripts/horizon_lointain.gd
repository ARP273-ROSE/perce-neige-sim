class_name HorizonLointain
extends MeshInstance3D
## Horizon lointain (point 42 : « le mont Blanc au loin ») : relief réel de 22 à ~75 km (tools_horizon.py →
## data/horizon/horizon.bin), dessiné HORS de l'anneau du relief lointain (44 × 44 km autour du bloc détaillé) :
## mont Blanc à ~42 km au nord, Grand Paradis, Vanoise, Écrins. Couleurs d'hiver cuites dans les sommets (neige,
## rochers des pentes raides, forêts des fonds de vallée) avec la lumière du soleil haut ; matière non éclairée,
## le brouillard du ciel la voile avec la distance. Un seul maillage, ~150 000 triangles.

const FICHIER: String = "res://data/station/horizon.bin"
## Anneau du relief lointain (tools_relief_lointain.py) : centre et demi-côté.
const CX: float = -470.0
const CZ: float = 1210.0
const DEMI: float = 22000.0
const LUM: Vector3 = Vector3(0.45, 0.75, 0.48)


static func disponible() -> bool:
	return FileAccess.file_exists(DonneesStation.chemin("horizon.bin", FICHIER))


func construire() -> void:
	var f: FileAccess = FileAccess.open(DonneesStation.chemin("horizon.bin", FICHIER), FileAccess.READ)
	if f == null:
		return
	var tete: PackedByteArray = f.get_buffer(24)
	if tete.slice(0, 4).get_string_from_ascii() != "PNHZ":
		return
	var nx: int = tete.decode_u32(4)
	var nz: int = tete.decode_u32(8)
	var x0: float = tete.decode_float(12)
	var z0: float = tete.decode_float(16)
	var pas: float = tete.decode_float(20)
	var brut: PackedByteArray = f.get_buffer(nx * nz * 2)
	var h: PackedFloat32Array = PackedFloat32Array()
	h.resize(nx * nz)
	for i in range(nx * nz):
		h[i] = float(brut.decode_u16(2 * i)) / 8.0
	var P := func(i: int, j: int) -> Vector3:
		var x: float = x0 + float(i) * pas
		var z: float = z0 + float(j) * pas
		var y: float = h[j * nx + i]
		# (sous l'anneau existant, en lisière : un peu plus bas, il le recouvre sans se battre avec lui)
		if absf(x - CX) < DEMI + 600.0 and absf(z - CZ) < DEMI + 600.0:
			y -= 25.0
		return Vector3(x, y, z)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var lum: Vector3 = LUM.normalized()
	for j in range(nz - 1):
		# (en tranches de rangées : ~90 000 mailles, sans figer l'image)
		if j % 6 == 0:
			await get_tree().process_frame
		for i in range(nx - 1):
			var xc: float = x0 + (float(i) + 0.5) * pas
			var zc: float = z0 + (float(j) + 0.5) * pas
			if absf(xc - CX) < DEMI - 300.0 and absf(zc - CZ) < DEMI - 300.0:
				continue
			var a: Vector3 = P.call(i, j)
			var b: Vector3 = P.call(i + 1, j)
			var c: Vector3 = P.call(i + 1, j + 1)
			var d: Vector3 = P.call(i, j + 1)
			for tri in [[a, d, c], [a, c, b]]:
				var n: Vector3 = ((tri[1] as Vector3) - (tri[0] as Vector3)).cross((tri[2] as Vector3) - (tri[0] as Vector3)).normalized()
				if n.y < 0.0:
					n = -n
				var col: Color = _couleur(tri, n)
				var l: float = 0.62 + 0.38 * maxf(n.dot(lum), 0.0)
				# brume cuite selon la distance au domaine (le brouillard du ciel, qui ferme l'horizon vers 20 km, ne
				# s'applique pas ici : on verrait sinon un mur blanc à la place du mont Blanc)
				var dist: float = Vector2(xc - CX, zc - CZ).length()
				var brume: float = clampf((dist - 18000.0) / 90000.0, 0.0, 0.55)
				var c2: Color = Color(col.r * l, col.g * l, col.b * l).lerp(Color(0.78, 0.84, 0.92), brume)
				st.set_color(c2)
				for v in tri:
					st.set_normal(n)
					st.add_vertex(v)
	mesh = st.commit()
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.disable_fog = true
	material_override = m
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	extra_cull_margin = 1000.0
	print("[Horizon] %d × %d, mont Blanc et horizon jusqu'à %.0f km" % [nx, nz, maxf(absf(x0), absf(z0)) / 1000.0])


## Hiver : neige partout sauf les rochers des pentes raides et les forêts des fonds de vallée.
static func _couleur(tri: Array, n: Vector3) -> Color:
	var y: float = ((tri[0] as Vector3).y + (tri[1] as Vector3).y + (tri[2] as Vector3).y) / 3.0
	var pente: float = rad_to_deg(acos(clampf(n.y, -1.0, 1.0)))
	var neige := Color(0.93, 0.95, 0.98)
	var roche := Color(0.42, 0.41, 0.42)
	var foret := Color(0.30, 0.34, 0.31)
	var c: Color = neige
	if pente > 38.0:
		c = neige.lerp(roche, clampf((pente - 38.0) / 12.0, 0.0, 1.0))
	if y < 1800.0 and pente < 35.0:
		c = c.lerp(foret, clampf((1800.0 - y) / 500.0, 0.0, 0.65))
	return c
