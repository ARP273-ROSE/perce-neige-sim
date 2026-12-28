class_name LivreeMidi
## Livrée des cabines du téléphérique de l'Aiguille du Midi (caisse trapèze, deux tronçons), d'après photographies :
## caisse presque noire, liseré rouge sous la bande d'inscription et aux arêtes (couleurs de la teinte de la ligne) ;
## sur les deux longs côtés, sous les vitres, « AIGUILLE DU MIDI » en grandes capitales blanches, l'altitude du bas à
## gauche et celle du sommet à droite, plus petites ; « CHAMONIX » en blanc sur les deux bouts ; jupe basse et dessous
## décorés d'une paroi rocheuse et neigeuse dessinée ici (bruit : rochers gris et névés — rien de pris à une photo, aucun
## logo). Ajoutée par le moteur, que la caisse vienne du modèle 3D (cabine_midi) ou du dessin : la part des inscriptions
## et du décor qui se trouve sur un vantail est posée dans le vantail et glisse avec lui à l'ouverture.
## Texte : maillages de texte figés (RemonteeKit.texte_fige, partagés par texte) ; décor : une seule texture et deux
## maillages pour toutes les cabines — aucune SubViewport.
## Cotes (caisse trapèze de VehiculeRemontee._maillage_cabine) : flanc à x = ±1,52 m, bande sous les vitres de 1,86 à
## 2,30 m sous le toit, liseré de 2,30 à 2,37, jupe jusqu'à 2,70 ; baie de porte |z| < 0,28 × 2,64 m. Tailles des
## lettres ESTIMÉES d'après photo.

const X_FLANC: float = 1.52
const Z_BOUT: float = 2.815
const Z_BAIE: float = 0.28 * (2.80 - 0.16)
const DX_VANTAIL: float = 0.03            # vantaux dessinés 3 cm hors de la caisse
const Y_TEXTE: float = -2.07
const Y_ALT: float = -2.13
const BLANC: Color = Color(0.95, 0.95, 0.93)
const ALT_SOMMET: String = "3842 m"
const ALT_PLAN: String = "2317 m"            # gare du Plan de l'Aiguille (altitude publiée)
## Caisse du modèle 3D (cabine_midi, vantaux mobiles sur la face x−, VehiculeRemontee) : vantail fermé de |z| = 0 à
## 1,33 m, face extérieure à x = −1,308 ; caisse derrière les vantaux ouverts à x = −1,240 (cotes de m38_midi_propre.py).
const Z_VANTAIL_MODELE: float = 1.33
const X_VANTAIL_MODELE: float = 1.308 + 0.012
const X_CAISSE_MODELE: float = 1.240 + 0.004

static var _verrou: Mutex = Mutex.new()
static var _tex_roche: ImageTexture = null
static var _mat_roche: StandardMaterial3D = null
static var _mailles: Dictionary = {}         # "fixe", 1.0, -1.0 -> ArrayMesh du décor


## Altitudes à afficher pour une ligne (vide : pas de livrée de l'Aiguille du Midi). 1er tronçon : celles des photos
## (1030 m, 3842 m) ; 2e tronçon : altitude de sa gare aval (Plan de l'Aiguille) et le sommet.
static func altitudes(lg: Node, teinte_: String) -> PackedStringArray:
	if not VehiculeRemontee.est_trapeze(teinte_) or not String(lg.name).contains("aiguille"):
		return PackedStringArray()
	# (2e tronçon, part du Plan de l'Aiguille : altitude publiée de la gare, 2317 m — les données de la ligne donnent
	# celle du relevé, 2304 m)
	var a: float = float(lg.get("altitude_aval"))
	var bas: String = ALT_PLAN if a >= 1500.0 or (a <= 0.0 and String(lg.name).contains("aiguille_du_midi")) else "1030 m"
	return PackedStringArray([bas, ALT_SOMMET])


