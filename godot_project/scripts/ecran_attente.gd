extends Control
## Écran de chargement plein écran : un soir d'hiver en montagne et un téléphérique — gare du bas, pylône, gare du
## sommet — dont la cabine monte à mesure que la station se prépare ; elle entre en gare du haut quand tout est prêt.
## La barre, le pourcentage, les deux cabines, les câbles et toutes les poulies lisent la même grandeur (attente_voie.gd :
## `part`) : à 40 %, la cabine a fait 40 % de son trajet, et chaque poulie a tourné de la longueur de câble passée dessus.
## Dessous : le titre, l'étape en cours, le pourcentage et une barre.
## Sans dépendance : `avancement` (0 à 1), `etape` (texte) et `titre` se règlent de l'extérieur.
## Une photo peut remplacer le paysage : `attente.jpg` (ou .png) à côté de l'exécutable, ou `res://attente.jpg`.
##
## Le décor est vectoriel (attente_dessin.tres, produit par outils/dessin_attente.py) : des triangles, chaque bord
## portant une frange d'un pixel. Le décor fixe est peint UNE fois, à la définition de l'écran, dans deux calques ; à
## chaque image il ne reste que ces deux calques, les cabines, les câbles et la neige (calculée par la carte graphique).
## Le mouvement (attente_voie.gd) suit l'horloge, pas le nombre d'images : il reste juste quand le chargement occupe le
## processeur par à-coups.

const Voie: GDScript = preload("res://scripts/attente_voie.gd")
const DESSIN: String = "res://scripts/attente_dessin.tres"
const LOIN: Vector2 = Voie.LOIN                     # deuxième voie, derrière la première
const BORDS: Vector2 = Vector2(-700.0, 2300.0)      # étendue du décor
const PIXELS_MAX: float = 8.4e6                     # par calque (page web : moitié moins, la mémoire y est comptée)
const PIXELS_MAX_WEB: float = 4.2e6

const CODE_FORME: String = """shader_type canvas_item;
render_mode unshaded;
uniform float px = 1.0;       // un pixel, dans l'unité du dessin
uniform float grain = 0.0;    // casse les paliers des dégradés sombres
void vertex() { VERTEX += UV * px; }
void fragment() {
	float g = fract(52.9829189 * fract(dot(FRAGCOORD.xy, vec2(0.06711056, 0.00583715))));
	COLOR = vec4(COLOR.rgb + (g - 0.5) * grain, COLOR.a);
}
"""
const CODE_LUMIERE: String = """shader_type canvas_item;
render_mode unshaded, blend_add;
uniform float px = 1.0;
varying vec2 q;
void vertex() {
	float h = fract(sin(dot(VERTEX, vec2(12.9898, 78.233))) * 43758.5453);
	float r = max(abs(UV.x), 1.6 * px);
	q = sign(UV);
	COLOR.a *= 0.62 + 0.38 * sin(TIME * (0.7 + 2.0 * h) + 40.0 * h);
	VERTEX += q * r;
}
void fragment() {
	float d = dot(q, q);
	COLOR = vec4(COLOR.rgb, COLOR.a * (exp(-7.0 * d) + 0.35 * exp(-2.6 * d)) * smoothstep(1.0, 0.6, d));
}
"""
# La neige : un flocon à la distance d paraît d'autant plus petit et plus lent qu'il est loin (même vitesse vraie).
const CODE_NEIGE: String = """shader_type canvas_item;
render_mode unshaded;
uniform float px = 1.0;
uniform vec4 zone = vec4(0.0, 0.0, 1600.0, 900.0);
varying vec2 q;
varying float flou;
void vertex() {
	float pres = COLOR.r;                         // 0 au loin, 1 tout près
	float h = COLOR.g;
	float r = mix(0.9, 6.2, pres * pres);
	float vit = mix(14.0, 96.0, pres * pres);
	vec2 p = VERTEX * zone.zw;
	p.y += TIME * vit * (0.85 + 0.3 * h);
	p.x += -0.32 * vit * TIME + sin(TIME * (0.5 + 0.7 * h) + 30.0 * h) * (3.0 + 16.0 * pres);
	p = mod(p, zone.zw + 20.0) + zone.xy - 10.0;
	q = UV;
	float vrai = max(r, 0.9 * px);
	flou = smoothstep(0.35, 1.0, pres);
	COLOR = vec4(0.93, 0.96, 1.0, mix(0.62, 0.42, flou) * min(1.0, r / vrai));
	VERTEX = p + UV * vrai * 1.25;
}
void fragment() {
	float d = length(q);
	COLOR.a *= mix(smoothstep(1.0, 0.35, d), exp(-2.4 * d * d) * smoothstep(1.0, 0.7, d), flou);
}
"""

