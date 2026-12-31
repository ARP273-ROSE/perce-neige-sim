## Toiles au vent (27/12/2026) : manches à air des crêtes et banderoles tendues entre deux piquets, animées dans le
## nuanceur par le vent du moment (pn_vent, posé par Meteo) — aucun calcul par image côté script.
##  - Manche à air : tronc de cône de 2,4 m (ouverture 0,6 m, bout 0,3 m) à cinq anneaux orange et blancs, mât de 6 m —
##    cotes ESTIMÉ, d'après les manches d'aérodrome. Elle pend sous le mât par air calme et se tend à l'horizontale vers
##    8 m/s (les manches réglementaires d'aérodrome sont tendues à 15 nœuds, 7,7 m/s) : équilibre entre la traînée,
##    en U², et le poids, tan(chute) = (U0 / U)², U0 = 3,2 m/s (ESTIMÉ, 10° sous l'horizontale à 7,7 m/s).
##  - Banderole, ruban, filet : bords tenus par les piquets (retour d'essai du 30/12/2026 : les toiles entre deux piquets
##    bougent selon le vent, les panneaux rigides et les piquets jamais). Une toile posée avec 2 % de mou (ESTIMÉ) prend une
##    flèche de √(3 × 0,02 / 8) = 8,7 % de la largeur quand le vent l'a gonflée ; il y suffit de peu : sa pression, en U²,
##    égale le poids de la toile (0,5 kg/m²) vers 3 m/s. Des ondes la parcourent, portées par le chemin de l'air : elles
##    accélèrent avec la rafale. Vent à hauteur de toile : 0,72 × celui de 10 m, comme pour le skieur.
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
	# 4x(1−x) × largeur en m (0 aux piquets ; négatif : cordes derrière, elle ne recule pas) ; sens de la face × (1 + x)
	var W: PackedVector2Array = PackedVector2Array()
	var I: PackedInt32Array = PackedInt32Array()

	## Pan de w × h centré sur b, face +Z à la case c de l'atlas (rectangle r), dos à la case cd (rectangle rd).
	## `moitie` : −1 ou 1, seulement cette moitié du pan (une inscription sur deux cases) ; 0 : le pan entier.
	## `tenue` [abscisse du bord gauche dans la première travée, largeur d'une travée] : pan cousu sur un filet ou bout de
	## ruban, tenu aux piquets du filet et non à ses propres bords. `adosse` : des cordes juste derrière la toile.
	func pan(b: Transform3D, lot_atlas: GDScript, c: int, r: Rect2, cd: int, rd: Rect2, w: float, h: float, moitie: float = 0.0,
			tenue: Array = [], adosse: bool = false, colonnes: int = COLONNES) -> void:
		if o == Vector3.INF:
			o = b.origin
		for f in [1.0, -1.0]:
			var ca: int = c if f > 0.0 else cd
			var ra: Rect2 = r if f > 0.0 else rd
			var j: int = V.size()
			for k in range(colonnes + 1):
				var x0: float = float(k) / colonnes                    # dans le rectangle de l'atlas
				var x: float = x0 if moitie == 0.0 else (x0 + (1.0 if moitie > 0.0 else 0.0)) * 0.5
				var xt: float = x if tenue.is_empty() else fposmod((float(tenue[0]) + x * w) / float(tenue[1]), 1.0)
				var lt: float = w if tenue.is_empty() else float(tenue[1])
				for y in [0.0, 1.0]:
					V.append(b * Vector3((x - 0.5) * w, (0.5 - y) * h, 0.004 * f) - o)
					N.append(b.basis.z.normalized() * f)
					U.append(lot_atlas.uv(ca, ra.position.x + ra.size.x * (x0 if f > 0.0 else 1.0 - x0), ra.position.y + ra.size.y * y))
					W.append(Vector2(4.0 * xt * (1.0 - xt) * lt * (-1.0 if adosse else 1.0), f * (1.0 + xt)))
			for k in range(colonnes):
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


