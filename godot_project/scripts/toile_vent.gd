## Toiles au vent (27/12/2026) : manches à air des crêtes et banderoles tendues entre deux piquets, animées dans le
## nuanceur par le vent du moment (pn_vent, posé par Meteo) — aucun calcul par image côté script.
##  - Manche à air : tronc de cône de 2,4 m (ouverture 0,6 m, bout 0,3 m) à cinq anneaux orange et blancs, mât de 6 m —
##    cotes ESTIMÉ, d'après les manches d'aérodrome. Elle pend sous le mât par air calme et se tend à l'horizontale vers
##    8 m/s (les manches réglementaires d'aérodrome sont tendues à 15 nœuds, 7,7 m/s) : équilibre entre la traînée,
##    en U², et le poids, tan(chute) = (U0 / U)², U0 = 3,2 m/s (ESTIMÉ, 10° sous l'horizontale à 7,7 m/s).
##  - Banderole : bords tenus par les piquets, milieu gonflé par la composante du vent en travers, flèche en U² jusqu'à
##    12 % de la largeur (toile tendue, ESTIMÉ), et des ondes qui courent d'un piquet à l'autre.
extends RefCounted

const Atlas: GDScript = preload("res://scripts/panneaux_atlas.gd")
const H_MAT: float = 6.0
const L_MANCHE: float = 2.4
const PORTEE_MANCHE: float = 1500.0
const COLONNES: int = 8

static var _mat_toile: ShaderMaterial = null


static func _matiere(code: String) -> ShaderMaterial:
	var m: ShaderMaterial = ShaderMaterial.new()
	m.shader = Shader.new()
	m.shader.code = code
	return m


## Toiles d'une case de terrain, en un maillage.
class Lot extends RefCounted:
	var o: Vector3 = Vector3.INF
	var V: PackedVector3Array = PackedVector3Array()
	var N: PackedVector3Array = PackedVector3Array()
	var U: PackedVector2Array = PackedVector2Array()
	var W: PackedVector2Array = PackedVector2Array()       # souplesse (0 aux piquets, 1 au milieu), sens de la face
	var I: PackedInt32Array = PackedInt32Array()

	## Pan de w × h centré sur b, face +Z à la case c de l'atlas (rectangle r), dos à la case cd (rectangle rd).
	## `moitie` : −1 ou 1, seulement cette moitié du pan (une inscription sur deux cases) ; 0 : le pan entier.
	func pan(b: Transform3D, lot_atlas: GDScript, c: int, r: Rect2, cd: int, rd: Rect2, w: float, h: float, moitie: float = 0.0) -> void:
		if o == Vector3.INF:
			o = b.origin
		for f in [1.0, -1.0]:
			var ca: int = c if f > 0.0 else cd
			var ra: Rect2 = r if f > 0.0 else rd
			var j: int = V.size()
			for k in range(COLONNES + 1):
				var x0: float = float(k) / COLONNES                    # dans le rectangle de l'atlas
				var x: float = x0 if moitie == 0.0 else (x0 + (1.0 if moitie > 0.0 else 0.0)) * 0.5
				for y in [0.0, 1.0]:
					V.append(b * Vector3((x - 0.5) * w, (0.5 - y) * h, 0.004 * f) - o)
					N.append(b.basis.z.normalized() * f)
					U.append(lot_atlas.uv(ca, ra.position.x + ra.size.x * (x0 if f > 0.0 else 1.0 - x0), ra.position.y + ra.size.y * y))
					W.append(Vector2(4.0 * x * (1.0 - x) * w, f * (1.0 + x)))
			for k in range(COLONNES):
				var a: int = j + 2 * k
				I.append_array([a, a + 2, a + 3, a, a + 3, a + 1] if f > 0.0 else [a, a + 3, a + 2, a, a + 1, a + 3])

	func noeud(nom: String, portee: float, mat: Material) -> MeshInstance3D:
		var arr: Array = []
		arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX] = V
		arr[Mesh.ARRAY_NORMAL] = N
		arr[Mesh.ARRAY_TEX_UV] = U
		arr[Mesh.ARRAY_TEX_UV2] = W
		arr[Mesh.ARRAY_INDEX] = I
		var am: ArrayMesh = ArrayMesh.new()
		am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		am.surface_set_material(0, mat)
		var mi: MeshInstance3D = MeshInstance3D.new()
		mi.name = nom
		mi.mesh = am
		mi.position = o
		mi.extra_cull_margin = 0.3
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.visibility_range_end = portee
		return mi


static func matiere_toile() -> ShaderMaterial:
	if _mat_toile == null:
		_mat_toile = _matiere(_SHADER_TOILE)
	return _mat_toile


## Reprend l'atlas des panneaux une fois dessiné (il l'est au premier usage, quelques images après) : vrai quand c'est fait.
static func suivre_atlas() -> bool:
	if _mat_toile == null:
		return false
	var m: StandardMaterial3D = Atlas.matiere()
	if m.albedo_texture == null:
		return false
	_mat_toile.set_shader_parameter("atlas", m.albedo_texture)
	return true