var avancement: float = 0.0            # visé ; l'affichage le rejoint sans jamais reculer
var etape: String = ""
var titre: String = "CIMES"
var decor_fetes: bool = fetes(Time.get_date_dict_from_system())
var _montre: float = 0.0               # part affichée : celle du trajet des cabines
var _photo: Texture2D = null

var _mailles: Dictionary = {}          # nom de couche → maillage (RID)
var _scene: Node2D = null              # repère du dessin
var _fond: Sprite2D = null
var _devant: Sprite2D = null
var _cuissons: Array = []              # les deux SubViewport
var _mat_vif: ShaderMaterial = null    # formes dessinées à chaque image
var _mat_cuit: ShaderMaterial = null
var _mats_px: Array = []
var _mat_neige: ShaderMaterial = null
var _voies: Array = []                 # [près, loin] : attente_voie
var _trains: Array = []                # par voie : {fil, cabine: Node2D, pieces: [Node2D × 7], roues: lot}
var _lots: Array = []                  # tous les lots de roues (à rendre en partant)
var _grandes: Array = []               # motrice et renvoi
var _deviations: Array = []
var _supports: Array = [[], []]        # par voie : galets du tracteur sous les sabots
var _axes_supports: Array = [[], []]
var _elan: float = 0.0                 # chemin parcouru en une image : au-delà d'un sixième de tour, les bras se fondent
var _dernier_s: float = -1.0
var _bandeau: Control = null
var _police: Font = null
var _police_fine: Font = null
var _taille_cuite: Vector2 = Vector2.ZERO
var _taille_vue: Vector2 = Vector2.ZERO
var _pose_vue: float = 0.0
var _camera: float = -1.0
var _affiche: Array = []
var _t_reel: int = 0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	clip_contents = true
	for chemin in [OS.get_executable_path().get_base_dir().path_join("attente.jpg"),
			OS.get_executable_path().get_base_dir().path_join("attente.png"), "res://attente.jpg"]:
		if _photo != null:
			break
		if String(chemin).begins_with("res://"):
			if ResourceLoader.exists(chemin):
				_photo = load(chemin) as Texture2D
		elif not OS.has_feature("web") and FileAccess.file_exists(chemin):
			var img: Image = Image.load_from_file(chemin)
			if img != null and not img.is_empty() and img.get_width() <= 8192 and img.get_height() <= 8192:
				_photo = ImageTexture.create_from_image(img)
	_monter()
	_t_reel = Time.get_ticks_usec()


func _exit_tree() -> void:
	for m in _lots:
		RenderingServer.free_rid(m)
	_lots.clear()
	for m in _mailles.values():
		RenderingServer.free_rid(m)
	_mailles.clear()


## Décorations de fin d'année : du 1er décembre au 6 janvier.
static func fetes(jour: Dictionary) -> bool:
	return int(jour["month"]) == 12 or (int(jour["month"]) == 1 and int(jour["day"]) <= 6)


# --- montage -----------------------------------------------------------------------------------------------------------

func _matiere(code: String) -> ShaderMaterial:
	var sh: Shader = Shader.new()
	sh.code = code
	var m: ShaderMaterial = ShaderMaterial.new()
	m.shader = sh
	return m


