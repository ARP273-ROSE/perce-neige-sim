extends RefCounted
## Logos des remontées (stations, exploitants, constructeurs), REDESSINÉS par nous (outils/logos/) : rangés dans une image
## par station et une image commune (res://logos/), posés à plat sur une face.
##
##   const Logos: GDScript = preload("res://scripts/logos_remontees.gd")
##   Logos.poser(parent, "valthorens", centre, normale, largeur)              un logo, deux triangles
##   Logos.poser_groupe(parent, [[logo, centre, normale, largeur], …])        plusieurs faces en un seul appel de dessin
##   Logos.liste("cabine", cle_de_ligne, secteur)                             ce que porte la vraie ligne : [[logo, où, largeur], …]
##
## Un logo de PORTE se pose sur le nœud du VANTAIL (jamais sur la caisse), sinon il reste en l'air porte ouverte.
## Aucune épaisseur, aucun clignotement : posé sur la tôle même (écart nul admis), il est tiré vers l'œil de 2 pour mille par
## la carte graphique, sans changer de place à l'écran. Véhicule ou gare en miroir : l'écriture se remet à l'endroit seule
## (signe de la matrice). Éclairé comme la tôle qui le porte, de jour et de nuit ; retiré au-delà de `portee`.

const PORTEE: float = 90.0
const ORDINAIRE: int = 0
const LUMINEUX: int = 1        # enseigne éclairée du dedans