## `kx` : largeur de la caisse rapportée à celle du dessin (caisse du modèle, plus étroite : VehiculeRemontee.demi_largeur_tph
## / 1,52) — inscriptions et décor posés dans un nœud resserré d'autant en travers, lettres des bouts à leur largeur.
## `vantaux_modele` (caisse du modèle) : sz -> nœud du vantail de la face x− (repère de la caisse, vantail fermé) ; les
## lettres de ce flanc qui tombent sur un vantail fermé y sont posées et glissent avec lui, les autres collées à la caisse,
## derrière les vantaux ouverts (cachées par eux).
static func poser(cab: Node3D, vantaux: Dictionary, alt: PackedStringArray, miroir: bool, kx: float = 1.0,
		vantaux_modele: Dictionary = {}) -> void:
	if not is_equal_approx(kx, 1.0):
		var n: Node3D = Node3D.new()
		n.name = "Livree"
		n.scale = Vector3(kx, 1.0, 1.0)
		cab.add_child(n)
		cab = n
	var police: Font = PolicesJeu.grasse()
	var w_ref: float = police.get_string_size("AIGUILLE DU MIDI", HORIZONTAL_ALIGNMENT_LEFT, -1, 80).x
	var px: float = minf(0.0042, 3.5 / maxf(w_ref, 1.0))
	for face in [1.0, -1.0]:
		_texte_flanc(cab, vantaux, face, "AIGUILLE DU MIDI", 0.0, Y_TEXTE, px, miroir, vantaux_modele, kx)
		_texte_flanc(cab, vantaux, face, alt[0], -2.05, Y_ALT, 0.0017, miroir, vantaux_modele, kx)
		_texte_flanc(cab, vantaux, face, alt[1], 2.05, Y_ALT, 0.0017, miroir, vantaux_modele, kx)
	for sz in [1.0, -1.0]:
		var l: MeshInstance3D = RemonteeKit.texte_fige(cab, "CHAMONIX", 80, 0.0034, BLANC, HORIZONTAL_ALIGNMENT_CENTER, true)
		l.visibility_range_end = 120.0
		l.position = Vector3(0, Y_TEXTE, sz * Z_BOUT)
		l.rotation.y = 0.0 if sz > 0.0 else PI
		l.scale = Vector3((-1.0 if miroir else 1.0) / kx, 1, 1)
	_decor(cab, vantaux, not vantaux_modele.is_empty(), kx)