## Les couches du dessin, telles que la carte graphique les attend : aucune boucle par sommet ici.
func _lire_dessin() -> Dictionary:
	var res: Resource = load(DESSIN) if ResourceLoader.exists(DESSIN) else null
	if res == null:
		return {}
	var brut: PackedByteArray = (res.get_meta("donnees") as PackedByteArray).decompress(int(res.get_meta("taille")), FileAccess.COMPRESSION_DEFLATE)
	if brut.size() < 8:
		return {}
	var debut: int = 4 + brut.decode_u32(0)
	var tete: Dictionary = JSON.parse_string(brut.slice(4, debut).get_string_from_utf8())
	var format: int = RenderingServer.ARRAY_FORMAT_VERTEX | RenderingServer.ARRAY_FORMAT_COLOR | RenderingServer.ARRAY_FORMAT_TEX_UV \
		| RenderingServer.ARRAY_FORMAT_INDEX | RenderingServer.ARRAY_FLAG_USE_2D_VERTICES | RenderingServer.ARRAY_FLAG_FORMAT_CURRENT_VERSION
	for nom in tete["couches"]:
		var c: Dictionary = tete["couches"][nom]
		var a: int = debut + int(c["debut"])
		var b: int = a + int(c["tailles"][0])
		var d: int = b + int(c["tailles"][1])
		var bo: Array = c["boite"]
		_mailles[nom] = RenderingServer.mesh_create_from_surfaces([{
			"primitive": RenderingServer.PRIMITIVE_TRIANGLES, "format": format,
			"vertex_data": brut.slice(a, b), "vertex_count": int(c["n"]), "attribute_data": brut.slice(b, d),
			"index_data": brut.slice(d, d + int(c["tailles"][2])), "index_count": int(c["ni"]),
			"aabb": AABB(Vector3(bo[0], bo[1], 0.0), Vector3(bo[2], bo[3], 0.0))}])
	return tete


func _forme(parent: Node, noms: Array, mat: Material) -> Node2D:
	var n: Node2D = Node2D.new()
	n.material = mat
	n.draw.connect(func() -> void:
		for nom in noms:
			if _mailles.has(nom):
				RenderingServer.canvas_item_add_mesh(n.get_canvas_item(), _mailles[nom]))
	parent.add_child(n)
	return n


func _calque(noms: Array, ajoure: bool) -> SubViewport:
	var sv: SubViewport = SubViewport.new()
	sv.disable_3d = true
	sv.transparent_bg = ajoure
	sv.gui_disable_input = true
	sv.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(sv)
	_forme(sv, noms, _mat_cuit)
	_cuissons.append(sv)
	return sv


func _monter() -> void:
	var tete: Dictionary = _lire_dessin()
	var noel: bool = decor_fetes
	_mat_vif = _matiere(CODE_FORME)
	_mat_cuit = _mat_vif.duplicate() as ShaderMaterial
	_mat_cuit.set_shader_parameter("grain", 1.0 / 255.0)
	_mat_neige = _matiere(CODE_NEIGE)
	var mat_lum: ShaderMaterial = _matiere(CODE_LUMIERE)
	_mats_px = [_mat_vif, mat_lum, _mat_neige]
	_scene = Node2D.new()
	add_child(_scene)
	if not tete.is_empty():
		var devant: Array = ["facades", "avant"] if _photo == null else ["facades"]
		if noel:
			devant.append("noel" if _photo == null else "noel_gares")
		_fond = Sprite2D.new()
		_fond.centered = false
		_devant = Sprite2D.new()
		_devant.centered = false
		var pre: CanvasItemMaterial = CanvasItemMaterial.new()
		pre.blend_mode = CanvasItemMaterial.BLEND_MODE_PREMULT_ALPHA      # (peint sur du vide : déjà multiplié)
		_devant.material = pre
		if _photo == null:
			_fond.texture = _calque(["ciel", "relief", "fond_gares"], false).get_texture()
		else:
			_fond.material = pre
			_fond.texture = _calque(["fond_gares"], true).get_texture()
		_scene.add_child(_fond)
		if _photo == null:
			_lumieres(tete["etoiles"], mat_lum)
	for k in range(2):
		_voies.append(Voie.new())
	_trains = [{}, {}]
	_deviations = _lot(_scene, "deviation", 4)
	_grandes = _lot(_scene, "poulie", 2)
	_train(1)
	for k in [1, 0]:
		_forme(_scene, ["milieu" if k == 1 else "milieu_pres"], _mat_vif)
		for lot in [Voie.galets_support(Voie.PYLONE, Voie.RAYON_PYLONE, Voie.GALETS_PYLONE, false),
				Voie.galets_support(Voie.SABOT_HAUT, Voie.RAYON_HAUT, Voie.GALETS_HAUT, false)]:
			for c in lot:
				_axes_supports[k].append(Transform2D(0.0, c + LOIN * k))
		_supports[k] = _lot(_scene, "galet", _axes_supports[k].size())
	_train(0)
	if _devant != null:
		_devant.texture = _calque(["facades", "avant"] + (["noel"] if noel else []) if _photo == null \
			else ["facades"] + (["noel_gares"] if noel else []), true).get_texture()
		_scene.add_child(_devant)
		if noel:
			_lumieres(tete["ampoules"].filter(func(a: Array) -> bool: return _photo == null or int(a[7]) == 0), mat_lum)
	_neige()
	_bandeau = Control.new()
	_bandeau.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bandeau.draw.connect(_dessiner_bandeau)
	add_child(_bandeau)
	var base: Font = load("res://fonts/Nunito.ttf") as Font if ResourceLoader.exists("res://fonts/Nunito.ttf") else null
	if base == null:
		base = get_theme_default_font()
	_police = _graisse(base, 500, 0)
	_police_fine = _graisse(base, 300, 0)