const CODE: String = "shader_type spatial;
render_mode cull_back, skip_vertex_transform, shadows_disabled;
uniform sampler2D feuille : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform float lueur = 0.0;
void vertex() {
	if (determinant(mat3(MODEL_MATRIX)) < 0.0) { UV = UV2; }
	VERTEX = (MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xyz * 0.998;
	NORMAL = normalize((MODELVIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
}
void fragment() {
	vec4 t = texture(feuille, UV);
	ALBEDO = t.rgb;
	EMISSION = t.rgb * lueur;
	ROUGHNESS = 0.6;
	SPECULAR = 0.2;
	ALPHA = t.a;
	ALPHA_SCISSOR_THRESHOLD = 0.45;
}
"

static var _verrou: Mutex = Mutex.new()
static var _table: Dictionary = {}
static var _nuanceur: Shader = null
static var _matieres: Dictionary = {}
static var _maillages: Dictionary = {}


static func _lire() -> Dictionary:
	_verrou.lock()
	if _table.is_empty():
		var j: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://logos/logos.json")) \
			if FileAccess.file_exists("res://logos/logos.json") else null
		if j == null and ResourceLoader.exists("res://logos/logos.json"):
			var r: Resource = load("res://logos/logos.json")
			j = (r as JSON).data if r is JSON else null
		_table = j if j is Dictionary else {"images": {}, "logos": {}, "stations": {}}
	var t: Dictionary = _table
	_verrou.unlock()
	return t


static func existe(logo: String) -> bool:
	return (_lire()["logos"] as Dictionary).has(logo)


## Largeur et hauteur (m) d'un logo posé sur `largeur` mètres.
static func taille(logo: String, largeur: float) -> Vector2:
	var r: Array = _lire()["logos"].get(logo, [])
	return Vector2(largeur, largeur * float(r[4]) / float(r[3])) if r.size() == 5 else Vector2.ZERO


## Plus grande largeur qui tient dans une face de l × h mètres, sans dépasser `voulue`.
static func largeur_dans(logo: String, voulue: float, l: float, h: float) -> float:
	var t: Vector2 = taille(logo, 1.0)
	return minf(voulue, minf(l, h / t.y)) if t.y > 0.0 else 0.0


## Station du paquet en cours ; le domaine d'origine n'a pas d'identifiant.
static func station() -> String:
	var s: String = String(ReliefFin.station_pack)
	return "tignes-val-disere" if s.is_empty() else s


## Logos relevés sur les photos pour une ligne ; `genre` : "cabine", "siege" ou "gare". À défaut de la ligne, ceux du secteur.
static func liste(genre: String, ligne: String, secteur: String = "", village: String = "", de_station: String = "") -> Array:
	var st: Dictionary = _lire()["stations"].get(de_station if not de_station.is_empty() else station(), {})
	var a: Dictionary = (st.get("lignes", {}) as Dictionary).get(ligne, {})
	if a.has(genre):
		return a[genre]
	for q in [secteur, village]:
		var b: Dictionary = (st.get("secteurs", {}) as Dictionary).get(q, {})
		if b.has(genre):
			return b[genre]
	return []


## Lignes dont la cabine pose elle-même ses logos (classe propre à la ligne) : rien à ajouter.
static func a_part(ligne: String) -> bool:
	return ligne in (_lire().get("a_part", []) as Array)


## Couleurs de la caisse lues sur la photo qui montre le logo (« #caisse#liseré#toit »), ou "" : pour une ligne sans
## livrée dans sa station ; un logo blanc se lit ainsi sur la caisse sombre qu'il a en vrai.
static func caisse(ligne: String) -> String:
	return String((_lire().get("caisses", {}) as Dictionary).get(ligne, ""))


static func _matiere(feuille: String, mode: int) -> ShaderMaterial:
	var k: String = "%s|%d" % [feuille, mode]
	_verrou.lock()
	var m: ShaderMaterial = _matieres.get(k)
	_verrou.unlock()
	if m != null:
		return m
	var image: Texture2D = load("res://logos/%s.png" % feuille)
	m = FilPrincipal.demander(func() -> ShaderMaterial:
		if _nuanceur == null:
			_nuanceur = Shader.new()
			_nuanceur.code = CODE
		var n: ShaderMaterial = ShaderMaterial.new()
		n.shader = _nuanceur
		n.resource_name = "logos_" + feuille
		n.set_shader_parameter("feuille", image)
		n.set_shader_parameter("lueur", 0.9 if mode == LUMINEUX else 0.0)
		return n)
	_verrou.lock()
	if _matieres.has(k):
		m = _matieres[k]
	else:
		_matieres[k] = m
	_verrou.unlock()
	return m


## Une face : [logo, centre, normale, largeur, haut (facultatif)]. Rend false si le logo n'existe pas.
static func _face(st: Array, f: Array) -> bool:
	var r: Array = _lire()["logos"].get(String(f[0]), [])
	if r.size() != 5:
		return false
	var dim: Array = _lire()["images"][r[0]]
	var t: Vector2 = taille(String(f[0]), float(f[3]))
	var z: Vector3 = (f[2] as Vector3).normalized()
	var haut: Vector3 = f[4] if f.size() > 4 else (Vector3.UP if absf(z.y) < 0.95 else Vector3.FORWARD)
	var x: Vector3 = haut.cross(z).normalized() * t.x * 0.5
	var y: Vector3 = z.cross(x).normalized() * t.y * 0.5
	var u0: float = float(r[1]) / float(dim[0])
	var u1: float = float(r[1] + r[3]) / float(dim[0])
	var v0: float = float(r[2]) / float(dim[1])
	var v1: float = float(r[2] + r[4]) / float(dim[1])
	var n: int = (st[0] as PackedVector3Array).size()
	for c in [[-1.0, 1.0, u0, v0], [1.0, 1.0, u1, v0], [1.0, -1.0, u1, v1], [-1.0, -1.0, u0, v1]]:
		st[0].append((f[1] as Vector3) + x * float(c[0]) + y * float(c[1]))
		st[1].append(z)
		st[2].append(Vector2(c[2], c[3]))
		st[3].append(Vector2(u0 + u1 - float(c[2]), c[3]))
	for i in [0, 1, 2, 0, 2, 3]:
		st[4].append(n + i)
	return true


static func poser(parent: Node3D, logo: String, centre: Vector3, normale: Vector3, largeur: float,
		haut: Vector3 = Vector3.ZERO, portee: float = PORTEE, mode: int = ORDINAIRE) -> MeshInstance3D:
	var f: Array = [logo, centre, normale, largeur]
	if haut != Vector3.ZERO:
		f.append(haut)
	return poser_groupe(parent, [f], portee, mode)


## Plusieurs logos en un seul maillage (une surface par image : une ou deux). Maillage partagé par tous les véhicules qui
## portent la même liste. null si aucun logo n'est connu.
static func poser_groupe(parent: Node3D, faces: Array, portee: float = PORTEE, mode: int = ORDINAIRE) -> MeshInstance3D:
	var cle: String = "%s|%d" % [str(faces), mode]
	_verrou.lock()
	var am: ArrayMesh = _maillages.get(cle)
	_verrou.unlock()
	if am == null:
		var par_image: Dictionary = {}
		for f in faces:
			var r: Array = _lire()["logos"].get(String(f[0]), [])
			if r.is_empty():
				continue
			if not par_image.has(r[0]):
				par_image[r[0]] = [PackedVector3Array(), PackedVector3Array(), PackedVector2Array(), PackedVector2Array(), PackedInt32Array()]
			_face(par_image[r[0]], f)
		if par_image.is_empty():
			return null
		am = ArrayMesh.new()
		for k in par_image:
			var st: Array = par_image[k]
			var a: Array = []
			a.resize(Mesh.ARRAY_MAX)
			a[Mesh.ARRAY_VERTEX] = st[0]
			a[Mesh.ARRAY_NORMAL] = st[1]
			a[Mesh.ARRAY_TEX_UV] = st[2]
			a[Mesh.ARRAY_TEX_UV2] = st[3]
			a[Mesh.ARRAY_INDEX] = st[4]
			am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
			am.surface_set_material(am.get_surface_count() - 1, _matiere(k, mode))
		_verrou.lock()
		if _maillages.has(cle):
			am = _maillages[cle]
		else:
			_maillages[cle] = am
		_verrou.unlock()
	return _instance(parent, am, portee)


# --- pose sur un véhicule -------------------------------------------------------------------------------------------
# L'emplacement relevé sur la photo (« bout », « flanc », « vitre_bout »…) est cherché sur la surface même du modèle, par
# lancer de rayons depuis dehors : panneau plein ou vitre, largeur droite, bombé. Vaut pour tous les modèles de caisse.

const PAS: float = 0.02
const SAUT: float = 0.03       # au-delà, une autre pièce (pare-chocs, porte-skis) : la face s'arrête là


## Surfaces visibles sous `racine` : [TriangleMesh, vers le repère de la racine, son inverse, fins de surface, vitrée ?, vantail ou null, couleurs].
static func _relief(racine: Node3D, vantaux: Array) -> Array:
	var res: Array = []
	var pile: Array = [[racine, Transform3D.IDENTITY, null]]
	while not pile.is_empty():
		var e: Array = pile.pop_back()
		var n: Node = e[0]
		var vt: Node3D = n if n in vantaux else e[2]
		for c in n.get_children():
			if c is Node3D and (c as Node3D).visible and not c.has_meta("logos") and not c.has_meta("numero_format"):
				pile.append([c, (e[1] as Transform3D) * (c as Node3D).transform, vt])
		if not (n is MeshInstance3D) or (n as MeshInstance3D).mesh == null:
			continue
		var m: Mesh = (n as MeshInstance3D).mesh
		var tm: TriangleMesh = m.generate_triangle_mesh()
		if tm == null:
			continue
		tm.set_meta("boite", m.get_aabb())
		var fins: PackedInt32Array = PackedInt32Array()
		var claires: Array = []
		var couleurs: PackedColorArray = PackedColorArray()
		var total: int = 0
		for i in range(m.get_surface_count()):
			var nb: int = 0
			if m is ArrayMesh:
				nb = (m as ArrayMesh).surface_get_array_index_len(i)
				if nb == 0:
					nb = (m as ArrayMesh).surface_get_array_len(i)
			total += nb / 3
			fins.append(total)
			var mat: Material = (n as MeshInstance3D).material_override
			if mat == null:
				mat = (n as MeshInstance3D).get_surface_override_material(i)
			if mat == null:
				mat = m.surface_get_material(i)
			couleurs.append((mat as BaseMaterial3D).albedo_color if mat is BaseMaterial3D else Color.GRAY)
			claires.append(mat is BaseMaterial3D and (mat as BaseMaterial3D).transparency == BaseMaterial3D.TRANSPARENCY_ALPHA)
		res.append([tm, e[1], (e[1] as Transform3D).affine_inverse(), fins, claires, vt, couleurs])
	return res


## Première surface touchée : [point, normale, vitrée, vantail, couleur], ou vide.
static func _toucher(relief: Array, de: Vector3, dir: Vector3) -> Array:
	var mieux: Array = []
	var d0: float = INF
	for r in relief:
		var inv: Transform3D = r[2]
		var h: Dictionary = (r[0] as TriangleMesh).intersect_ray(inv * de, (inv.basis * dir).normalized())
		if h.is_empty():
			continue
		var p: Vector3 = (r[1] as Transform3D) * (h["position"] as Vector3)
		var d: float = (p - de).dot(dir)
		if d < 0.0 or d >= d0:
			continue
		var nn: Vector3 = (inv.basis.transposed() * (h["normal"] as Vector3)).normalized()
		if nn.dot(dir) > 0.0:
			nn = -nn
		var k: int = 0
		while k < (r[3] as PackedInt32Array).size() - 1 and int(h.get("face_index", 0)) >= r[3][k]:
			k += 1
		d0 = d
		mieux = [p, nn, bool(r[4][k]) if k < (r[4] as Array).size() else false, r[5], r[6][k] if k < (r[6] as PackedColorArray).size() else Color.GRAY]
	return mieux


## Suite de points droits le long de `pas_v` : [début, fin, vitrée] par tronçon continu de même genre.
static func _troncons(relief: Array, o: Vector3, axe: Vector3, dir: Vector3, a: float, b: float, melange: bool, teinte: bool = false) -> Array:
	var res: Array = []
	var avant: Array = []
	var t: float = a
	while t <= b:
		var h: Array = _toucher(relief, o + axe * t, dir)
		if h.is_empty() or -(h[1] as Vector3).dot(dir) < 0.75:
			avant = []
		else:
			var suite: bool = not avant.is_empty() and absf(((h[0] as Vector3) - (avant[0] as Vector3)).dot(dir)) < SAUT \
				and (melange or h[2] == avant[2]) and (not teinte or _ecart(h[4], avant[4]) < 0.2)
			if suite:
				res[-1][1] = t
			else:
				res.append([t, t, h[2]])
			avant = h
		t += PAS
	return res


## Pose les logos relevés `liste_` = [[logo, où, largeur], …] sur la caisse `cab`. `cote_porte` : signe de x des portes.
## `vantaux` : nœuds des portes (un logo qui tombe dessus est leur enfant). Rend le nombre de faces posées.
static func habiller(cab: Node3D, liste_: Array, vantaux: Array = [], miroir: bool = false, cote_porte: float = 1.0,
		deux_flancs: bool = false) -> int:
	var relief: Array = _relief(cab, vantaux)
	if relief.is_empty():
		return 0
	var bb: AABB = AABB()
	for i in range(relief.size()):
		var f: PackedVector3Array = (relief[i][0] as TriangleMesh).get_faces()
		var b: AABB = AABB(f[0], Vector3.ZERO)
		for k in range(0, f.size(), 7):
			b = b.expand(f[k])
		b = (relief[i][1] as Transform3D) * b
		bb = b if i == 0 else bb.merge(b)
	# une même face : une pile de rangées (« _haut », rien, « _bas »), chacune de gauche à droite ; sur la vitre, chaque
	# logo a sa place à lui
	var groupes: Dictionary = {}
	for p in liste_:
		var ou: String = p[1]
		if miroir:                        # (véhicule retourné par la ligne : gauche et droite de qui regarde s'échangent)
			ou = ou.left(-2) + "_d" if ou.ends_with("_g") else (ou.left(-2) + "_g" if ou.ends_with("_d") else ou)
		var pile_: bool = not ou.begins_with("vitre_") and not ou.begins_with("porte")
		var cle: String = ("bout_av" if ou.contains("_av") else ("bout_ar" if ou.contains("_ar") else ou.get_slice("_", 0))) if pile_ else ou
		if not groupes.has(cle):
			groupes[cle] = [[], [], []]
		var rang: int = 1 if not pile_ else (0 if ou.contains("_haut") else (2 if ou.contains("_bas") else 1))
		var cote: int = 0 if not pile_ else (-1 if ou.ends_with("_g") else (1 if ou.ends_with("_d") else 0))
		groupes[cle][rang].append([p[0], cote, p[2]])
	var tas: Dictionary = {}          # [nœud, image] → tableaux du maillage
	var poses: int = 0
	for ou in groupes:
		var rangs: Array = (groupes[ou] as Array).filter(func(r: Array) -> bool: return not r.is_empty())
		for r in rangs:
			(r as Array).sort_custom(func(a: Array, b: Array) -> bool: return a[1] < b[1])
		var dirs: Array = []
		var base: String = String(ou).trim_prefix("vitre_")
		if base.begins_with("bout"):
			if not base.contains("_ar"): dirs.append(Vector3(0, 0, 1))
			if not base.contains("_av"): dirs.append(Vector3(0, 0, -1))
		elif base.begins_with("flanc"):
			dirs.append(Vector3(cote_porte, 0, 0))
			if deux_flancs:
				dirs.append(Vector3(-cote_porte, 0, 0))
		elif base.begins_with("porte"):
			dirs.append(Vector3(-cote_porte, 0, 0))
		else:
			continue
		for dir in dirs:
			if _sur_une_face(relief, bb, cab, dir, String(ou), rangs, tas, 0.62 if deux_flancs else 0.0):
				for r in rangs:
					poses += (r as Array).size()
	_mailler(tas, PORTEE)
	return poses


static func _mailler(tas: Dictionary, portee: float) -> void:
	for k in tas:
		var st: Array = tas[k]
		var a: Array = []
		a.resize(Mesh.ARRAY_MAX)
		a[Mesh.ARRAY_VERTEX] = st[0]
		a[Mesh.ARRAY_NORMAL] = st[1]
		a[Mesh.ARRAY_TEX_UV] = st[2]
		a[Mesh.ARRAY_TEX_UV2] = st[3]
		a[Mesh.ARRAY_INDEX] = st[4]
		var am: ArrayMesh = ArrayMesh.new()
		am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
		am.surface_set_material(0, _matiere(k[1], ORDINAIRE))
		_instance(k[0], am, portee)


static func _sur_une_face(relief: Array, bb: AABB, cab: Node3D, dir: Vector3, ou: String, rangs: Array, tas: Dictionary, a_cote: float = 0.0) -> bool:
	var droite: Vector3 = Vector3.UP.cross(-dir)       # vers la droite de qui regarde
	var c: Vector3 = bb.get_center()
	var o: Vector3 = c - dir * (absf(bb.size.dot(dir)) * 0.5 + 0.5)
	var demi: float = absf(bb.size.dot(droite)) * 0.5
	if ou.contains("porte"):
		var vantail: float = 0.28 if a_cote == 0.0 else 0.115          # (porte de téléphérique : étroite sur un long flanc)
		o += droite * demi * (vantail if ou.ends_with("_d") else -vantail)
	elif a_cote != 0.0 and ou.contains("flanc"):
		o += droite * demi * a_cote
	elif ou.ends_with("_d"):
		o += droite * demi * 0.4
	elif ou.ends_with("_g"):
		o -= droite * demi * 0.4
	var dh: float = bb.size.y * 0.5
	var bandes: Array = _troncons(relief, o, Vector3.UP, dir, -dh, dh, false, a_cote != 0.0).filter(func(b: Array) -> bool: return b[1] - b[0] > 0.05)
	if bandes.is_empty():
		return false
	# taille voulue de la pile : [largeur, hauteur] par rangée, 12 % d'écart entre logos, 18 % entre rangées
	var dims: Array = []
	var nat: float = 0.0
	var haut: float = 0.0
	for r in rangs:
		var l_r: float = 0.0
		var h_r: float = 0.0
		for p in r:
			var t: Vector2 = taille(p[0], p[2])
			l_r += t.x
			h_r = maxf(h_r, t.y)
		l_r *= 1.0 + 0.12 * ((r as Array).size() - 1)
		dims.append(Vector2(l_r, h_r))
		nat = maxf(nat, l_r)
		haut += h_r * (1.0 if dims.size() == 1 else 1.18)
	var bande: Array = _choisir_bande(bandes, ou, haut)
	var yc: float = (float(bande[0]) + float(bande[1])) * 0.5
	var h_ok: float = (float(bande[1]) - float(bande[0]) + PAS) * 0.86
	# largeur droite de part et d'autre du milieu
	var l: float = 0.0
	for b in _troncons(relief, o + Vector3.UP * yc, droite, dir, -demi, demi, true):
		if b[0] <= PAS and b[1] >= -PAS:
			l = 2.0 * minf(-float(b[0]), float(b[1])) * 0.94
	if l < 0.10:
		return false
	var ech: float = minf(1.0, minf(l / nat, h_ok / haut))
	var y: float = haut * ech * 0.5
	for k in range(rangs.size()):
		var d: Vector2 = dims[k] * ech
		if k > 0:
			y -= d.y * 0.18
		# (rangée d'un seul côté, comme SETAM au-dessus des 3 Vallées : calée sur le bord de la pile)
		var bords: Array = (rangs[k] as Array).map(func(p: Array) -> int: return p[1])
		var x: float = -d.x * 0.5
		if bords.min() > 0:
			x = nat * ech * 0.5 - d.x
		elif bords.max() < 0:
			x = -nat * ech * 0.5
		for p in rangs[k]:
			var t2: Vector2 = taille(p[0], float(p[2]) * ech)
			_calquer(relief, cab, dir, droite, o + Vector3.UP * (yc + y - d.y * 0.5) + droite * (x + t2.x * 0.5), t2, p[0], tas)
			x += t2.x + 0.12 * d.x / (1.0 + 0.12 * ((rangs[k] as Array).size() - 1)) / maxf(1.0, (rangs[k] as Array).size())
		y -= d.y
	return true


## Bande de la face où va le logo : panneau plein sous les vitres, sauf « vitre_ », « _haut » ou panneau trop étroit.
static func _choisir_bande(bandes: Array, ou: String, haut: float) -> Array:
	var vitres: Array = bandes.filter(func(b: Array) -> bool: return b[2])
	var pleins: Array = bandes.filter(func(b: Array) -> bool: return not b[2])
	var longueur: Callable = func(a: Array, b: Array) -> bool: return a[1] - a[0] > b[1] - b[0]
	vitres.sort_custom(longueur)
	pleins.sort_custom(longueur)
	if ou.begins_with("vitre_") and not vitres.is_empty():
		var v: Array = vitres[0]
		return [v[0], minf(v[1], v[0] + maxf(haut / 0.86, 0.2)), true] if ou.contains("_bas") else v
	# (panneaux au-dessus des vitres écartés)
	if not vitres.is_empty():
		pleins = pleins.filter(func(b: Array) -> bool: return b[1] <= vitres[0][1])
	if not pleins.is_empty() and (vitres.is_empty() or (pleins[0][1] - pleins[0][0]) * 0.86 >= haut * 0.65):
		return pleins[0]
	if not vitres.is_empty():
		# caisse vitrée jusqu'en bas : au bas de la vitre, comme sur les photos
		return [vitres[0][0], minf(vitres[0][1], vitres[0][0] + haut / 0.86 + 0.06), true]
	return pleins[0] if not pleins.is_empty() else bandes[0]


## Un logo épousant la surface : quadrillage projeté, ou un seul rectangle si la face est plane à 1,5 mm près.
static func _calquer(relief: Array, cab: Node3D, dir: Vector3, droite: Vector3, centre: Vector3, t: Vector2, logo: String, tas: Dictionary) -> void:
	var r: Array = _lire()["logos"][logo]
	var milieu: Array = _toucher(relief, centre, dir)
	if milieu.is_empty():
		return
	var nx: int = clampi(int(ceilf(t.x / 0.06)), 2, 24)
	var ny: int = clampi(int(ceilf(t.y / 0.06)), 2, 10)
	# (la hauteur du dessin se mesure le long de la face penchée)
	var nm: Vector3 = milieu[1]
	var cy: float = clampf(-nm.dot(dir), 0.7, 1.0)
	var pts: PackedVector3Array = PackedVector3Array()
	var nms: PackedVector3Array = PackedVector3Array()
	var plan: float = 0.0
	for j in range(ny + 1):
		for i in range(nx + 1):
			var q: Vector3 = centre + droite * t.x * (float(i) / nx - 0.5) + Vector3.UP * t.y * cy * (0.5 - float(j) / ny)
			var h: Array = _toucher(relief, q, dir)
			var attendu: Vector3 = q + dir * ((milieu[0] - q).dot(nm) / dir.dot(nm))
			if h.is_empty() or absf(((h[0] as Vector3) - attendu).dot(dir)) > 0.06:
				h = [attendu, nm]
			plan = maxf(plan, absf(((h[0] as Vector3) - (milieu[0] as Vector3)).dot(nm)))
			pts.append((h[0] as Vector3) + (h[1] as Vector3) * 0.001)
			nms.append(h[1])
	# tôle bombée ou pliée : elle dépasse un peu du quadrillage entre deux points ; le logo est levé d'autant (12 mm au plus)
	var leve: float = 0.0
	if plan >= 0.0015:
		for j in range(ny):
			for i in range(nx):
				var id0: int = j * (nx + 1) + i
				var mi_: Vector3 = (pts[id0] + pts[id0 + nx + 2]) * 0.5
				var hm: Array = _toucher(relief, mi_ - dir * 0.5, dir)
				if not hm.is_empty():
					var e: float = ((hm[0] as Vector3) - mi_).dot(hm[1])
					if e < 0.03:
						leve = maxf(leve, e)
		leve = minf(leve + 0.001, 0.012)
		for i in range(pts.size()):
			pts[i] += nms[i] * leve
	# chaque carreau appartient à la pièce qu'il couvre : à cheval sur deux vantaux, le logo se partage quand la porte s'ouvre
	var noeuds: Dictionary = {}        # pièce → ses carreaux
	for j in range(ny):
		for i in range(nx):
			var hc: Array = _toucher(relief, centre + droite * t.x * ((i + 0.5) / nx - 0.5) + Vector3.UP * t.y * cy * (0.5 - (j + 0.5) / ny), dir)
			var piece: Node3D = hc[3] if not hc.is_empty() and hc[3] != null else cab
			if not noeuds.has(piece):
				noeuds[piece] = []
			noeuds[piece].append(Vector2i(i, j))
	var dim: Array = _lire()["images"][r[0]]
	var u0: float = float(r[1]) / float(dim[0])
	var du: float = float(r[3]) / float(dim[0])
	var v0: float = float(r[2]) / float(dim[1])
	var dv: float = float(r[4]) / float(dim[1])
	var plat: bool = plan < 0.0015 and noeuds.size() == 1
	var mx: int = 1 if plat else nx
	var my: int = 1 if plat else ny
	for noeud in noeuds:
		var inv: Transform3D = _vers(noeud, cab).affine_inverse()
		var k: Array = [noeud, r[0]]
		if not tas.has(k):
			tas[k] = [PackedVector3Array(), PackedVector3Array(), PackedVector2Array(), PackedVector2Array(), PackedInt32Array()]
		var st: Array = tas[k]
		var n0: int = (st[0] as PackedVector3Array).size()
		for j in range(my + 1):
			for i in range(mx + 1):
				var id: int = (j * (ny / my)) * (nx + 1) + i * (nx / mx)
				var fu: float = float(i) / mx
				st[0].append(inv * pts[id])
				st[1].append((inv.basis * nms[id]).normalized())
				st[2].append(Vector2(u0 + du * fu, v0 + dv * float(j) / my))
				st[3].append(Vector2(u0 + du * (1.0 - fu), v0 + dv * float(j) / my))
		for q in ([Vector2i.ZERO] if plat else noeuds[noeud]):
			var a: int = n0 + q.y * (mx + 1) + q.x
			for q2 in [a, a + 1, a + mx + 2, a, a + mx + 2, a + mx + 1]:
				st[4].append(q2)


static func _vers(n: Node3D, racine: Node3D) -> Transform3D:
	var t: Transform3D = Transform3D.IDENTITY
	var c: Node = n
	while c != racine and c is Node3D:
		t = (c as Node3D).transform * t
		c = c.get_parent()
	return t


static func _instance(parent: Node3D, am: Mesh, portee: float) -> MeshInstance3D:
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.name = "Logos"
	mi.mesh = am
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.visibility_range_end = portee
	mi.set_meta(MeshMerge.SANS_FUSION, true)
	mi.set_meta("sans_collision", true)
	mi.set_meta("logos", true)
	mi.set_meta("portee_max", portee)
	parent.add_child(mi)
	return mi


# --- pose sur une gare ----------------------------------------------------------------------------------------------
const PAS_Z: float = 0.30
const PAS_Y: float = 0.12
const CONTRASTE: float = 0.30  # écart de couleur sous lequel un logo ne se lit plus sur sa tôle (il n'est alors pas posé)


## Logos relevés d'une gare, posés sur les flancs (« gare_cote », les deux côtés) et sur la face tournée vers la ligne
## (« gare_face ») du carénage `g`, avant sa fusion : dans la plus proche place libre et plate, à côté du nom de la ligne.
## Bande cherchée : de `y0` à `y1`, de `za` à `zb` (repère de `g`). Rend le nombre de logos posés ; ceux qui ne trouvent
## aucune place ne sont pas posés.
static func habiller_gare(g: Node3D, liste_: Array, y0: float, y1: float, za: float, zb: float) -> int:
	var flancs: Array = liste_.filter(func(p: Array) -> bool: return p[1] == "gare_cote")
	var faces: Array = liste_.filter(func(p: Array) -> bool: return p[1] == "gare_face")
	if flancs.is_empty() and faces.is_empty():
		return 0
	var relief: Array = _relief(g, [])
	# seules les pièces qui croisent la bande comptent
	relief = relief.filter(func(r: Array) -> bool:
		var f: PackedVector3Array = (r[0] as TriangleMesh).get_faces()
		var b: AABB = AABB((r[1] as Transform3D) * f[0], Vector3.ZERO)
		for k in range(1, f.size(), 3):
			b = b.expand((r[1] as Transform3D) * f[k])
		return b.position.y < y1 and b.end.y > y0 and b.end.z > minf(za, zb) - 3.0 and b.position.z < maxf(za, zb) + 3.0)
	var textes: Array = _textes_de(g)
	var tas: Dictionary = {}
	var n: int = 0
	var sens: float = signf(zb - za)
	# (rien de plat sur la tôle : en dernier recours sur le vitrage sombre du carénage, comme un autocollant)
	for vitres in [false, true]:
		if n > 0:
			break
		for sx in [-1.0, 1.0]:
			n += _sur_un_mur(relief, g, Vector3(-sx, 0, 0), Vector3(sx * 12.0, 0, (za + zb) * 0.5), absf(zb - za) * 0.5, y0, y1, flancs, tas, textes, 0.0, vitres)
		n += _sur_un_mur(relief, g, Vector3(0, 0, sens), Vector3(0, 0, za - sens * 6.0), 4.0, y0, y1, faces, tas, textes, 0.0, vitres)
		if n == 0 and flancs.is_empty():             # (face sans place plate : sur les flancs, comme les autres gares)
			for sx in [-1.0, 1.0]:
				n += _sur_un_mur(relief, g, Vector3(-sx, 0, 0), Vector3(sx * 12.0, 0, (za + zb) * 0.5), absf(zb - za) * 0.5, y0, y1, faces, tas, textes, 0.0, vitres)
	_mailler(tas, 160.0)
	return n


## Liste d'une gare bâtie en dur, sans carénage : tout va au mur, un même logo une seule fois.
static func en_fronton(liste_: Array) -> Array:
	var l: Array = []
	for e in liste_:
		if not l.any(func(q: Array) -> bool: return q[0] == e[0]):
			l.append([e[0], "fronton", e[2]])
	return l


const MUR_MINI: float = 4.0       # m d'un seul tenant pour porter un logo de fronton (ESTIMÉ)


## Logos relevés « fronton » d'une gare bâtie en dur (téléphérique, 3S, funitel sans halle) : sur le mur tourné vers la ligne
## (`vers_ligne`, repère de `g`), à défaut sur celui du fond, puis sur un côté ; au-dessus de `y0` (tête des gens sur le quai),
## dans la plus proche place libre et plate du milieu. Rend le nombre de logos posés.
static func habiller_fronton(g: Node3D, liste_: Array, vers_ligne: Vector3, y0: float, portee: float = 160.0) -> int:
	var l: Array = liste_.filter(func(p: Array) -> bool: return p[1] == "fronton")
	if l.is_empty():
		return 0
	var relief: Array = _relief(g, [])
	if relief.is_empty():
		return 0
	var bb: AABB = AABB()
	for i in range(relief.size()):
		var b: AABB = (relief[i][1] as Transform3D) * ((relief[i][0] as TriangleMesh).get_meta("boite") as AABB)
		bb = b if i == 0 else bb.merge(b)
	var textes: Array = _textes_de(g)
	var c: Vector3 = bb.get_center()
	var cote: Vector3 = Vector3.UP.cross(vers_ligne)
	for v in [vers_ligne, -vers_ligne, cote, -cote]:
		var tas: Dictionary = {}
		var dehors: Vector3 = Vector3(c.x, 0, c.z) + v * (absf(bb.size.dot(v)) * 0.5 + 2.0)
		var demi: float = minf(absf(bb.size.dot(Vector3.UP.cross(v))) * 0.5, 14.0)
		var n: int = _sur_un_mur(relief, g, -v, dehors, demi, y0, minf(bb.end.y, y0 + 10.0), l, tas, textes, MUR_MINI)
		if n > 0:
			_mailler(tas, portee)
			return n
	return 0


## Boîtes (repère de `g`) des textes déjà écrits sous `g`.
static func _textes_de(g: Node3D) -> Array:
	RemonteeKit.verrou.lock()
	var connus: Dictionary = {}
	for m in RemonteeKit._textes_figes.values():
		connus[m] = true
	RemonteeKit.verrou.unlock()
	var res: Array = []
	var pile: Array = [[g, Transform3D.IDENTITY]]
	while not pile.is_empty():
		var e: Array = pile.pop_back()
		for c in (e[0] as Node).get_children():
			if c is Node3D:
				var t: Transform3D = (e[1] as Transform3D) * (c as Node3D).transform
				pile.append([c, t])
				if c is MeshInstance3D and ((c as MeshInstance3D).mesh in connus or (c as MeshInstance3D).mesh is TextMesh):
					res.append(t * (c as MeshInstance3D).mesh.get_aabb())
	return res


static func _sur_un_mur(relief: Array, g: Node3D, dir: Vector3, o: Vector3, demi: float, y0: float, y1: float, logos: Array, tas: Dictionary, textes: Array = [], mur: float = 0.0, vitres: bool = false) -> int:
	if logos.is_empty():
		return 0
	var droite: Vector3 = Vector3.UP.cross(-dir)
	var nu: int = int(2.0 * demi / PAS_Z) + 1
	var nv: int = int((y1 - y0) / PAS_Y) + 1
	var prof: PackedFloat32Array = PackedFloat32Array()        # profondeur de la tôle ; 1e9 : rien, vitre ou face de biais
	prof.resize(nu * nv)
	var clarte: PackedColorArray = PackedColorArray()          # couleur de la tôle
	clarte.resize(nu * nv)
	# (vitrages opaques des carénages : pas de logo dessus)
	var vitrages: Array = ["vitrage_sombre", "vitre_teintee"].map(func(m: String) -> Color: return (RemonteeKit.mat(m) as StandardMaterial3D).albedo_color)
	for j in range(nv):
		for i in range(nu):
			var h: Array = _toucher(relief, o + droite * (i * PAS_Z - demi) + Vector3.UP * (y0 + j * PAS_Y), dir)
			prof[j * nu + i] = 1e9 if h.is_empty() or h[2] or (not vitres and h[4] in vitrages) or -(h[1] as Vector3).dot(dir) < 0.85 else (h[0] as Vector3).dot(dir)
			clarte[j * nu + i] = Color.GRAY if h.is_empty() else h[4]
	var pris: Array = []                                       # places déjà prises : [i0, i1, j0, j1]
	for b in textes:                                           # noms et panneaux déjà écrits sur ce mur
		var bt: AABB = b
		if absf(bt.size.dot(dir)) > 0.3 or (bt.get_center() - o).dot(dir) > absf(o.dot(dir)):      # (écrit d'un autre côté)
			continue
		var u0: float = (bt.get_center() - o).dot(droite) - absf(bt.size.dot(droite)) * 0.5 + demi
		pris.append([int(floorf(u0 / PAS_Z)), int(ceilf((u0 + absf(bt.size.dot(droite))) / PAS_Z)) + 1,
			int(floorf((bt.position.y - y0) / PAS_Y)), int(ceilf((bt.end.y - y0) / PAS_Y)) + 1])
	var poses: int = 0
	for p in logos:
		var mieux: Array = []
		var tirage: String = ""
		# le tirage relevé d'abord ; s'il ne se lit nulle part sur ce mur, le même logo en sombre ou en blanc
		for q in [p[0]] + ((_lire().get("variantes", {}) as Dictionary).get(p[0], []) as Array):
			var e: Array = (_lire().get("encres", {}) as Dictionary).get(q, [0.5, 0.5, 0.5])
			var encre: Color = Color(e[0], e[1], e[2])
			for k in [1.0, 0.8, 0.62, 0.5]:                         # (un peu plus petit s'il le faut)
				var t: Vector2 = taille(q, float(p[2]) * k)
				var ni: int = int(ceilf((t.x + 0.16) / PAS_Z)) + 1
				var nj: int = int(ceilf((t.y + 0.06) / PAS_Y)) + 1
				for j in range(nv - nj + 1):
					for i in range(nu - ni + 1):
						var note: float = absf(i + ni * 0.5 - nu * 0.5) * PAS_Z + absf(j + nj * 0.5 - nv * 0.5) * PAS_Y * 2.0
						if (not mieux.is_empty() and note >= mieux[0]) \
								or _ecart(clarte[(j + nj / 2) * nu + i + ni / 2], encre) < CONTRASTE \
								or not _libre(prof, clarte, nu, i, ni, j, nj, pris) \
								or (mur > 0.0 and _largeur_mur(prof, nu, i, j + nj / 2) < mur):
							continue
						mieux = [note, i, j, ni, nj, t]
				if not mieux.is_empty():
					break
			if not mieux.is_empty():
				tirage = q
				break
		if mieux.is_empty():
			continue
		pris.append([mieux[1], mieux[1] + mieux[3], mieux[2], mieux[2] + mieux[4]])
		var c: Vector3 = o + droite * ((mieux[1] + (mieux[3] - 1) * 0.5) * PAS_Z - demi) + Vector3.UP * (y0 + (mieux[2] + (mieux[4] - 1) * 0.5) * PAS_Y)
		_calquer(relief, g, dir, droite, c, mieux[5], tirage, tas)
		poses += 1
	return poses


## Largeur d'un seul tenant (m) de la tôle ou du mur à la case (i, j) : un coffre de machinerie n'est pas un mur.
static func _largeur_mur(prof: PackedFloat32Array, nu: int, i: int, j: int) -> float:
	var n: int = 1
	for sens in [-1, 1]:
		var k: int = i + sens
		while k >= 0 and k < nu and absf(prof[j * nu + k] - prof[j * nu + k - sens]) <= 0.05:
			n += 1
			k += sens
	return n * PAS_Z


## Écart de deux couleurs (0 : la même ; 1,7 : noir et blanc).
static func _ecart(a: Color, b: Color) -> float:
	return Vector3(a.r - b.r, a.g - b.g, a.b - b.b).length()


static func _libre(prof: PackedFloat32Array, clarte: PackedColorArray, nu: int, i0: int, ni: int, j0: int, nj: int, pris: Array) -> bool:
	for q in pris:
		if i0 < q[1] and i0 + ni > q[0] and j0 < q[3] and j0 + nj > q[2]:
			return false
	var a: float = INF
	var b: float = -INF
	var ton: Color = clarte[j0 * nu + i0]
	for j in range(j0, j0 + nj):
		for i in range(i0, i0 + ni):
			var d: float = prof[j * nu + i]
			if d > 1e8 or _ecart(clarte[j * nu + i], ton) > 0.12:      # (vitre peinte, toit : une autre pièce)
				return false
			a = minf(a, d)
			b = maxf(b, d)
			if b - a > 0.20:
				return false
			# (marche franche entre deux points voisins ; les lames d'un bardage, 2 à 3 cm, passent)
			if i > i0 and absf(d - prof[j * nu + i - 1]) > 0.05:
				return false
	return true