## Écart de la toile (m, vers sa face) et pente de cet écart le long de sa largeur. `w` : UV2 d'un sommet ; `un` : vent en
## travers ; `ph` : phase du lieu. Ondes : 1,2 et 1,9 rad par mètre d'air, des nombres entiers de tours sur les 6 000 m où
## le chemin de l'air reboucle.
const SOUFFLE: String = """
global uniform vec4 pn_vent;
vec2 souffle(vec2 w, float un, float ph) {
	float x = abs(w.y) - 1.0;
	float u = 0.72 * pn_vent.z;
	un *= 0.72;
	float creux = 0.087 * un * abs(un) / (un * un + 9.0) * (0.88 + 0.12 * sin(0.3 * ph + 0.400029 * pn_vent.w));
	float a = 0.032 * u * u / (u * u + 16.0);
	float f1 = 7.0 * x + ph - 1.200088 * pn_vent.w;
	float f2 = 13.0 * x + 1.7 * ph - 1.899617 * pn_vent.w;
	float onde = a * (0.65 * sin(f1) + 0.35 * sin(f2));
	float donde = a * (4.55 * cos(f1) + 4.55 * cos(f2));
	float e = abs(w.x) * (creux + onde);
	if (w.x < 0.0) { e = max(e, -0.025); }
	return vec2(e, 4.0 * (1.0 - 2.0 * x) * (creux + onde) + 4.0 * x * (1.0 - x) * donde);
}
"""


const _SHADER_TOILE: String = "shader_type spatial;\nrender_mode cull_back;\n" + SOUFFLE + """
global uniform vec3 pn_jour;
uniform sampler2D atlas : source_color, filter_linear_mipmap_anisotropic, hint_default_white;
void vertex() {
	vec3 nm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz) * sign(UV2.y);     // normale de la face avant
	vec3 q = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec2 e = souffle(UV2, dot(vec3(pn_vent.x, 0.0, pn_vent.y), nm) * pn_vent.z, 0.31 * (q.x + q.z));
	VERTEX += nm * e.x;                                   // (nœuds jamais tournés)
	NORMAL = normalize(nm - cross(vec3(0.0, 1.0, 0.0), nm) * e.y) * sign(UV2.y);
}
void fragment() {
	vec3 c = texture(atlas, UV).rgb;
	// (mêmes réglages que la matière des panneaux : PanneauxAtlas.matiere_vide)
	ALBEDO = c;
	EMISSION = c * 0.22 * pn_jour;
	ROUGHNESS = 0.55;
}
"""


## Manche du toit d'une gare, attache en p : 1,2 m, 0,30 m d'entrée, cinq anneaux (cotes de GareTsd), même vent et même loi.
static func manche_de_toit(g: Node3D, p: Vector3) -> void:
	var m: ShaderMaterial = _matiere(_SHADER_MANCHE)
	m.set_shader_parameter("cotes", Vector4(0.0, 1.2, 0.15, 0.04))
	m.set_shader_parameter("ecart", 0.05)
	var am: ArrayMesh = _maillage_manche()
	am.surface_set_material(0, m)
	am.custom_aabb = AABB(Vector3(-1.4, -1.4, -1.4), Vector3(2.8, 2.8, 2.8))
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.name = "MancheAAir"
	mi.mesh = am
	mi.position = p
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.visibility_range_end = 400.0
	mi.set_meta(MeshMerge.SANS_FUSION, true)
	g.add_child(mi)