func _graisse(base: Font, poids: int, ecart: int) -> FontVariation:
	var f: FontVariation = FontVariation.new()
	f.base_font = base
	f.variation_opentype = {TextServerManager.get_primary_interface().name_to_tag("wght"): poids}
	f.spacing_glyph = ecart
	return f


func _carre(st: SurfaceTool, p: Vector2, r: float, c: Color) -> void:
	for q in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, -1), Vector2(1, 1), Vector2(-1, 1)]:
		st.set_color(c)
		st.set_uv(q * r)
		st.add_vertex(Vector3(p.x, p.y, 0.0))


func _semis(st: SurfaceTool, mat: Material) -> MeshInstance2D:
	var mi: MeshInstance2D = MeshInstance2D.new()
	mi.mesh = st.commit()
	mi.material = mat
	_scene.add_child(mi)
	return mi


## Points de lumière qui scintillent : [x, y, rayon, éclat, r, v, b, …].
func _lumieres(liste: Array, mat: Material) -> void:
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for e in liste:
		_carre(st, Vector2(e[0], e[1]), float(e[2]) * 4.0, Color(e[4], e[5], e[6], e[3]))
	_semis(st, mat)


func _neige() -> void:
	var alea: RandomNumberGenerator = RandomNumberGenerator.new()
	alea.seed = 7
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in range(330):
		var pres: float = pow(float(i) / 330.0, 3.0) * 0.98         # (beaucoup de lointains, quelques gros flocons flous devant)
		_carre(st, Vector2(alea.randf(), alea.randf()), 1.0, Color(pres, alea.randf(), 0.0, 1.0))
	# (le nuanceur sème les flocons dans toute la vue ; sans cette étendue, le moteur les croit tous au même point et,
	#  ce point hors de l'écran, ne les dessine plus — vu le 28/12/2026)
	var mi: MeshInstance2D = _semis(st, _mat_neige)
	RenderingServer.canvas_item_set_custom_rect(mi.get_canvas_item(), true, Rect2(BORDS.x, -2000.0, BORDS.y - BORDS.x, 4000.0))


## Une voie : son câble, son câble tracteur, le chariot en sept pièces et la cabine.
func _train(k: int) -> void:
	var g: Node2D = Node2D.new()
	if k == 1:
		g.position = LOIN
		g.modulate = Color(0.72, 0.72, 0.84)
	_scene.add_child(g)
	var fil: Node2D = Node2D.new()
	fil.material = _mat_vif
	fil.draw.connect(_dessiner_fil.bind(k))
	g.add_child(fil)
	var pieces: Array = []
	var cabine: Node2D = _forme(g, ["cabine"], _mat_vif)
	cabine.scale = Vector2.ONE * Voie.CAISSE
	var roues: Array = _lot(g, "galet", 8)
	for nom in ["paire", "paire", "paire", "paire", "balancier", "balancier", "chassis"]:
		pieces.append(_forme(g, [nom], _mat_vif))
	_trains[k] = {"fil": fil, "roues": roues, "pieces": pieces, "cabine": cabine, "contacts": PackedVector2Array()}


# --- poulies et galets -------------------------------------------------------------------------------------------------------