## Texte d'un flanc (face x = ±X_FLANC), centré à l'abscisse de lecture `t_c` (m, vers la droite du lecteur) : coupé
## aux bords des vantaux, chaque morceau dans la pièce qui le porte (lettre rangée d'après son milieu).
static func _texte_flanc(cab: Node3D, vantaux: Dictionary, face: float, texte: String, t_c: float, y: float, px: float,
		miroir: bool, modele: Dictionary = {}, kx: float = 1.0) -> void:
	var police: Font = PolicesJeu.grasse()
	var lg = func(s: String) -> float: return police.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, 80).x * px
	var dir: float = -1.0 if face > 0.0 else 1.0       # z croît vers la droite du lecteur sur la face x−
	var w: float = lg.call(texte)
	var t0: float = t_c - w * 0.5
	# morceaux : [début, fin (indices), pièce] ; pièce : 0 caisse, ±1 vantail
	var morceaux: Array = []
	for i in range(texte.length()):
		var ta: float = t0 + float(lg.call(texte.substr(0, i)))
		var tb: float = t0 + float(lg.call(texte.substr(0, i + 1)))
		var z: float = dir * (ta + tb) * 0.5
		var piece: float = 0.0
		# (au vantail dès que la lettre entre dans la baie : le vantail, 3 cm devant la caisse, cachait la moitié d'une
		# lettre restée sur la caisse — « AIGU ILLE »)
		if not vantaux.is_empty() and minf(absf(ta), absf(tb)) < Z_BAIE:
			piece = 1.0 if z > 0.0 else -1.0
		elif not modele.is_empty() and face < 0.0 and absf(z) < Z_VANTAIL_MODELE:
			piece = 1.0 if z > 0.0 else -1.0
		if not morceaux.is_empty() and float(morceaux[-1][2]) == piece:
			morceaux[-1][1] = i + 1
		else:
			morceaux.append([i, i + 1, piece])
	for m in morceaux:
		var s: String = texte.substr(int(m[0]), int(m[1]) - int(m[0]))
		if s.strip_edges().is_empty():
			continue
		# (calé par son début, à l'avance des lettres qui précèdent : centré sur sa propre largeur, un morceau qui
		# commence par une lettre étroite s'écartait de son voisin — « AIGU ILLE »)
		var tc: float = t0 + float(lg.call(texte.substr(0, int(m[0]))))
		var z2: float = dir * tc
		var piece2: float = m[2]
		var parent: Node3D = cab
		var x: float = face * (X_FLANC + 0.015)
		var rot: float = PI * 0.5 * face
		var sx: float = 1.0
		if not modele.is_empty() and face < 0.0:
			# caisse du modèle (repère resserré de kx en travers ; vantail : repère de la caisse, non resserré)
			x = -X_CAISSE_MODELE / kx
			if piece2 != 0.0:
				parent = modele[piece2]
				x = -X_VANTAIL_MODELE
		elif piece2 != 0.0:
			# vantail : face x+ (vantaux[sz][0]) ; face x− : le vantail en miroir (vantaux[sz][1]), repère retourné en x
			parent = (vantaux[piece2] as Array)[0 if face > 0.0 else 1]
			x = X_FLANC + DX_VANTAIL + 0.015
			rot = PI * 0.5
			sx = 1.0 if face > 0.0 else -1.0
		var l: MeshInstance3D = RemonteeKit.texte_fige(parent, s, 80, px, BLANC, HORIZONTAL_ALIGNMENT_LEFT, true)
		l.visibility_range_end = 120.0
		l.position = Vector3(x, y, z2)
		l.rotation.y = rot
		if miroir:
			sx = -sx
		if sx < 0.0:
			l.scale = Vector3(-1, 1, 1)


# --- décor de paroi rocheuse ------------------------------------------------------------

## Jupe (sous le liseré) et dessous : rangées [y, demi-largeur x, demi-longueur z du plat] de la caisse trapèze.
const JUPE: Array = [[-2.37, 1.50, 2.56], [-2.58, 1.416, 2.392], [-2.62, 1.40, 2.36], [-2.70, 1.30, 2.28]]
const Y_BAS_VANTAIL: float = -2.58
const ECART: float = 0.012


## Caisse du modèle (jupe et dessous redessinés, Cimes-modeles/outils/m38_midi_propre.py) : le dessous seul, à ses cotes ;
## les bandes de jupe de la caisse dessinée y passaient à travers les flancs.
static func _decor(cab: Node3D, vantaux: Dictionary, modele: bool = false, kx: float = 1.0) -> void:
	var mat: StandardMaterial3D = _materiau()
	if modele:
		var md: MeshInstance3D = MeshInstance3D.new()
		md.name = "DecorRoche"
		md.mesh = _maille_dessous()
		md.scale.x = 1.0 / kx
		md.material_override = mat
		cab.add_child(md)
		return
	var mf: MeshInstance3D = MeshInstance3D.new()
	mf.name = "DecorRoche"
	mf.mesh = _maille("fixe", vantaux.is_empty())
	mf.material_override = mat
	cab.add_child(mf)
	for sz in vantaux.keys():
		for k in range(2):
			var mv: MeshInstance3D = MeshInstance3D.new()
			mv.mesh = _maille(sz, false)
			mv.material_override = mat
			mv.set_meta(MeshMerge.SANS_FUSION, true)
			((vantaux[sz] as Array)[k] as Node3D).add_child(mv)