## Manches à air aux pieds donnés : un nœud, deux MultiMesh (mâts, manches).
static func manches(pieds: PackedVector3Array) -> Node3D:
	var g: Node3D = Node3D.new()
	g.name = "ManchesAAir"
	var centre: Vector3 = Vector3.ZERO
	for p in pieds:
		centre += p / pieds.size()
	g.position = centre
	var mat_mat: StandardMaterial3D = StandardMaterial3D.new()
	mat_mat.albedo_color = Color(0.62, 0.64, 0.66)
	mat_mat.roughness = 0.6
	mat_mat.metallic = 0.3
	for k in range(2):
		var mm: MultiMesh = MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = _maillage_mat() if k == 0 else _maillage_manche()
		(mm.mesh as ArrayMesh).surface_set_material(0, mat_mat if k == 0 else _matiere(_SHADER_MANCHE))
		mm.instance_count = pieds.size()
		for i in range(pieds.size()):
			mm.set_instance_transform(i, Transform3D(Basis.IDENTITY, pieds[i] - centre))
		var mi: MultiMeshInstance3D = MultiMeshInstance3D.new()
		mi.name = "Mats" if k == 0 else "Manches"
		mi.multimesh = mm
		mi.extra_cull_margin = L_MANCHE
		if k == 1:
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		g.add_child(mi)
	return g


static func _maillage_mat() -> ArrayMesh:
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var y: Array = [[-0.8, 0.055], [H_MAT * 0.55, 0.05], [H_MAT, 0.03]]
	for e in range(2):
		for p in range(8):
			for q in [[e, p], [e + 1, p], [e + 1, p + 1], [e, p], [e + 1, p + 1], [e, p + 1]]:
				var a: float = -TAU * int(q[1]) / 8.0
				st.set_normal(Vector3(cos(a), 0, sin(a)))
				st.add_vertex(Vector3(cos(a) * float(y[q[0]][1]), float(y[q[0]][0]), sin(a) * float(y[q[0]][1])))
	return st.commit()


## Manche dans l'axe +X, attache à l'origine du haut de mât : UV.x abscisse 0..1, UV.y tour ; le nuanceur la couche.
static func _maillage_manche() -> ArrayMesh:
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var ne: int = 15
	for e in range(ne):
		for p in range(12):
			for q in [[e, p], [e + 1, p], [e + 1, p + 1], [e, p], [e + 1, p + 1], [e, p + 1]]:
				var x: float = float(q[0]) / ne
				var a: float = TAU * int(q[1]) / 12.0
				st.set_uv(Vector2(x, float(q[1]) / 12.0))
				st.set_normal(Vector3(0, cos(a), sin(a)))
				st.add_vertex(Vector3(x * L_MANCHE, H_MAT + cos(a) * 0.3, sin(a) * 0.3))
	return st.commit()


const _SHADER_TOILE: String = """shader_type spatial;
render_mode cull_back;
global uniform vec4 pn_vent;
global uniform vec3 pn_jour;
uniform sampler2D atlas : source_color, filter_linear_mipmap_anisotropic, hint_default_white;
void vertex() {
	vec3 nm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz) * sign(UV2.y);     // normale de la face avant
	float un = dot(vec3(pn_vent.x, 0.0, pn_vent.y), nm) * pn_vent.z;               // vent en travers de la toile
	float creux = clamp(un * abs(un) / 300.0, -1.0, 1.0) * 0.12;
	float x = abs(UV2.y) - 1.0;
	float onde = 0.010 * min(pn_vent.z, 20.0) / 10.0 * sin(x * 14.0 - TIME * 4.0 - 0.9 * pn_vent.w + VERTEX.x + VERTEX.z);
	VERTEX += nm * UV2.x * (creux + onde);
}
void fragment() {
	vec3 c = texture(atlas, UV).rgb;
	// (mêmes réglages que la matière des panneaux : PanneauxAtlas.matiere_vide)
	ALBEDO = c;
	EMISSION = c * 0.22 * pn_jour;
	ROUGHNESS = 0.55;
}
"""

const _SHADER_MANCHE: String = """shader_type spatial;
render_mode cull_disabled;
global uniform vec4 pn_vent;
void vertex() {
	float x = UV.x;
	float u = max(pn_vent.z, 0.05);
	vec3 d = length(pn_vent.xy) > 0.1 ? vec3(pn_vent.x, 0.0, pn_vent.y) : vec3(1.0, 0.0, 0.0);
	// chute sous l'horizontale : tan = (3,2 / U)² ; le bout, plus loin de l'anneau tenu ouvert, pend un peu plus
	float ph = dot(MODEL_MATRIX[3].xz, vec2(0.37, 0.61));
	float bat = min(u, 20.0) / 20.0;
	float chute = atan(10.24 / (u * u)) * mix(0.75, 1.0, x) + 0.05 * bat * sin(TIME * 3.0 + 0.5 * pn_vent.w + ph - x * 4.0);
	float cote = 0.09 * bat * sin(TIME * 2.3 + 0.4 * pn_vent.w + ph * 1.3 - x * 5.0) * x;
	vec3 t = vec3(-d.z, 0.0, d.x);
	vec3 ax = normalize(d * cos(chute) - vec3(0.0, sin(chute), 0.0) + t * cote);
	vec3 n1 = normalize(cross(t, ax));
	vec3 n2 = cross(ax, n1);
	// dégonflée par vent faible : le tube s'aplatit derrière l'anneau
	float gonfle = mix(1.0, smoothstep(1.0, 6.0, u), smoothstep(0.0, 0.25, x));
	float r = mix(0.30, 0.15, x);
	float a = UV.y * 6.28318;
	vec3 rad = n1 * cos(a) + n2 * sin(a) * mix(0.3, 1.0, gonfle);
	VERTEX = vec3(0.0, 6.0, 0.0) + d * 0.25 + ax * x * 2.4 + rad * r;
	NORMAL = normalize(rad);
}
void fragment() {
	vec3 c = mod(floor(UV.x * 5.0), 2.0) < 0.5 ? vec3(0.86, 0.17, 0.02) : vec3(0.82, 0.82, 0.80);
	ALBEDO = c;
	ROUGHNESS = 0.8;
	BACKLIGHT = c * 0.35;
	if (!FRONT_FACING) { NORMAL = -NORMAL; }
}
"""