## n roues du même dessin, en deux appels à la carte quel que soit n : le corps, puis les bras.
func _lot(parent: Node, nom: String, n: int) -> Array:
	var lot: Array = []
	for m in [nom, nom + "_bras"]:
		var mm: RID = RenderingServer.multimesh_create()
		RenderingServer.multimesh_allocate_data(mm, n, RenderingServer.MULTIMESH_TRANSFORM_2D, true)
		if _mailles.has(m):
			RenderingServer.multimesh_set_mesh(mm, _mailles[m])
		lot.append(mm)
		_lots.append(mm)
	var ci: Node2D = Node2D.new()
	ci.material = _mat_vif
	ci.draw.connect(func() -> void:
		if _mailles.has(nom):
			for mm in lot:
				RenderingServer.canvas_item_add_multimesh(ci.get_canvas_item(), mm))
	parent.add_child(ci)
	# (le moteur mesure l'étendue des maillages sans leur repère : il croirait toutes les roues à l'origine, hors de la vue)
	RenderingServer.canvas_item_set_custom_rect(ci.get_canvas_item(), true, Rect2(BORDS.x, -2000.0, BORDS.y - BORDS.x, 4000.0))
	return lot


## Pose les roues d'un lot. chemins : longueur défilée à la jante (positive : sens des aiguilles d'une montre). Les bras
## s'effacent quand ils tournent trop vite pour l'œil : jamais de roue qui semble tourner à l'envers.
func _tourner(lot: Array, reperes: Array, chemins: Array, r: float, dessin: float, teinte: Color = Color.WHITE) -> void:
	var net: float = 1.0 - smoothstep(0.35, 0.95, _elan / r)
	var e: float = r / dessin
	var corps: PackedFloat32Array = PackedFloat32Array()
	var bras: PackedFloat32Array = PackedFloat32Array()
	for i in range(reperes.size()):
		var a: Transform2D = reperes[i]
		var b: Transform2D = a * Transform2D(fposmod(float(chemins[i]) / r, TAU), Vector2.ZERO)
		corps.append_array([a.x.x * e, a.y.x * e, 0.0, a.origin.x, a.x.y * e, a.y.y * e, 0.0, a.origin.y, teinte.r, teinte.g, teinte.b, 1.0])
		bras.append_array([b.x.x * e, b.y.x * e, 0.0, b.origin.x, b.x.y * e, b.y.y * e, 0.0, b.origin.y, teinte.r, teinte.g, teinte.b, net])
	RenderingServer.multimesh_set_buffer(lot[0], corps)
	RenderingServer.multimesh_set_buffer(lot[1], bras)


## Toutes les roues, au chemin s de notre cabine. Notre brin monte quand celui du fond descend : les roues de l'autre voie
## tournent à l'envers des nôtres, et les deux grandes, prises par-dessous, à l'envers de nos déviations.
func _poser_roues(s: float) -> void:
	var d: float = (float(Voie.GALETS[1]) - float(Voie.GALETS[0])) * 0.5
	var dev: Array = []
	for k in range(2):
		var chemin: float = s if k == 0 else -s
		var galets: Array = []
		for i in range(4):
			var paire: Transform2D = (_trains[k]["pieces"][i] as Node2D).transform
			galets.append(paire.translated_local(Vector2(-d, -Voie.R_GALET)))
			galets.append(paire.translated_local(Vector2(d, -Voie.R_GALET)))
		_tourner(_trains[k]["roues"], galets, _tous(chemin, galets.size()), Voie.R_GALET, Voie.R_GALET)
		_tourner(_supports[k], _axes_supports[k], _tous(chemin, _axes_supports[k].size()), Voie.R_SUPPORT, Voie.R_GALET, Color(0.72, 0.72, 0.84) if k == 1 else Color.WHITE)
		for c in [Voie.DEV_BAS[k], Voie.DEV_HAUT[k]]:
			dev.append(Transform2D(0.0, c + LOIN * k))
	_tourner(_deviations, dev, [s, s, -s, -s], Voie.DEVIATION, Voie.DEVIATION)
	_tourner(_grandes, [Transform2D(0.0, Voie.MOTRICE), Transform2D(0.0, Voie.TENDEUR)], [-s, -s], Voie.POULIE, Voie.POULIE)


static func _tous(x: float, n: int) -> Array:
	var l: Array = []
	l.resize(n)
	l.fill(x)
	return l


# --- câbles --------------------------------------------------------------------------------------------------------------