static func _maille_dessous() -> ArrayMesh:
	_verrou.lock()
	var am: ArrayMesh = _mailles.get("dessous")
	_verrou.unlock()
	if am != null:
		return am
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_quad(st, [Vector3(1.22, -2.706, -2.03), Vector3(-1.175, -2.706, -2.03), Vector3(-1.175, -2.706, 2.03), Vector3(1.22, -2.706, 2.03)], Vector3.DOWN)
	am = st.commit()
	_verrou.lock()
	_mailles["dessous"] = am
	_verrou.unlock()
	return am


static func _maille(cle: Variant, sans_vantaux: bool) -> ArrayMesh:
	var k: String = str(cle) + ("|plein" if sans_vantaux else "")
	_verrou.lock()
	var am: ArrayMesh = _mailles.get(k)
	_verrou.unlock()
	if am != null:
		return am
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	if str(cle) == "fixe":
		for i in range(JUPE.size() - 1):
			var a: Array = JUPE[i]
			var b: Array = JUPE[i + 1]
			var haut_vantail: bool = not sans_vantaux and float(a[0]) >= Y_BAS_VANTAIL - 0.001 and float(b[0]) >= Y_BAS_VANTAIL - 0.001
			for f in [1.0, -1.0]:
				# flancs (x = ±) : la baie des vantaux laissée aux vantaux sur leur hauteur
				var plages: Array = [[-1.0, 1.0]]
				if haut_vantail:
					plages = [[-1.0, -Z_BAIE], [Z_BAIE, 1.0]]
				for pl in plages:
					_bande_flanc(st, a, b, f, float(pl[0]), float(pl[1]), 0.0)
				# bouts (z = ±)
				_bande_bout(st, a, b, f)
		# dessous
		var r: Array = JUPE[JUPE.size() - 1]
		var y: float = float(r[0]) - ECART
		var xa: float = float(r[1]) - 0.02
		var za: float = float(r[2])
		_quad(st, [Vector3(xa, y, -za), Vector3(-xa, y, -za), Vector3(-xa, y, za), Vector3(xa, y, za)], Vector3.DOWN)
	else:
		# vantail sz (face x+, repère du vantail) : partie de la baie sur la hauteur du vantail
		var sz: float = float(cle)
		for i in range(JUPE.size() - 1):
			var a2: Array = JUPE[i]
			var b2: Array = JUPE[i + 1]
			if float(b2[0]) < Y_BAS_VANTAIL - 0.001:
				continue
			_bande_flanc(st, a2, b2, 1.0, minf(0.0, sz * Z_BAIE), maxf(0.0, sz * Z_BAIE), DX_VANTAIL)
	am = st.commit()
	_verrou.lock()
	_mailles[k] = am
	_verrou.unlock()
	return am


## Bande de jupe d'un flanc entre deux rangées, de z0 à z1 (en mètres, bornés au plat de chaque rangée ; ±1 : bout du
## plat) ; dx : décalage hors de la caisse (vantaux).
static func _bande_flanc(st: SurfaceTool, a: Array, b: Array, f: float, z0: float, z1: float, dx: float) -> void:
	var za0: float = float(a[2]) * z0 if absf(z0) == 1.0 else z0
	var za1: float = float(a[2]) * z1 if absf(z1) == 1.0 else z1
	var zb0: float = float(b[2]) * z0 if absf(z0) == 1.0 else z0
	var zb1: float = float(b[2]) * z1 if absf(z1) == 1.0 else z1
	var xa: float = f * (float(a[1]) + ECART + dx)
	var xb: float = f * (float(b[1]) + ECART + dx)
	var n: Vector3 = Vector3(f * (float(a[0]) - float(b[0])), float(a[1]) - float(b[1]), 0).normalized()
	_quad(st, [Vector3(xa, a[0], za0), Vector3(xa, a[0], za1), Vector3(xb, b[0], zb1), Vector3(xb, b[0], zb0)], n)