const _SHADER_MANCHE: String = """shader_type spatial;
render_mode cull_disabled;
global uniform vec4 pn_vent;
uniform vec4 cotes = vec4(6.0, 2.4, 0.30, 0.15);     // hauteur de l'attache, longueur, rayons
uniform float ecart = 0.25;                            // du mât à l'anneau
void vertex() {
	float x = UV.x;
	float u = max(pn_vent.z, 0.05);
	vec3 d = length(pn_vent.xy) > 0.1 ? vec3(pn_vent.x, 0.0, pn_vent.y) : vec3(1.0, 0.0, 0.0);
	d = normalize(transpose(mat3(MODEL_MATRIX)) * d);     // (gares tournées ; pistes : identité)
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
	float r = mix(cotes.z, cotes.w, x);
	float a = UV.y * 6.28318;
	vec3 rad = n1 * cos(a) + n2 * sin(a) * mix(0.3, 1.0, gonfle);
	VERTEX = vec3(0.0, cotes.x, 0.0) + d * ecart + ax * x * cotes.y + rad * r;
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


## Filet de piste fermée : mailles ajourées, même souffle que la banderole cousue dessus.
static func matiere_filet(mailles: Texture2D) -> ShaderMaterial:
	var m: ShaderMaterial = _matiere(_SHADER_FILET)
	m.resource_name = "filet_orange"
	m.set_shader_parameter("mailles", mailles)
	return m


const _SHADER_FILET: String = "shader_type spatial;\nrender_mode cull_disabled;\n" + SOUFFLE + """
uniform sampler2D mailles : source_color, filter_linear_mipmap, repeat_enable;
void vertex() {
	vec3 q = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec2 e = souffle(UV2, dot(vec3(pn_vent.x, 0.0, pn_vent.y), NORMAL) * pn_vent.z, 0.31 * (q.x + q.z));
	vec3 n = NORMAL;
	VERTEX += n * e.x;
	NORMAL = normalize(n - cross(vec3(0.0, 1.0, 0.0), n) * e.y);
}
void fragment() {
	vec4 c = texture(mailles, UV);
	ALBEDO = c.rgb;
	ALPHA = c.a;
	ROUGHNESS = 0.8;
}
"""


## Toile faite de pièces (bandes, lettres, disques) tendue entre des piquets : tout en un maillage qui se gonfle ensemble.
## Repère : x le long de la toile, +Z sa face.
class Pieces extends RefCounted:
	var V: PackedVector3Array = PackedVector3Array()
	var N: PackedVector3Array = PackedVector3Array()
	var C: PackedColorArray = PackedColorArray()
	var W: PackedVector2Array = PackedVector2Array()
	var I: PackedInt32Array = PackedInt32Array()

	## Prend les maillages sous `g` (enfants directs), tenus en x = xa et x = xb.
	func prendre(g: Node3D, xa: float, xb: float) -> void:
		for n in g.get_children():
			var mi: MeshInstance3D = n as MeshInstance3D
			if mi == null or mi.mesh == null:
				continue
			for k in range(mi.mesh.get_surface_count()):
				var arr: Array = mi.mesh.surface_get_arrays(k)
				if arr.size() < Mesh.ARRAY_MAX or arr[Mesh.ARRAY_VERTEX] == null:
					continue
				var mat: BaseMaterial3D = mi.get_active_material(k) as BaseMaterial3D
				var coul: Color = mat.albedo_color.srgb_to_linear() if mat != null else Color.WHITE
				var j: int = V.size()
				var nb: Basis = mi.basis.inverse().transposed()
				var vs: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
				var ns: PackedVector3Array = arr[Mesh.ARRAY_NORMAL] if arr[Mesh.ARRAY_NORMAL] != null else PackedVector3Array()
				for i in range(vs.size()):
					var p: Vector3 = mi.transform * vs[i]
					var x: float = clampf((p.x - xa) / (xb - xa), 0.0, 1.0)
					V.append(p)
					N.append((nb * ns[i]).normalized() if i < ns.size() else Vector3(0, 0, signf(p.z)))
					C.append(coul)
					W.append(Vector2(4.0 * x * (1.0 - x) * (xb - xa), 1.0 + x))
				if arr[Mesh.ARRAY_INDEX] != null:
					for i in (arr[Mesh.ARRAY_INDEX] as PackedInt32Array):
						I.append(j + i)
				else:
					for i in range(vs.size()):
						I.append(j + i)

	func noeud(nom: String, mat: Material) -> MeshInstance3D:
		var arr: Array = []
		arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX] = V
		arr[Mesh.ARRAY_NORMAL] = N
		arr[Mesh.ARRAY_COLOR] = C
		arr[Mesh.ARRAY_TEX_UV2] = W
		arr[Mesh.ARRAY_INDEX] = I
		var am: ArrayMesh = ArrayMesh.new()
		if not V.is_empty():
			am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
			am.surface_set_material(0, mat)
		var mi: MeshInstance3D = MeshInstance3D.new()
		mi.name = nom
		mi.mesh = am
		mi.extra_cull_margin = 0.3
		return mi


static var _mat_pieces: ShaderMaterial = null
static func matiere_pieces() -> ShaderMaterial:
	if _mat_pieces == null:
		_mat_pieces = _matiere(_SHADER_PIECES)
	return _mat_pieces


const _SHADER_PIECES: String = "shader_type spatial;\nrender_mode cull_back;\n" + SOUFFLE + """
void vertex() {
	vec3 q = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec3 nm = normalize((MODEL_MATRIX * vec4(0.0, 0.0, 1.0, 0.0)).xyz);
	vec2 e = souffle(UV2, dot(vec3(pn_vent.x, 0.0, pn_vent.y), nm) * pn_vent.z, 0.31 * (q.x + q.z));
	VERTEX.z += e.x;
	NORMAL = normalize(NORMAL - vec3(e.y * NORMAL.z, 0.0, 0.0));
}
void fragment() {
	ALBEDO = COLOR.rgb;
	ROUGHNESS = 0.7;
}
"""