## Trait net : cœur plein et franges d'un pixel (même nuanceur que le décor).
func _trait(ci: RID, p: PackedVector2Array, largeur: float, couleur: Color) -> void:
	var pts: PackedVector2Array = PackedVector2Array()
	var uv: PackedVector2Array = PackedVector2Array()
	var col: PackedColorArray = PackedColorArray()
	var ind: PackedInt32Array = PackedInt32Array()
	var vide: Color = Color(couleur, 0.0)
	var n: int = p.size()
	for i in range(n):
		var d: Vector2 = (p[mini(i + 1, n - 1)] - p[maxi(i - 1, 0)]).normalized()
		var nor: Vector2 = Vector2(-d.y, d.x)
		var w: Vector2 = nor * largeur * 0.5
		pts.append_array([p[i] + w, p[i] + w, p[i] - w, p[i] - w])
		uv.append_array([nor * 0.5, nor * -0.5, nor * 0.5, nor * -0.5])
		col.append_array([vide, couleur, couleur, vide])
		if i > 0:
			var a: int = 4 * i - 4
			for q in range(3):
				ind.append_array([a + q, a + q + 4, a + q + 5, a + q, a + q + 5, a + q + 1])
	RenderingServer.canvas_item_add_triangle_array(ci, ind, pts, col, uv)


func _dessiner_fil(k: int) -> void:
	var t: Dictionary = _trains[k]
	var voie: RefCounted = _voies[k]
	var ci: RID = (t["fil"] as Node2D).get_canvas_item()
	var contacts: PackedVector2Array = t["contacts"]
	if contacts.is_empty():
		return
	var fin: float = maxf(float(_mat_vif.get_shader_parameter("px")), 0.01)
	var brin: PackedVector2Array = voie.tracteur(k, (contacts[0] + contacts[7]) * 0.5 + Vector2(0.0, Voie.ATTACHE))
	_trait(ci, brin, maxf(2.0 * Voie.DEMI_TRACTEUR, fin), Color(0.10, 0.13, 0.24, 0.92))
	var fil: PackedVector2Array = voie.trace()
	_trait(ci, fil, maxf(2.0 * Voie.DEMI_CABLE, 1.3 * fin), Color(0.075, 0.095, 0.18))
	var clair: PackedVector2Array = PackedVector2Array()
	for q in fil:
		clair.append(q + Vector2(0.0, -0.55))
	_trait(ci, clair, 0.5, Color(0.55, 0.63, 0.86, 0.75))


func _poser_trains() -> void:
	var s: float = _voies[0].s
	var pas: float = absf(s - _dernier_s) if _dernier_s >= 0.0 else 0.0
	var elan: float = maxf(pas, _elan * 0.8)
	var bouge: bool = _dernier_s < 0.0 or pas > 0.002 or (_elan > 0.0 and elan < 0.05)
	_elan = elan if elan >= 0.05 else 0.0
	_dernier_s = s
	for k in range(2):
		var t: Dictionary = _trains[k]
		if bouge:
			var contacts: PackedVector2Array = _voies[k].poser(s if k == 0 else _voies[0].long_totale - s)
			t["contacts"] = contacts
			var r: Array = Voie.pieces(contacts)
			for i in range(7):
				(t["pieces"][i] as Node2D).transform = r[i]
			(t["cabine"] as Node2D).position = (r[6] as Transform2D).origin
			(t["fil"] as Node2D).queue_redraw()
		(t["cabine"] as Node2D).rotation = _voies[0].angle if k == 0 else _voies[0].angle_b
	if bouge or _elan > 0.0:
		_poser_roues(s)


# --- cadrage ---------------------------------------------------------------------------------------------------------------

## Largeur du décor montrée pour cette forme d'écran : tout le téléphérique en paysage ; debout (téléphone), une fenêtre
## plus étroite qui suit la cabine.
static func largeur_vue(forme: float) -> float:
	if forme >= 1.25:
		return clampf(900.0 * forme, 1440.0, 2940.0)
	return lerpf(800.0, 1440.0, smoothstep(0.45, 1.25, forme))