static func _bande_bout(st: SurfaceTool, a: Array, b: Array, f: float) -> void:
	var ra: float = 0.16
	var xa: float = float(a[1]) - ra
	var xb: float = float(b[1]) - ra
	var za: float = f * (float(a[2]) + ra + ECART)
	var zb: float = f * (float(b[2]) + ra + ECART)
	var n: Vector3 = Vector3(0, float(a[2]) - float(b[2]), f * (float(a[0]) - float(b[0]))).normalized()
	_quad(st, [Vector3(-xa, a[0], za), Vector3(xa, a[0], za), Vector3(xb, b[0], zb), Vector3(-xb, b[0], zb)], n)


## Quadrilatère, deux faces visibles (matériau sans élimination), UV planes : u le long de la caisse, v en hauteur.
static func _quad(st: SurfaceTool, q: Array, n: Vector3) -> void:
	for i in [0, 1, 2, 0, 2, 3]:
		var p: Vector3 = q[i]
		st.set_normal(n)
		if absf(n.y) > 0.9:
			st.set_uv(Vector2(p.z / 4.0, p.x / 4.0))
		elif absf(n.x) > absf(n.z):
			st.set_uv(Vector2(p.z / 4.0, -p.y / 0.66))
		else:
			st.set_uv(Vector2(p.x / 4.0 + 0.37, -p.y / 0.66))
		st.add_vertex(p)


static func _materiau() -> StandardMaterial3D:
	_verrou.lock()
	var m: StandardMaterial3D = _mat_roche
	_verrou.unlock()
	if m != null:
		return m
	var roche: ImageTexture = _texture_roche()
	m = FilPrincipal.demander(func() -> StandardMaterial3D:
		var mr: StandardMaterial3D = StandardMaterial3D.new()
		mr.albedo_texture = roche
		mr.roughness = 0.85
		mr.cull_mode = BaseMaterial3D.CULL_DISABLED
		mr.texture_repeat = true
		return mr)
	_verrou.lock()
	if _mat_roche == null:
		_mat_roche = m
	else:
		m = _mat_roche
	_verrou.unlock()
	return m


## Paroi rocheuse et névés, dessinés au bruit (aucune image source) : rochers gris en plaques, fissures sombres, neige
## accrochée sur les replats (plus fréquente vers le haut de la texture).
static func _texture_roche() -> ImageTexture:
	var W: int = 256
	var H: int = 128
	var img: Image = Image.create(W, H, false, Image.FORMAT_RGBA8)
	var n1: FastNoiseLite = FastNoiseLite.new()
	n1.seed = 3842
	n1.frequency = 0.018
	n1.fractal_octaves = 4
	var n2: FastNoiseLite = FastNoiseLite.new()
	n2.seed = 1030
	n2.noise_type = FastNoiseLite.TYPE_CELLULAR
	n2.frequency = 0.022
	n2.cellular_return_type = FastNoiseLite.RETURN_DISTANCE2_SUB
	var n3: FastNoiseLite = FastNoiseLite.new()
	n3.seed = 77
	n3.frequency = 0.03
	n3.fractal_octaves = 3
	for y in range(H):
		for x in range(W):
			# (bruit pris sur un tore : la texture se répète sans couture)
			var ax: float = TAU * x / W
			var ay: float = TAU * y / H
			var u: float = cos(ax) * 40.0
			var v: float = sin(ax) * 40.0
			var w2: float = cos(ay) * 20.0
			var h: float = n1.get_noise_3d(u, v, w2 + sin(ay) * 20.0)
			var c: float = n2.get_noise_3d(u, v, w2 + sin(ay) * 20.0)
			var g: float = clampf(0.42 + 0.30 * h, 0.15, 0.75)
			if c > -0.15:
				g *= 0.55                        # fissures
			var col: Color = Color(g * 1.04, g * 0.98, g * 0.92)          # granit gris-brun
			var neige: float = n3.get_noise_3d(u, v, w2 + sin(ay) * 20.0) + 0.25 * (1.0 - float(y) / H) - 0.12
			if neige > 0.08 and c <= -0.15:
				col = Color(0.92, 0.93, 0.96).lerp(col, clampf(0.25 - (neige - 0.08) * 2.0, 0.0, 0.25))
			img.set_pixel(x, y, col)
	img.generate_mipmaps()
	var t: ImageTexture = ImageTexture.create_from_image(img)
	_verrou.lock()
	if _tex_roche == null:
		_tex_roche = t
	else:
		t = _tex_roche
	_verrou.unlock()
	return t