func _cadrer(delta: float) -> void:
	var lv: float = largeur_vue(size.x / size.y)
	var k: float = size.x / lv
	var x_cab: float = (_trains[0]["cabine"] as Node2D).position.x
	var marge: float = maxf(720.0 - lv * 0.5, 0.0)
	var cible: float = clampf(x_cab + 60.0, 800.0 - marge, 800.0 + marge)
	_camera = cible if _camera < 0.0 else lerpf(_camera, cible, 1.0 - exp(-4.0 * delta))
	var bas: float = 900.0 + lerpf(150.0, 26.0, smoothstep(0.45, 1.75, size.x / size.y))
	_scene.scale = Vector2(k, k)
	_scene.position = Vector2(size.x * 0.5 - _camera * k, size.y - bas * k)
	# l'écran a changé : on recadre tout de suite, on repeint les calques une fois la taille posée
	if size != _taille_vue:
		_taille_vue = size
		_pose_vue = 0.0
	_pose_vue += delta
	if size == _taille_cuite or (_taille_cuite != Vector2.ZERO and _pose_vue < 0.25):
		return
	_taille_cuite = size
	var ecran: float = maxf(get_viewport().get_screen_transform().get_scale().x, 0.01)       # pixels par unité de la vue
	var larg: float = lv + 2.0 * marge + 4.0
	var zone: Rect2 = Rect2(800.0 - larg * 0.5, bas - size.y / k - 2.0, larg, size.y / k + 4.0)
	var net: float = k * ecran
	var plafond: float = PIXELS_MAX_WEB if OS.has_feature("web") else PIXELS_MAX
	var cote: float = 4096.0 if OS.has_feature("web") else 8192.0
	var cuit: float = minf(net, minf(sqrt(plafond / zone.get_area()), cote / maxf(zone.size.x, zone.size.y)))
	for m in _mats_px:
		(m as ShaderMaterial).set_shader_parameter("px", 1.0 / net)
	_mat_cuit.set_shader_parameter("px", 1.0 / cuit)
	_mat_neige.set_shader_parameter("zone", Vector4(zone.position.x, zone.position.y, zone.size.x, zone.size.y))
	var pix: Vector2i = Vector2i((zone.size * cuit).ceil())
	for sv in _cuissons:
		sv.size = pix
		sv.canvas_transform = Transform2D(0.0, Vector2(cuit, cuit), 0.0, -zone.position * cuit)
		sv.render_target_update_mode = SubViewport.UPDATE_ONCE
	for sp in [_fond, _devant]:
		if sp != null:
			sp.position = zone.position
			sp.scale = Vector2.ONE / cuit
	_dernier_s = -1.0


func _process(_delta: float) -> void:
	# (sous un calque, pas d'ancrage : l'écran prend la taille de la vue et la suit)
	var vue: Vector2 = get_viewport().get_visible_rect().size
	if vue.x < 10.0 or vue.y < 10.0:
		return
	if size != vue or position != Vector2.ZERO:
		position = Vector2.ZERO
		size = vue
		queue_redraw()
	# (horloge vraie : Godot plafonne la durée d'une image quand le chargement la fait traîner)
	var maintenant: int = Time.get_ticks_usec()
	var delta: float = clampf((maintenant - _t_reel) * 1e-6, 0.0, 3.0)
	_t_reel = maintenant
	_voies[0].avancer(avancement, delta)
	_montre = _voies[0].part
	_poser_trains()
	_cadrer(delta)
	var quoi: Array = [size, int(round(_montre * size.x)), int(_montre * 100.0 + 1e-6), etape, titre]
	if quoi != _affiche:
		_affiche = quoi
		_bandeau.size = size
		_bandeau.queue_redraw()


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.03, 0.05, 0.13))
	if _photo != null:
		var e: float = maxf(size.x / _photo.get_width(), size.y / _photo.get_height())
		var tp: Vector2 = Vector2(_photo.get_width(), _photo.get_height()) * e
		draw_texture_rect(_photo, Rect2((size - tp) * 0.5, tp), false)
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.03, 0.05, 0.10, 0.30))


# --- bandeau -----------------------------------------------------------------------------------------------------------------

## Ruban à bouts ronds, dégradé d'un bout à l'autre.
func _ruban(x0: float, x1: float, y: float, r: float, c0: Color, c1: Color) -> void:
	if x1 - x0 < 0.5:
		return
	var p: PackedVector2Array = PackedVector2Array()
	var c: PackedColorArray = PackedColorArray()
	var g: float = x0 + minf(r, (x1 - x0) * 0.5)
	var d: float = x1 - minf(r, (x1 - x0) * 0.5)
	for i in range(13):
		var a: float = PI * 0.5 + PI * i / 12.0
		p.append(Vector2(g + r * cos(a), y - r * sin(a) * -1.0))
		c.append(c0)
	for i in range(13):
		var a: float = -PI * 0.5 + PI * i / 12.0
		p.append(Vector2(d + r * cos(a), y + r * sin(a)))
		c.append(c1)
	_bandeau.draw_polygon(p, c)
	var tour: PackedVector2Array = p.duplicate()
	tour.append(p[0])
	var ct: PackedColorArray = c.duplicate()
	ct.append(c[0])
	_bandeau.draw_polyline_colors(tour, ct, 1.0, true)