# --- intérieur de la caisse du modèle -------------------------------------------------------------

## Intérieur de la caisse du modèle 3D (coque et plancher, à 2,58 m sous le toit) : main
## courante le long des parois et des bouts à 1,05 m du plancher, deux barres de maintien sous le plafond dans le sens
## de la cabine, pupitre du cabinier dans un angle d'un bout (cabines photographiées : main courante sous les vitres,
## pupitre contre le bout). Cotes ESTIMÉES ; hors des places des passagers (VehiculeRemontee._places_passagers).
const Y_PLANCHER: float = -2.58


static func interieur(cab: Node3D, demi_l: float) -> void:
	var n: Node3D = Node3D.new()
	n.name = "Interieur"
	cab.add_child(n)
	# main courante : 5 cm devant la paroi x+ (1,235 m), 10 cm devant la paroi x− (−1,205 m), interrompue dans la baie de porte
	var xi: float = demi_l - 0.13
	var xm: float = demi_l - 0.21
	var y_mc: float = Y_PLANCHER + 1.05
	var zi: float = 2.42
	RemonteeKit.barre(n, Vector3(xi, y_mc, -zi), Vector3(xi, y_mc, zi), 0.02, "acier", 12)
	for z in [-zi, -0.8, 0.8, zi]:
		RemonteeKit.barre(n, Vector3(xi, y_mc, z), Vector3(xi + 0.06, y_mc, z), 0.012, "acier", 8)
	for s in [-1.0, 1.0]:
		RemonteeKit.barre(n, Vector3(-xm, y_mc, s * 1.42), Vector3(-xm, y_mc, s * zi), 0.02, "acier", 12)
		for z in [1.44, zi]:
			RemonteeKit.barre(n, Vector3(-xm, y_mc, s * z), Vector3(-xm - 0.11, y_mc, s * z), 0.012, "acier", 8)
	for sz in [-1.0, 1.0]:
		RemonteeKit.barre(n, Vector3(-xm, y_mc, sz * zi), Vector3(xi, y_mc, sz * zi), 0.02, "acier", 12)
	# barres sous le plafond (y à 2,25 m du plancher), tenues par des pendards
	for sx2 in [-0.45, 0.45]:
		var y_b: float = Y_PLANCHER + 2.25
		RemonteeKit.barre(n, Vector3(sx2, y_b, -2.1), Vector3(sx2, y_b, 2.1), 0.016, "acier", 12)
		for z2 in [-2.0, 0.0, 2.0]:
			RemonteeKit.barre(n, Vector3(sx2, y_b, z2), Vector3(sx2, -0.02, z2), 0.01, "acier", 6)
	# pupitre du cabinier : angle x−, bout z+ (contre le bout, hors des rangées de passagers)
	var xp: float = -(demi_l - 0.26)
	RemonteeKit.boite_en(n, Vector3(0.26, 1.00, 0.24), Vector3(xp, Y_PLANCHER + 0.50, 2.47), "peinture_anthracite")
	var pan: MeshInstance3D = RemonteeKit.boite_en(n, Vector3(0.30, 0.03, 0.30), Vector3(xp, Y_PLANCHER + 1.03, 2.42), "noir_mat")
	pan.rotation.x = -0.45
	for k in range(3):
		RemonteeKit.boite_en(n, Vector3(0.04, 0.02, 0.04), Vector3(xp - 0.08 + 0.08 * k, Y_PLANCHER + 1.06, 2.40), ["feu_vert", "cabine_rouge", "jaune_poulie"][k])