func _dessiner_bandeau() -> void:
	var b: Control = _bandeau
	var w: float = size.x
	var h: float = size.y
	if minf(w, h) < 100.0:
		return
	var u: float = minf(w, h) / 100.0
	# fondu sombre vers le bas, sans cadre
	var haut: float = h - 40.0 * u
	var tons: Array = [0.0, 0.07, 0.27, 0.52, 0.70, 0.80]
	for i in range(5):
		var y0: float = haut + (h - haut) * i / 5.0
		var y1: float = haut + (h - haut) * (i + 1) / 5.0
		var c0: Color = Color(0.02, 0.03, 0.09, tons[i])
		var c1: Color = Color(0.02, 0.03, 0.09, tons[i + 1])
		b.draw_polygon(PackedVector2Array([Vector2(0, y0), Vector2(w, y0), Vector2(w, y1), Vector2(0, y1)]), PackedColorArray([c0, c0, c1, c1]))
	var marge: float = maxf(w * 0.06, 4.0 * u)
	var barre: float = h - 8.0 * u
	if OS.has_feature("web"):
		# page web : le lien « ← Stations » occupe le coin bas gauche (44 points de page)
		var pt: float = DisplayServer.screen_get_scale() / maxf(get_viewport().get_screen_transform().get_scale().x, 0.01)
		barre = minf(barre, h - 56.0 * pt)
	var y: float = barre - 4.2 * u
	# titre : capitales fines, largement espacées
	var corps: int = int(6.6 * u)
	var x: float = marge - 0.4 * u
	for lettre in titre:
		b.draw_string(_police_fine, Vector2(x, y - 5.0 * u), lettre, HORIZONTAL_ALIGNMENT_LEFT, -1, corps, Color(0.98, 0.98, 1.0))
		x += _police_fine.get_string_size(lettre, HORIZONTAL_ALIGNMENT_LEFT, -1, corps).x + 1.9 * u
	b.draw_string(_police, Vector2(marge, y), etape, HORIZONTAL_ALIGNMENT_LEFT, (w - 2.0 * marge) * 0.76, int(3.1 * u), Color(0.86, 0.90, 0.99))
	var taux: String = "%d" % int(floor(_montre * 100.0 + 1e-6))       # (100 : la cabine est à quai)
	var signe: float = _police.get_string_size("%", HORIZONTAL_ALIGNMENT_LEFT, -1, int(3.0 * u)).x
	b.draw_string(_police, Vector2(w - marge - signe, y), "%", HORIZONTAL_ALIGNMENT_LEFT, -1, int(3.0 * u), Color(1.0, 0.84, 0.55, 0.85))
	b.draw_string(_police_fine, Vector2(w - marge - signe - 0.9 * u - 24.0 * u, y), taux, HORIZONTAL_ALIGNMENT_RIGHT, 24.0 * u, int(6.0 * u), Color(1.0, 0.92, 0.76))
	# barre : filet clair, trait plein du rouge des cabines à l'or des fenêtres, point de lumière au bout
	var r: float = maxf(0.34 * u, 1.5)
	_ruban(marge, w - marge, barre, r, Color(0.80, 0.86, 1.0, 0.20), Color(0.80, 0.86, 1.0, 0.20))
	var bout: float = marge + (w - 2.0 * marge) * _montre
	var rouge: Color = Color(0.82, 0.15, 0.18)
	var vif: Color = rouge.lerp(Color(1.0, 0.80, 0.42), 0.25 + 0.75 * _montre)
	_ruban(marge, bout, barre, r, rouge, vif)
	if _montre > 0.004:
		for i in range(10):
			b.draw_circle(Vector2(bout, barre), 2.8 * u * pow(1.0 - i / 10.0, 1.4) + r, Color(1.0, 0.82, 0.5, 0.05), true, -1.0, true)
		b.draw_circle(Vector2(bout, barre), r * 1.75, Color(1.0, 0.95, 0.82), true, -1.0, true)
