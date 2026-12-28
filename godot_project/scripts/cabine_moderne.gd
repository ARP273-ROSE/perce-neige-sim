extends RefCounted
## Télécabine débrayable moderne de 8 ou 10 places (Diamond récentes), dessinée d'après photographies (21/12/2026) :
## quatre montants cintrés à la teinte de la cabine, réunis au toit en deux arceaux, grandes vitres fumées, portes à
## cadre noir, plancher en tôle larmée à fentes pour les skis, suspente en caisson et levier de porte à galet.
## Cotes ESTIMÉES sur les photos, à l'échelle de la baie de porte (0,90 m) et d'une banquette de 5 places de 46 cm.
##
## Repère de la caisse (VehiculeRemontee, nœud « Caisse ») : y = 0 à 0,10 m sous le bas de la suspente, plancher vers
## −2,09, dessous à −2,25 (caisson des fentes à −2,345) ; portes vers x+, câble le long de z.
## Maillages partagés par taille, livrée et version (allégée : iPad, page web) ; rien n'est lu d'un fichier.

const NOM: String = "cabine_moderne"
## Première année des cabines de ce dessin : le seuil des sons des télécabines modernes (ESTIMÉ).
const ANNEE: int = SonsRemontees.ANNEE_TCD_MODERNE

## Profil : [y, demi-largeur en travers du câble (10 places), demi-largeur dans le sens du câble].
const PROFIL: Array = [[-2.25, 0.99, 0.72], [-2.05, 1.10, 0.83], [-1.85, 1.21, 0.93], [-1.60, 1.31, 1.01], [-1.25, 1.36, 1.04],
	[-0.80, 1.31, 1.00], [-0.40, 1.22, 0.93], [0.0, 1.10, 0.82], [0.20, 1.02, 0.73], [0.36, 0.97, 0.50]]
const KX_8: float = 0.84                     # caisse de 8 places : une place de moins par banquette
const Y_PL: float = -2.085                   # dessus du plancher
const Y_DESSOUS: float = -2.25
const Y_CAISSON: float = -2.345              # dessous du caisson des fentes : le point le plus bas de la cabine
const Y_TOIT: float = 0.36
const Y_PLAFOND: float = 0.02
const E_MONTANT: float = 0.16                # largeur d'un montant sur chaque face
const Z_PORTE: float = 0.45                  # demi-baie = course d'un vantail
const DEBOITE: float = 0.07
const Y_PORTE: Vector2 = Vector2(-2.03, 0.02)
const X_MARCHE: float = 1.17                 # nez du marchepied : 8 cm du bord du quai en ligne droite
const BANC_Z: float = 0.66
const N_FENTES: int = 9
const FENTE: Vector2 = Vector2(0.16, 0.065)
const A_FENTE: float = 0.58                  # rad, dans le plan du plancher
const Y_TALON: float = -2.30                 # talon des skis, au fond du caisson

## Levier des portes, sur la suspente (repère du véhicule) : axe en travers, galet vers l'arrière, dans un plan
## longitudinal ; il est levé ou rabattu par les deux rampes de la gare (GareTcdModerne) et tient ses deux positions
## par son ressort. ESTIMÉ sur photos : longueur 0,20 m, course du galet 0,16 m.
const LEVIER: Vector3 = Vector3(0.76, -0.72, 0.03)
const LEVIER_L: float = 0.20
const LEVIER_A: float = 0.40
const R_GALET: float = 0.04

static var _cache: Dictionary = {}
static var _verrou: Mutex = Mutex.new()


## Cette ligne a-t-elle ces cabines ? Diamond (Poma) débrayable de 8 ou 10 places, à partir de ANNEE.
static func ligne(l: LigneRemontee) -> bool:
	return VehiculeRemontee.est_diamond(l.famille) and l.annee >= ANNEE and not l.fixe() and not l.pulsee() \
		and l.places_tc() in ([0, 10] if l.famille == "cabine_diamond" else [8, 10]) \
		and not (String(l.name) in VehiculeRemontee.OEUF_LIGNES)


static func est(nom: String) -> bool:
	return nom.begins_with(NOM)


## Clé de la caisse d'un véhicule ("cabine_moderne_8", "cabine_moderne_10").
static func cle(places: int) -> String:
	return NOM + ("_8" if places == 8 else "_10")


static func kx(nom: String) -> float:
	return KX_8 if nom.ends_with("_8") else 1.0


static func cotes(_nom: String) -> Dictionary:
	return {"banc_z": BANC_Z, "dy": 0.0, "ech": Vector3(1.05, 1.0, 1.2)}


## Demi-largeurs de la caisse à la hauteur y (cubique d'Hermite sur PROFIL ; droites au toit, à pans).
static func demi(y: float, k: float = 1.0) -> Vector2:
	var n: int = PROFIL.size()
	var i: int = 0
	while i < n - 2 and y > float(PROFIL[i + 1][0]):
		i += 1
	var a: Array = PROFIL[i]
	var b: Array = PROFIL[i + 1]
	var h: float = float(b[0]) - float(a[0])
	var u: float = clampf((y - float(a[0])) / h, 0.0, 1.0)
	var out: Vector2 = Vector2.ZERO
	for c in [0, 1]:
		var pa: float = a[c + 1]
		var pb: float = b[c + 1]
		if y >= 0.0:
			out[c] = lerpf(pa, pb, u)
			continue
		var u2: float = u * u
		var u3: float = u2 * u
		out[c] = (2.0 * u3 - 3.0 * u2 + 1.0) * pa + (u3 - 2.0 * u2 + u) * _pente(i, c) * h \
			+ (3.0 * u2 - 2.0 * u3) * pb + (u3 - u2) * _pente(i + 1, c) * h
	return Vector2(out.x * k, out.y)


static func _pente(i: int, c: int) -> float:
	var a: Array = PROFIL[maxi(i - 1, 0)]
	var b: Array = PROFIL[mini(i + 1, PROFIL.size() - 1)]
	return (float(b[c + 1]) - float(a[c + 1])) / (float(b[0]) - float(a[0]))


## Fente i (0 : côté portes) : milieu sur le plancher.
static func fente(i: int, k: float) -> Vector3:
	return Vector3(lerpf(0.80, -0.86, float(i) / (N_FENTES - 1)) * k, Y_PL, 0.0)


# --- maillage -----------------------------------------------------------------------------------------------------

## Triangles rangés par matière, normales données vers le dehors (Godot : face avant dans le sens horaire).
class Pile:
	var s: Dictionary = {}

	func tri(m: String, p: Array, n: Array, uv: Array = []) -> void:
		if not s.has(m):
			s[m] = [[], [], []]
		var t: Array = s[m]
		var c: Vector3 = ((p[1] as Vector3) - p[0]).cross((p[2] as Vector3) - p[0])
		var nm: Vector3 = (n[0] as Vector3) + (n[1] as Vector3) + (n[2] as Vector3)
		for k in ([0, 1, 2] if c.dot(nm) < 0.0 else [0, 2, 1]):
			t[0].append(p[k])
			t[1].append((n[k] as Vector3).normalized())
			t[2].append(uv[k] if not uv.is_empty() else Vector2.ZERO)

	## Quadrilatère plan, vu du côté `vers` ; `uv` : coordonnées x, z en mètres.
	func quad(m: String, a: Vector3, b: Vector3, c: Vector3, d: Vector3, vers: Vector3, uv: bool = false) -> void:
		var n: Vector3 = (c - a).cross(d - b)
		if n.length() < 1e-9:
			return
		n = n.normalized() * (1.0 if n.dot(vers) >= 0.0 else -1.0)
		var q: Array = [a, b, c, d]
		for t in [[0, 1, 2], [0, 2, 3]]:
			tri(m, t.map(func(i: int) -> Vector3: return q[i]), [n, n, n],
				t.map(func(i: int) -> Vector2: return Vector2((q[i] as Vector3).x, (q[i] as Vector3).z)) if uv else [])

	## Nappe lissée sur une grille de points ; normales tournées à l'opposé de `centre` (sens −1 : vers lui).
	func nappe(m: String, g: Array, centre: Vector3, sens: float = 1.0) -> void:
		var ni: int = g.size()
		var nj: int = (g[0] as Array).size()
		var nr: Array = []
		for i in range(ni):
			var l: Array = []
			for j in range(nj):
				var du: Vector3 = (g[mini(i + 1, ni - 1)][j] as Vector3) - (g[maxi(i - 1, 0)][j] as Vector3)
				var dv: Vector3 = (g[i][mini(j + 1, nj - 1)] as Vector3) - (g[i][maxi(j - 1, 0)] as Vector3)
				var n: Vector3 = du.cross(dv).normalized()
				l.append(n * (1.0 if n.dot(((g[i][j] as Vector3) - centre) * sens) >= 0.0 else -1.0))
			nr.append(l)
		for i in range(ni - 1):
			for j in range(nj - 1):
				for t in [[[i, j], [i + 1, j], [i + 1, j + 1]], [[i, j], [i + 1, j + 1], [i, j + 1]]]:
					tri(m, t.map(func(e: Array) -> Vector3: return g[e[0]][e[1]]), t.map(func(e: Array) -> Vector3: return nr[e[0]][e[1]]),
						t.map(func(e: Array) -> Vector2: return Vector2((g[e[0]][e[1]] as Vector3).x + (g[e[0]][e[1]] as Vector3).z, (g[e[0]][e[1]] as Vector3).y)))

	func boite(m: String, t: Vector3, c: Vector3, b: Basis = Basis.IDENTITY) -> void:
		for ax in range(3):
			var u: Vector3 = Vector3.ZERO
			var v: Vector3 = Vector3.ZERO
			u[(ax + 1) % 3] = t[(ax + 1) % 3] * 0.5
			v[(ax + 2) % 3] = t[(ax + 2) % 3] * 0.5
			for sg in [-1.0, 1.0]:
				var o: Vector3 = Vector3.ZERO
				o[ax] = sg * t[ax] * 0.5
				quad(m, c + b * (o - u - v), c + b * (o + u - v), c + b * (o + u + v), c + b * (o - u + v), b * o)

	## Barre droite de section l × h (h vers `haut`).
	func barre(m: String, a: Vector3, b: Vector3, l: float, h: float, haut: Vector3 = Vector3.UP) -> void:
		var z: Vector3 = (b - a).normalized()
		var x: Vector3 = haut.cross(z).normalized()
		boite(m, Vector3(l, h, a.distance_to(b)), (a + b) * 0.5, Basis(x, z.cross(x), z))

	## Profilé : contour fermé balayé d'un anneau à l'autre ; faces planes, bouts bouchés sur demande.
	func profile(m: String, anneaux: Array, bouts: bool = false) -> void:
		for i in range(anneaux.size() - 1):
			var a: Array = anneaux[i]
			var b: Array = anneaux[i + 1]
			var o: Vector3 = Vector3.ZERO
			for p in a:
				o += p
			o /= a.size()
			for k in range(a.size()):
				var k2: int = (k + 1) % a.size()
				quad(m, a[k], a[k2], b[k2], b[k], ((a[k] as Vector3) + a[k2]) * 0.5 - o)
		if bouts:
			for e in [[anneaux[0], anneaux[1]], [anneaux[-1], anneaux[-2]]]:
				var r: Array = e[0]
				for k in range(1, r.size() - 1):
					var n: Vector3 = ((r[k] as Vector3) - r[0]).cross((r[k + 1] as Vector3) - r[0])
					n = n.normalized() * (1.0 if n.dot((r[0] as Vector3) - (e[1] as Array)[0]) >= 0.0 else -1.0)
					tri(m, [r[0], r[k], r[k + 1]], [n, n, n])

	func maillage(mats: Callable) -> ArrayMesh:
		var out: ArrayMesh = ArrayMesh.new()
		for m in s:
			var a: Array = []
			a.resize(Mesh.ARRAY_MAX)
			a[Mesh.ARRAY_VERTEX] = PackedVector3Array(s[m][0])
			a[Mesh.ARRAY_NORMAL] = PackedVector3Array(s[m][1])
			if m in ["larmee", "caoutchouc_pastilles", "vitre", "pictos"]:
				a[Mesh.ARRAY_TEX_UV] = PackedVector2Array(s[m][2])
			out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
			var i: int = out.get_surface_count() - 1
			MeshMerge.retenir(out, i, a)
			out.surface_set_material(i, mats.call(m))
		return out


static var _larmee: StandardMaterial3D = null
static var _mats: Dictionary = {}


## Tôle larmée : larmes en relief au pas de 4 cm, alternées à ±45° (texture faite ici, 64 × 64 pour 8 cm).
static func mat_larmee() -> StandardMaterial3D:
	_verrou.lock()
	var deja: StandardMaterial3D = _larmee
	_verrou.unlock()
	return deja if deja != null else FilPrincipal.demander(_larmee_neuve)


static func _larmee_neuve() -> StandardMaterial3D:
	_verrou.lock()
	if _larmee == null:
		var n: int = 64
		var im: Image = Image.create(n, n, false, Image.FORMAT_RGB8)
		for y in range(n):
			for x in range(n):
				var v: float = 0.44
				for q in [[16, 16, 1.0], [48, 16, -1.0], [16, 48, -1.0], [48, 48, 1.0]]:
					var d: Vector2 = Vector2(x + 0.5 - float(q[0]), y + 0.5 - float(q[1]))
					var a: float = (d.x + d.y * float(q[2])) * 0.7071
					var b: float = (d.x * float(q[2]) - d.y) * 0.7071
					var e: float = (a / 14.0) * (a / 14.0) + (b / 4.0) * (b / 4.0)
					if e < 1.0:
						v = 0.72 if b < 0.5 else 0.56
					elif e < 1.5:
						v = 0.34
				im.set_pixel(x, y, Color(v, v, v))
		im.generate_mipmaps()
		_larmee = StandardMaterial3D.new()
		_larmee.resource_name = "tole_larmee"
		_larmee.albedo_texture = ImageTexture.create_from_image(im)
		_larmee.uv1_scale = Vector3(12.5, 12.5, 12.5)
		_larmee.metallic = 0.45
		_larmee.roughness = 0.42
		_larmee.cull_mode = BaseMaterial3D.CULL_DISABLED
	var r: StandardMaterial3D = _larmee
	_verrou.unlock()
	return r


## Matières : « teinte » (montants, arceaux, dessous) est le liseré de la livrée de la ligne ; « vitre » le vitrage fumé.
static func matiere(m: String, fam: String = "", teinte: String = "") -> Material:
	match m:
		"teinte":
			return VehiculeRemontee._mat_cabine("liseré", fam, teinte)
		"vitre":
			return _mat_vitre(fam, teinte)
		"larmee":
			return mat_larmee()
		"pictos":
			return mat_pictos()
	var neuf: StandardMaterial3D = null
	if not _mats.has(m):
		neuf = FilPrincipal.copie(RemonteeKit.mat("cabine_noire" if m == "toit_neige" else m), {"cull_mode": BaseMaterial3D.CULL_DISABLED})
	_verrou.lock()
	if not _mats.has(m):
		_mats[m] = neuf
	var r: StandardMaterial3D = _mats[m]
	_verrou.unlock()
	return r


# --- temps qu'il fait ---------------------------------------------------------------------------------------------

## Vitres et toit selon le temps : 0 sec, 1 neige fondante (gouttes), 2 neige par temps froid (givre sur les vitres,
## neige sur le toit). Seules les matières changent, partagées par toutes les cabines : ni pièce ni dessin de plus.
static var temps: int = 0
static var _vitres: Dictionary = {}          # livrée → [matière, couleur sèche]
static var _givres: Dictionary = {}          # couleur|temps → texture


static func _mat_vitre(fam: String, teinte: String) -> StandardMaterial3D:
	var src: StandardMaterial3D = VehiculeRemontee._mat_cabine("vitre", fam, teinte)
	var c: String = src.albedo_color.to_html()
	_verrou.lock()
	var neuve: bool = not _vitres.has(c)
	_verrou.unlock()
	var copie: StandardMaterial3D = FilPrincipal.copie(src) if neuve else null
	_verrou.lock()
	neuve = not _vitres.has(c)
	if neuve:
		_vitres[c] = [copie, src.albedo_color]
	var r: StandardMaterial3D = _vitres[c][0]
	_verrou.unlock()
	if neuve:
		# (copie de la vitre du kit : lueur de l'intérieur la nuit, comme elle — EclairagesNuit)
		EclairagesNuit.inscrire_vitre(r, float(EclairagesNuit.VITRES.get("vitre_teintee", 0.34)))
	return r


## Appelé par les gares (GareTcdModerne.Garde), sur le fil principal.
static func maj_temps(flocons: float, temperature: float) -> void:
	var t: int = 0 if flocons < 0.15 else (1 if temperature > 0.5 else 2)
	_verrou.lock()
	var l: Array = _vitres.values()
	var toit: StandardMaterial3D = _mats.get("toit_neige")
	_verrou.unlock()
	temps = t
	for e in l:
		var m: StandardMaterial3D = e[0]
		if int(m.get_meta("temps", 0)) != t:
			m.set_meta("temps", t)
			m.albedo_texture = null if t == 0 else _texture_vitre(e[1], t)
			m.albedo_color = e[1] if t == 0 else Color.WHITE
	if toit != null and int(toit.get_meta("temps", 0)) != t:
		if not toit.has_meta("sec"):
			toit.set_meta("sec", toit.albedo_color)
		toit.set_meta("temps", t)
		toit.albedo_color = Color(0.90, 0.92, 0.95) if t == 2 else toit.get_meta("sec")


## Un mètre de vitre : gouttes, ou givre en plaques et flocons collés, sur la couleur du vitrage (128 × 128).
static func _texture_vitre(sec: Color, t: int) -> ImageTexture:
	var c: String = "%s|%d" % [sec.to_html(), t]
	if _givres.has(c):
		return _givres[c]
	var n: int = 128
	var im: Image = Image.create(n, n, false, Image.FORMAT_RGBA8)
	im.fill(sec)
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 7 + t
	var clair: Color = Color(0.80, 0.84, 0.88, 0.62) if t == 1 else Color(0.93, 0.95, 0.98, 0.85)
	if t == 2:
		var b: FastNoiseLite = FastNoiseLite.new()
		b.seed = 5
		b.frequency = 0.05
		var g: Image = b.get_seamless_image(n, n)
		for y in range(n):
			for x in range(n):
				im.set_pixel(x, y, sec.lerp(clair, 0.75 * smoothstep(0.50, 0.85, g.get_pixel(x, y).r)))
	for i in range(220):
		var x0: int = rng.randi_range(0, n - 1)
		var y0: int = rng.randi_range(0, n - 1)
		var h: int = rng.randi_range(1, 4) if t == 1 else 1
		for dy in range(h):
			im.set_pixel(x0, (y0 + dy) % n, clair)
			if i % 3 == 0:
				im.set_pixel((x0 + 1) % n, (y0 + dy) % n, clair)
	im.generate_mipmaps()
	_givres[c] = ImageTexture.create_from_image(im)
	return _givres[c]


## {"caisse", "porte_m" (vantail de z−), "porte_p", "skis" (une paire : teinte par instance)}.
static func maillages(nom: String, fam: String, teinte: String) -> Dictionary:
	var leger: bool = OS.has_feature("web") or PerfManager.allege
	var c: String = "%s|%s|%s|%s" % [nom, fam, teinte, leger]
	_verrou.lock()
	var deja: Dictionary = _cache.get(c, {})
	_verrou.unlock()
	if not deja.is_empty():
		return deja
	var mats: Callable = func(m: String) -> Material: return matiere(m, fam, teinte)
	var k: float = kx(nom)
	var caisse: Pile = Pile.new()
	_coque(caisse, k, leger)
	_interieur(caisse, k, leger, nom)
	var res: Dictionary = {"caisse": caisse.maillage(mats), "skis": _paire(leger)}
	for sz in [-1.0, 1.0]:
		var v: Pile = Pile.new()
		_vantail(v, k, sz, leger)
		res["porte_m" if sz < 0.0 else "porte_p"] = v.maillage(mats)
	if not leger:
		# détails de l'intérieur, à part : dessinés de près seulement (PORTEE_DETAILS)
		var dc: Pile = Pile.new()
		_details_caisse(dc, k)
		res["details"] = dc.maillage(mats)
		for sz in [-1.0, 1.0]:
			var dv: Pile = Pile.new()
			_details_vantail(dv, k, sz)
			res["details_m" if sz < 0.0 else "details_p"] = dv.maillage(mats)
	_verrou.lock()
	if not _cache.has(c):
		_cache[c] = res
	res = _cache[c]
	_verrou.unlock()
	return res


static func _ys(y0: float, y1: float, n: int) -> Array:
	return range(n + 1).map(func(i: int) -> float: return lerpf(y0, y1, float(i) / n))


static func _coque(p: Pile, k: float, leger: bool) -> void:
	var o: Vector3 = Vector3(0, -1.1, 0)
	var ym: Array = _ys(-2.05, 0.20, 7 if leger else 13)
	var d0: Vector2 = demi(0.20, k)
	var d1: Vector2 = demi(Y_TOIT, k)
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			# montant cintré : dehors arrondi, dedans à cannelures (profilé vu de l'intérieur)
			var de: Array = []
			var di: Array = []
			for y in ym:
				var d: Vector2 = demi(y, k)
				var q: Callable = func(a: float, b: float) -> Vector3: return Vector3(sx * (d.x - a), y, sz * (d.y - b))
				de.append([q.call(E_MONTANT, 0.0), q.call(0.06, 0.004), q.call(0.018, 0.018), q.call(0.004, 0.06), q.call(0.0, E_MONTANT)])
				var l: Array = [q.call(E_MONTANT, 0.0), q.call(E_MONTANT, 0.045)]
				for j in range(0 if leger else 6):
					var u: float = (j + 0.5) / 6.0
					var g: float = 0.006 if j % 2 == 0 else -0.006
					l.append(q.call(lerpf(E_MONTANT, 0.045, u) + g, lerpf(0.045, E_MONTANT, u) + g))
				l.append_array([q.call(0.045, E_MONTANT), q.call(0.0, E_MONTANT)])
				di.append(l)
			p.nappe("teinte", de, o)
			for i in range(di.size() - 1):       # (arêtes vives des cannelures)
				for j in range((di[i] as Array).size() - 1):
					p.quad("teinte", di[i][j], di[i][j + 1], di[i + 1][j + 1], di[i + 1][j], (o - (di[i][j] as Vector3)) * Vector3(1, 0, 1))
			# butoir noir à mi-hauteur, coin de toit noir à la cassure de l'arceau
			var db: Vector2 = demi(-1.27, k)
			p.boite("noir_mat", Vector3(0.18, 0.46, 0.055), Vector3(sx * (db.x - 0.012), -1.27, sz * (db.y - 0.012)), Basis(Vector3.UP, atan2(sx, sz)))
			p.boite("noir_mat", Vector3(0.17, 0.05, 0.12), Vector3(sx * (d0.x - 0.08), 0.215, sz * (d0.y - 0.005)), Basis(Vector3.RIGHT, sz * 0.75))
		# arceau du toit, d'un montant à l'autre
		var an: Array = []
		for v in [Vector3(d0.x, 0.19, d0.y), Vector3(d1.x, Y_TOIT, d1.y), Vector3(d1.x, Y_TOIT, -d1.y), Vector3(d0.x, 0.19, -d0.y)]:
			var r: Vector3 = Vector3(0, -0.06, 0) if v.y > 0.3 else Vector3(0, -0.04, -signf(v.z) * 0.05)
			var e: Vector3 = Vector3(sx * v.x, v.y, v.z)
			var f: Vector3 = Vector3(sx * (v.x - E_MONTANT), v.y, v.z)
			an.append([e, f, f + r, e + r])
		p.profile("teinte", an)
		# tympan noir au-dessus des portes et de la vitre du fond
		var xt: float = sx * (demi(0.0, k).x - 0.045)
		var zt: float = demi(0.02, k).y - 0.02
		var za0: float = d0.y - 0.02
		var x1: float = sx * (d1.x - 0.05)
		p.quad("noir_mat", Vector3(xt, -0.05, zt), Vector3(xt, -0.05, -zt), Vector3(xt, 0.20, -za0), Vector3(xt, 0.20, za0), Vector3(sx, 0, 0))
		p.quad("noir_mat", Vector3(xt, 0.20, za0), Vector3(xt, 0.20, -za0), Vector3(x1, 0.32, -d1.y), Vector3(x1, 0.32, d1.y), Vector3(sx, 0, 0))
	# toit noir entre les arceaux
	var xr: float = d0.x - E_MONTANT + 0.02
	var pr: Array = [Vector2(-0.06, demi(-0.06, k).y - 0.005), Vector2(0.19, d0.y - 0.01), Vector2(Y_TOIT - 0.02, d1.y - 0.01)]
	for i in range(5):
		var a: Vector2 = pr[mini(i, 5 - i)] * Vector2(1, 1.0 if i < 3 else -1.0)
		var b: Vector2 = pr[mini(i + 1, 4 - i)] * Vector2(1, 1.0 if i + 1 < 3 else -1.0)
		p.quad("toit_neige", Vector3(-xr, a.x, a.y), Vector3(xr, a.x, a.y), Vector3(xr, b.x, b.y), Vector3(-xr, b.x, b.y), Vector3(0, a.x + b.x + 0.2, a.y + b.y))
	# vitres des bouts (sens du câble) bombées de 3 cm, vitre du fond, vitres fixes de part et d'autre des portes
	var yv: Array = _ys(-2.0, -0.05, 6 if leger else 11)
	var us: Array = [-1.0, 0.0, 1.0] if leger else [-1.0, -0.5, 0.0, 0.5, 1.0]
	for sz in [-1.0, 1.0]:
		var bout: Array = []
		var cote: Array = []
		var montant: Array = []
		for y in yv:
			var d: Vector2 = demi(y, k)
			bout.append(us.map(func(u: float) -> Vector3: return Vector3(u * (d.x - E_MONTANT), y, sz * (d.y + 0.03 * (1.0 - u * u)))))
			cote.append([Vector3(d.x, y, sz * 0.49), Vector3(d.x, y, sz * maxf(d.y - E_MONTANT, 0.495))])
			montant.append([Vector3(d.x + 0.005, y, sz * 0.455), Vector3(d.x + 0.005, y, sz * 0.495), Vector3(d.x - 0.05, y, sz * 0.495), Vector3(d.x - 0.05, y, sz * 0.455)])
		p.nappe("vitre", bout, o)
		p.nappe("vitre", cote, o)
		p.profile("noir_mat", montant)
		# bas de vitre et traverse de l'imposte ouvrante (poignée au milieu)
		for e in [[-2.02, 0.05, 0.03], [-0.42, 0.045, 0.035]]:
			var d2: Vector2 = demi(e[0], k)
			var xa: float = d2.x - E_MONTANT
			var pts: Array = [-1.0, -0.4, 0.4, 1.0].map(func(u: float) -> Vector3: return Vector3(u * xa, e[0], sz * (d2.y + 0.03 * (1.0 - u * u))))
			for i in range(3):
				p.barre("noir_mat", pts[i], pts[i + 1], e[2], e[1])
		if not leger:
			p.boite("noir_mat", Vector3(0.16, 0.035, 0.03), Vector3(0, -0.10, sz * demi(-0.10, k).y))
	var fond: Array = []
	for y in yv:
		var d: Vector2 = demi(y, k)
		fond.append(us.map(func(u: float) -> Vector3: return Vector3(-d.x - 0.03 * (1.0 - u * u), y, u * (d.y - E_MONTANT))))
	p.nappe("vitre", fond, o)
	var df: Vector2 = demi(-2.02, k)
	p.barre("noir_mat", Vector3(-df.x, -2.02, -df.y + E_MONTANT), Vector3(-df.x, -2.02, df.y - E_MONTANT), 0.03, 0.05)
	# jupe : à la teinte aux bouts et au fond, noire sous les portes ; dessous à la teinte
	var h: Vector2 = demi(-2.05, k)
	var anneau: Callable = func(d: Vector2, y: float) -> Array:
		var c: float = 0.09
		return [Vector3(d.x, y, d.y - c), Vector3(d.x - c, y, d.y), Vector3(-d.x + c, y, d.y), Vector3(-d.x, y, d.y - c),
			Vector3(-d.x, y, -d.y + c), Vector3(-d.x + c, y, -d.y), Vector3(d.x - c, y, -d.y), Vector3(d.x, y, -d.y + c)]
	var ah: Array = anneau.call(h, -2.05)
	var ab: Array = anneau.call(demi(Y_DESSOUS, k), Y_DESSOUS)
	for i in range(8):
		var j: int = (i + 1) % 8
		p.quad("noir_mat" if i == 7 else "teinte", ah[i], ah[j], ab[j], ab[i], ((ah[i] as Vector3) + ah[j]) * Vector3(1, 0, 1))
	for i in range(1, 7):
		p.tri("teinte", [ab[0], ab[i], ab[i + 1]], [Vector3.DOWN, Vector3.DOWN, Vector3.DOWN])
	# caisson noir des fentes à skis, sous le fond ; fentes d'écoulement
	p.boite("noir_mat", Vector3(1.86 * k, Y_DESSOUS - Y_CAISSON, 0.26), Vector3(-0.03 * k, (Y_DESSOUS + Y_CAISSON) * 0.5, 0))
	if not leger:
		_traits(p, 5, 0.32 * k, 0.20, Y_DESSOUS - 0.002, 0.38, 0.015, Vector3.DOWN)
	# marchepied en tôle larmée, tranche noire
	var x0: float = h.x - 0.05
	var ctr: Array = [Vector2(x0, -0.60), Vector2(1.10, -0.58), Vector2(X_MARCHE, -0.46), Vector2(X_MARCHE, 0.46), Vector2(1.10, 0.58), Vector2(x0, 0.60)]
	for i in range(6):
		var a2: Vector2 = ctr[i]
		var b2: Vector2 = ctr[(i + 1) % 6]
		p.quad("noir_mat", Vector3(a2.x, Y_PL, a2.y), Vector3(b2.x, Y_PL, b2.y), Vector3(b2.x, Y_PL - 0.075, b2.y), Vector3(a2.x, Y_PL - 0.075, a2.y),
			Vector3((a2.x + b2.x) * 0.5 - 1.0, 0, (a2.y + b2.y) * 0.5))
	for e in [[Y_PL, "larmee", Vector3.UP], [Y_PL - 0.075, "noir_mat", Vector3.DOWN]]:
		for ii in [[0, 1, 4, 5], [1, 2, 3, 4]]:
			var q4: Array = ii.map(func(j: int) -> Vector3: return Vector3((ctr[j] as Vector2).x, e[0], (ctr[j] as Vector2).y))
			p.quad(e[1], q4[0], q4[1], q4[2], q4[3], e[2], true)
	# bras des portes, en bas aux deux coins, sous la course des vantaux ; linteau (commande, biellettes)
	var xb: float = minf(h.x, 1.045)
	var xl: float = demi(0.0, k).x - 0.09
	p.boite("noir_mat", Vector3(0.09, 0.07, 1.0), Vector3(xl, -0.015, 0))
	for sz in [-1.0, 1.0]:
		p.boite("noir_mat", Vector3(0.15, 0.075, 0.13), Vector3(xb, -2.095, sz * 0.67))
		p.barre("noir_mat", Vector3(xb + 0.03, -2.085, sz * 0.62), Vector3(xb + 0.03, -2.085, sz * 0.50), 0.05, 0.04)
		if not leger:
			p.barre("acier", Vector3(xl + 0.052, -0.005, sz * 0.13), Vector3(xl + 0.052, -0.03, sz * 0.42), 0.014, 0.014)
	if not leger:
		p.boite("alu_pince", Vector3(0.012, 0.045, 0.30), Vector3(xl + 0.05, -0.015, 0))


## Deux rangées de `n` fines fentes sombres (écoulement), au pas `pas`, longues de `l`, à ±z.
static func _traits(p: Pile, n: int, pas: float, l: float, y: float, z: float, e: float, vers: Vector3) -> void:
	for sz in [-1.0, 1.0]:
		for i in range(n):
			var x: float = (i - (n - 1) * 0.5) * pas
			p.quad("joint", Vector3(x - l * 0.5, y, sz * z), Vector3(x + l * 0.5, y, sz * z), Vector3(x + l * 0.5, y, sz * (z + e)), Vector3(x - l * 0.5, y, sz * (z + e)), vers)


static func _interieur(p: Pile, k: float, leger: bool, nom: String) -> void:
	var dp: Vector2 = demi(-2.05, k) - Vector2(0.03, 0.03)
	p.quad("larmee", Vector3(-dp.x, Y_PL, -dp.y), Vector3(dp.x, Y_PL, -dp.y), Vector3(dp.x, Y_PL, dp.y), Vector3(-dp.x, Y_PL, dp.y), Vector3.UP, true)
	# fentes à skis, inclinées, dans la bande centrale démontable (joints fins) ; fentes d'écoulement
	for i in range(N_FENTES):
		var c: Vector3 = fente(i, k) + Vector3(0, 0.003, 0)
		var u: Vector3 = Vector3(cos(A_FENTE), 0, sin(A_FENTE)) * FENTE.x * 0.5
		var v: Vector3 = Vector3(-sin(A_FENTE), 0, cos(A_FENTE)) * FENTE.y * 0.5
		p.quad("joint", c - u - v, c + u - v, c + u + v, c - u + v, Vector3.UP)
	if not leger:
		_traits(p, 1, 0.0, 2.0 * dp.x, Y_PL + 0.002, 0.155, 0.005, Vector3.UP)
		_traits(p, 5, 0.36 * k, 0.22, Y_PL + 0.002, 0.50, 0.012, Vector3.UP)
	# pieds noirs des montants
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			for a in ([0.0] if leger else [0.0, PI / 4.0]):
				p.boite("noir_mat", Vector3(0.13, 0.05, 0.13), Vector3(sx * (dp.x - 0.10), Y_PL + 0.025, sz * (dp.y - 0.10)), Basis(Vector3.UP, a))
	# banquettes : coussins séparés à bord avant arrondi, caisson d'aluminium brossé dessous ; dossiers étroits sur une
	# barre noire, la vitre visible dessus et dessous. Sections (z, y).
	var nb: int = 4 if nom.ends_with("_8") else 5
	var pas: float = VehiculeRemontee.PAS_PLACE_CABINE
	var assise: Array = [Vector2(0.90, -1.655), Vector2(0.52, -1.645), Vector2(0.455, -1.66), Vector2(0.43, -1.695), Vector2(0.45, -1.73), Vector2(0.90, -1.735)]
	var dossier: Array = [Vector2(0.945, -1.12), Vector2(0.915, -1.11), Vector2(0.895, -1.15), Vector2(0.885, -1.33), Vector2(0.905, -1.365), Vector2(0.935, -1.36)]
	if leger:
		assise = [Vector2(0.90, -1.655), Vector2(0.48, -1.65), Vector2(0.43, -1.70), Vector2(0.90, -1.735)]
		dossier = [Vector2(0.945, -1.11), Vector2(0.90, -1.12), Vector2(0.885, -1.36), Vector2(0.935, -1.365)]
	var xb: float = demi(-1.24, k).x - 0.07
	var lx: float = nb * pas * 0.5 - 0.02
	var xp: float = minf(lx, dp.x)
	var dm: Vector2 = demi(-0.78, k)
	for sz in [-1.0, 1.0]:
		for i in range(nb):
			var xi: float = (i - (nb - 1) * 0.5) * pas
			for e in [[assise, pas - 0.012], [dossier, pas - 0.07]]:
				p.profile("assise_noire", [-0.5, 0.5].map(func(s: float) -> Array:
					return (e[0] as Array).map(func(q: Vector2) -> Vector3: return Vector3(xi + s * float(e[1]), q.y, sz * q.x))), true)
		p.barre("noir_mat", Vector3(-xb, -1.24, sz * 0.955), Vector3(xb, -1.24, sz * 0.955), 0.025, 0.045)
		p.quad("alu_pince", Vector3(-xp, Y_PL, sz * 0.60), Vector3(xp, Y_PL, sz * 0.60), Vector3(lx, -1.73, sz * 0.52), Vector3(-lx, -1.73, sz * 0.52), Vector3(0, 0, -sz))
		p.quad("alu_pince", Vector3(-lx, -1.737, sz * 0.52), Vector3(lx, -1.737, sz * 0.52), Vector3(lx, -1.737, sz * 0.90), Vector3(-lx, -1.737, sz * 0.90), Vector3.DOWN)
		# main courante des vitres d'extrémité
		p.barre("noir_mat", Vector3(-dm.x + 0.09, -0.78, sz * (dm.y - 0.075)), Vector3(dm.x - 0.09, -0.78, sz * (dm.y - 0.075)), 0.022, 0.04)
	# fond (à l'opposé des portes) : main courante, double barre basse
	for yb in [-0.78, -1.24, -1.42]:
		var dx: Vector2 = demi(yb, k)
		p.barre("noir_mat", Vector3(-dx.x + 0.075, yb, -dx.y + 0.09), Vector3(-dx.x + 0.075, yb, dx.y - 0.09), 0.022, 0.04)
	# plafond de feutre anthracite, pans des bords inclinés, petit trou rond
	var dh: Vector2 = demi(-0.06, k)
	var xf: float = dh.x - 0.06
	p.quad("feutre_anthracite", Vector3(-xf, Y_PLAFOND, -0.52), Vector3(xf, Y_PLAFOND, -0.52), Vector3(xf, Y_PLAFOND, 0.52), Vector3(-xf, Y_PLAFOND, 0.52), Vector3.DOWN)
	for sz in [-1.0, 1.0]:
		p.quad("feutre_anthracite", Vector3(-xf, Y_PLAFOND, sz * 0.52), Vector3(xf, Y_PLAFOND, sz * 0.52), Vector3(xf, -0.07, sz * (dh.y - 0.02)), Vector3(-xf, -0.07, sz * (dh.y - 0.02)), Vector3(0, -1, -sz * 0.3))
	if not leger:
		_disque(p, "joint", Vector3(0.62 * k, Y_PLAFOND - 0.002, 0.30), Vector3.RIGHT, Vector3.BACK, 0.014, Vector3.DOWN)


static func _disque(p: Pile, m: String, c: Vector3, u: Vector3, v: Vector3, r: float, vers: Vector3) -> void:
	var pt: Callable = func(j: int) -> Vector3: return c + (u * cos(TAU * j / 8.0) + v * sin(TAU * j / 8.0)) * r
	for j in range(1, 7):
		p.tri(m, [pt.call(0), pt.call(j), pt.call(j + 1)], [vers, vers, vers])


## Vantail du côté sz, fermé (repère de la caisse) : cadre noir cintré, vitre, bas plein, joint gris, quatre butées ;
## imposte ouvrante sur celui de z+. Les pastilles de consignes de sa vitre : _details_vantail.
static func _vantail(p: Pile, k: float, sz: float, leger: bool) -> void:
	var ys: Array = _ys(Y_PORTE.x, Y_PORTE.y, 7 if leger else 12)
	var xa: Callable = func(y: float) -> float: return demi(minf(y, -0.02), k).x + 0.022
	for mz in [[0.012, 0.070], [0.385, 0.444]]:
		p.profile("noir_mat", ys.map(func(y: float) -> Array:
			var x: float = xa.call(y)
			return [Vector3(x, y, sz * mz[0]), Vector3(x, y, sz * mz[1]), Vector3(x - 0.035, y, sz * mz[1]), Vector3(x - 0.035, y, sz * mz[0])]), true)
	var o: Vector3 = Vector3(0, -1.1, 0)
	p.nappe("vitre", _ys(-1.76, -0.05, 6 if leger else 10).map(func(y: float) -> Array:
		var x: float = float(xa.call(y)) - 0.012
		return [Vector3(x, y, sz * 0.070), Vector3(x, y, sz * 0.385)]), o)
	p.nappe("galva_sombre", ys.map(func(y: float) -> Array:
		var x: float = float(xa.call(y)) - 0.004
		return [Vector3(x, y, 0.0), Vector3(x, y, sz * 0.012)]), o)
	# bas plein, traverse du haut
	for e in [[Y_PORTE.x, -1.76], [-0.055, Y_PORTE.y]]:
		var a: float = xa.call(e[0])
		var b: float = xa.call(e[1])
		p.profile("noir_mat", [0.070, 0.385].map(func(z: float) -> Array:
			return [Vector3(a - 0.004, e[0], sz * z), Vector3(b - 0.004, e[1], sz * z), Vector3(b - 0.03, e[1], sz * z), Vector3(a - 0.03, e[0], sz * z)]))
	for y in [-0.22, -0.72, -1.22, -1.66]:
		p.boite("acier_noir", Vector3(0.03, 0.055, 0.04), Vector3(float(xa.call(y)) + 0.012, y, sz * 0.042))
	if sz > 0.0:
		var xi: float = float(xa.call(-0.44)) - 0.012
		p.barre("noir_mat", Vector3(xi, -0.44, 0.070), Vector3(xi, -0.44, 0.385), 0.03, 0.03)
		p.boite("noir_mat", Vector3(0.03, 0.02, 0.12), Vector3(float(xa.call(-0.10)) - 0.03, -0.10, 0.228))


# --- détails de l'intérieur (photos de l'intérieur d'une cabine de 10 places, 24/12/2026) ---------------------------
## Au-dessus des portes : plaque blanche étroite (une personne et le nombre de places, un poids et la charge : 80 kg
## par personne), petit triangle rouge « attention aux mains » dessous, joint-brosse noir au-dessus des vantaux ; sur
## la vitre de chaque vantail, une colonne de cinq pastilles rondes (feu interdit, trois consignes grises, « tenir ses
## skis » en bleu) ; numéro de la cabine en blanc sur un montant d'angle, en haut. Pictogrammes dessinés ici, dans un
## seul atlas partagé par toutes les cabines ; ni marque ni nom de modèle. Cotes ESTIMÉES sur les photos.
## Pièces à part, de près seulement ; absentes de la version allégée.
const PORTEE_DETAILS: float = 25.0
const KG_PAR_PLACE: int = 80
const PICTO_PX: int = 96                     # côté d'une case de l'atlas (4 × 2 cases)
const R_PASTILLE: float = 0.047
const PAS_PASTILLE: float = 0.108
const Z_PASTILLES: float = 0.150
const Z_PLAQUE: Array = [-0.105, -0.080, 0.025, 0.050]     # personne, places, poids, charge (vus de l'intérieur)
static var _pictos: StandardMaterial3D = null


## Case `i` de l'atlas sur un carré de centre `c` (demi-axes `u` vers la droite de l'image et `v` vers le haut).
static func _picto(p: Pile, i: int, c: Vector3, u: Vector3, v: Vector3, vers: Vector3) -> void:
	var u0: float = (i % 4) * 0.25
	var v0: float = (i / 4) * 0.5
	var q: Array = [c - u - v, c + u - v, c + u + v, c - u + v]
	var t: Array = [Vector2(u0, v0 + 0.5), Vector2(u0 + 0.25, v0 + 0.5), Vector2(u0 + 0.25, v0), Vector2(u0, v0)]
	for e in [[0, 1, 2], [0, 2, 3]]:
		p.tri("pictos", e.map(func(j: int) -> Vector3: return q[j]), [vers, vers, vers], e.map(func(j: int) -> Vector2: return t[j]))


## Linteau des portes vu de l'intérieur (+z à droite) : plaque, triangle, joint-brosse ; fond noir du numéro d'angle.
static func _details_caisse(p: Pile, k: float) -> void:
	var xl: float = demi(0.0, k).x - 0.09 - 0.045
	# (plaque : un coin blanc de l'atlas, même matière mate que les pictogrammes)
	for e in [[Vector3(xl - 0.002, -0.018, -0.20), Vector3(xl - 0.002, -0.018, 0.20), Vector3(xl - 0.002, 0.018, 0.20), Vector3(xl - 0.002, 0.018, -0.20)]]:
		for t in [[0, 1, 2], [0, 2, 3]]:
			p.tri("pictos", t.map(func(j: int) -> Vector3: return e[j]), [Vector3.LEFT, Vector3.LEFT, Vector3.LEFT],
				t.map(func(_j: int) -> Vector2: return Vector2(0.51, 0.52)))
	_picto(p, 6, Vector3(xl - 0.003, 0.0, Z_PLAQUE[0]), Vector3(0, 0, 0.016), Vector3(0, 0.016, 0), Vector3.LEFT)
	_picto(p, 7, Vector3(xl - 0.003, 0.0, Z_PLAQUE[2]), Vector3(0, 0, 0.016), Vector3(0, 0.016, 0), Vector3.LEFT)
	_picto(p, 5, Vector3(xl - 0.001, -0.036, 0.0), Vector3(0, 0, 0.017), Vector3(0, 0.014, 0), Vector3.LEFT)
	# joint-brosse : du linteau au haut des vantaux
	var x0: float = xl + 0.085
	var x1: float = demi(-0.07, k).x - 0.010
	p.boite("joint", Vector3(x1 - x0, 0.036, 0.93), Vector3((x0 + x1) * 0.5, -0.068, 0.0))
	var n: Array = numero_angle(k)
	p.boite("noir_mat", Vector3(0.105, 0.056, 0.003), (n[0] as Vector3) - (n[2] as Vector3) * 0.004, Basis(Vector3.UP, float(n[1])))


## Numéro du montant d'angle (côté portes, z+), en haut, sur le pan coupé intérieur : [position, lacet, normale].
static func numero_angle(k: float) -> Array:
	var y: float = -0.15
	var d: Vector2 = demi(y, k)
	var nrm: Vector3 = Vector3(-1, 0, -1).normalized()
	var c: Vector3 = Vector3(d.x - 0.1025, y, d.y - 0.1025) + nrm * 0.012
	return [c, atan2(nrm.x, nrm.z), nrm]


## Colonne de cinq pastilles sur la vitre du vantail du côté sz, près du joint.
static func _details_vantail(p: Pile, k: float, sz: float) -> void:
	for i in range(5):
		var y: float = -0.19 - PAS_PASTILLE * i
		var x: float = demi(minf(y, -0.02), k).x + 0.022 - 0.012 - 0.004
		_picto(p, i, Vector3(x, y, sz * Z_PASTILLES), Vector3(0, 0, R_PASTILLE), Vector3(0, R_PASTILLE, 0), Vector3.LEFT)


static func mat_pictos() -> StandardMaterial3D:
	_verrou.lock()
	var m: StandardMaterial3D = _pictos
	_verrou.unlock()
	if m != null:
		return m
	var im: Image = image_pictos()
	m = FilPrincipal.demander(func() -> StandardMaterial3D:
		var p: StandardMaterial3D = StandardMaterial3D.new()
		p.albedo_texture = ImageTexture.create_from_image(im)
		p.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
		p.alpha_scissor_threshold = 0.5
		p.cull_mode = BaseMaterial3D.CULL_DISABLED
		p.roughness = 1.0
		p.metallic_specular = 0.0          # (mat : pas de reflet du ciel sur des autocollants)
		p.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		return p)
	_verrou.lock()
	if _pictos == null:
		_pictos = m
	m = _pictos
	_verrou.unlock()
	return m


## Dessin d'une forme dans la case (cx, cy) : `sdf` rend la distance signée (unité : la case, y vers le bas) au bord
## de la forme, négative dedans ; bord lissé sur un pixel, couleur posée par-dessus ce qui est déjà là.
static func _forme(img: Image, cx: int, cy: int, a: Vector2, b: Vector2, coul: Color, sdf: Callable) -> void:
	var n: int = PICTO_PX
	for j in range(maxi(int(a.y * n) - 1, 0), mini(int(b.y * n) + 2, n)):
		for i in range(maxi(int(a.x * n) - 1, 0), mini(int(b.x * n) + 2, n)):
			var cov: float = clampf(0.5 - float(sdf.call(Vector2((i + 0.5) / n, (j + 0.5) / n))) * n, 0.0, 1.0) * coul.a
			if cov <= 0.0:
				continue
			var d: Color = img.get_pixel(cx * n + i, cy * n + j)
			var al: float = cov + d.a * (1.0 - cov)
			var c: Color = (coul * cov + d * d.a * (1.0 - cov)) / al
			c.a = al
			img.set_pixel(cx * n + i, cy * n + j, c)


static func _disque_px(img: Image, cx: int, cy: int, c: Vector2, r: float, coul: Color, e: float = 0.0) -> void:
	# (e > 0 : anneau d'épaisseur e, de rayon moyen r)
	var re: float = r + e * 0.5
	_forme(img, cx, cy, c - Vector2(re, re), c + Vector2(re, re), coul, func(q: Vector2) -> float:
		return absf(q.distance_to(c) - r) - e * 0.5 if e > 0.0 else q.distance_to(c) - r)


static func _trait_px(img: Image, cx: int, cy: int, a: Vector2, b: Vector2, r: float, coul: Color) -> void:
	_forme(img, cx, cy, Vector2(minf(a.x, b.x) - r, minf(a.y, b.y) - r), Vector2(maxf(a.x, b.x) + r, maxf(a.y, b.y) + r), coul, func(q: Vector2) -> float:
		var ab: Vector2 = b - a
		return q.distance_to(a + ab * clampf((q - a).dot(ab) / ab.length_squared(), 0.0, 1.0)) - r)


## Polygone convexe plein (sommets dans un sens ou dans l'autre).
static func _poly_px(img: Image, cx: int, cy: int, pts: Array, coul: Color) -> void:
	var lo: Vector2 = pts[0]
	var hi: Vector2 = pts[0]
	var aire: float = 0.0
	for i in range(pts.size()):
		lo = lo.min(pts[i])
		hi = hi.max(pts[i])
		aire += (pts[i] as Vector2).cross(pts[(i + 1) % pts.size()])
	var sg: float = signf(aire)
	_forme(img, cx, cy, lo, hi, coul, func(q: Vector2) -> float:
		var d: float = -1.0
		for i in range(pts.size()):
			var e: Vector2 = (pts[(i + 1) % pts.size()] as Vector2) - pts[i]
			d = maxf(d, -sg * e.normalized().cross(q - pts[i]))
		return d)


static func _croix_px(img: Image, cx: int, cy: int, c: Vector2, r: float, coul: Color) -> void:
	for s in [-1.0, 1.0]:
		_trait_px(img, cx, cy, c + Vector2(-r, -r * s), c + Vector2(r, r * s), 0.022, coul)


## Cabine schématique des pastilles grises : contour à coins vifs penché de `a` rad autour de son attache, et sa suspente.
static func _cabine_px(img: Image, cx: int, cy: int, a: float, coul: Color) -> void:
	var o: Vector2 = Vector2(0.5, 0.14)
	var pt: Callable = func(x: float, y: float) -> Vector2: return o + Vector2(x, y).rotated(a)
	var q: Array = [pt.call(-0.20, 0.12), pt.call(0.20, 0.12), pt.call(0.24, 0.42), pt.call(0.20, 0.72), pt.call(-0.20, 0.72), pt.call(-0.24, 0.42)]
	for i in range(q.size()):
		_trait_px(img, cx, cy, q[i], q[(i + 1) % q.size()], 0.014, coul)
	_trait_px(img, cx, cy, o, pt.call(0.0, 0.12), 0.016, coul)


## Atlas des pictogrammes (4 × 2 cases) : 0 feu et cigarette interdits, 1 ne pas balancer la cabine, 2 ne pas s'appuyer
## aux portes, 3 ne pas forcer les portes, 4 tenir ses skis, 5 attention aux mains, 6 personne, 7 poids.
static func image_pictos() -> Image:
	var n: int = PICTO_PX
	var img: Image = Image.create(4 * n, 2 * n, false, Image.FORMAT_RGBA8)
	img.fill(Color(1, 1, 1, 0))
	var blanc: Color = Color(0.96, 0.96, 0.95)
	var rouge: Color = Color(0.78, 0.08, 0.09)
	var noir: Color = Color(0.10, 0.10, 0.11)
	var gris: Color = Color(0.84, 0.85, 0.86)
	var gtrait: Color = Color(0.36, 0.37, 0.39)
	var bleu: Color = Color(0.10, 0.24, 0.60)
	var encre: Color = Color(0.15, 0.21, 0.31)
	var m: Vector2 = Vector2(0.5, 0.5)
	# 0 : flamme et cigarette, cercle rouge barré
	_disque_px(img, 0, 0, m, 0.46, blanc)
	_poly_px(img, 0, 0, [Vector2(0.40, 0.56), Vector2(0.72, 0.56), Vector2(0.72, 0.63), Vector2(0.40, 0.63)], noir)
	_disque_px(img, 0, 0, Vector2(0.36, 0.44), 0.075, noir)
	_poly_px(img, 0, 0, [Vector2(0.29, 0.42), Vector2(0.43, 0.42), Vector2(0.39, 0.24)], noir)
	_disque_px(img, 0, 0, m, 0.42, rouge, 0.075)
	_trait_px(img, 0, 0, m - Vector2(0.28, 0.28), m + Vector2(0.28, 0.28), 0.034, rouge)
	# 1 : cabine qui se balance (deux positions), croix
	_disque_px(img, 1, 0, m, 0.46, gris)
	_cabine_px(img, 1, 0, 0.30, Color(gtrait, 0.45))
	_cabine_px(img, 1, 0, -0.22, gtrait)
	_croix_px(img, 1, 0, Vector2(0.24, 0.72), 0.075, rouge)
	# 2 : personne appuyée contre la porte, croix
	_disque_px(img, 2, 0, m, 0.46, gris)
	_cabine_px(img, 2, 0, 0.0, gtrait)
	_trait_px(img, 2, 0, Vector2(0.60, 0.27), Vector2(0.60, 0.85), 0.012, gtrait)
	_disque_px(img, 2, 0, Vector2(0.50, 0.42), 0.045, noir)
	_trait_px(img, 2, 0, Vector2(0.48, 0.50), Vector2(0.40, 0.80), 0.036, noir)
	_trait_px(img, 2, 0, Vector2(0.49, 0.54), Vector2(0.59, 0.50), 0.020, noir)
	_croix_px(img, 2, 0, Vector2(0.62, 0.46), 0.075, rouge)
	# 3 : portes écartées de force, croix
	_disque_px(img, 3, 0, m, 0.46, gris)
	_cabine_px(img, 3, 0, 0.0, gtrait)
	for s in [-1.0, 1.0]:
		_trait_px(img, 3, 0, Vector2(0.5 + s * 0.035, 0.27), Vector2(0.5 + s * 0.035, 0.85), 0.012, gtrait)
		_trait_px(img, 3, 0, Vector2(0.5 + s * 0.07, 0.56), Vector2(0.5 + s * 0.17, 0.56), 0.016, noir)
		_poly_px(img, 3, 0, [Vector2(0.5 + s * 0.21, 0.56), Vector2(0.5 + s * 0.15, 0.50), Vector2(0.5 + s * 0.15, 0.62)], noir)
	_croix_px(img, 3, 0, Vector2(0.5, 0.56), 0.085, rouge)
	# 4 : tenir ses skis (obligation, fond bleu)
	_disque_px(img, 0, 1, m, 0.46, bleu)
	_disque_px(img, 0, 1, Vector2(0.36, 0.31), 0.075, blanc)
	_poly_px(img, 0, 1, [Vector2(0.27, 0.43), Vector2(0.45, 0.43), Vector2(0.45, 0.76), Vector2(0.27, 0.76)], blanc)
	_trait_px(img, 0, 1, Vector2(0.45, 0.52), Vector2(0.66, 0.52), 0.032, blanc)
	for x in [0.64, 0.71]:
		_trait_px(img, 0, 1, Vector2(x, 0.22), Vector2(x, 0.80), 0.020, blanc)
	# 5 : triangle « attention aux mains »
	_poly_px(img, 1, 1, [Vector2(0.5, 0.06), Vector2(0.97, 0.90), Vector2(0.03, 0.90)], rouge)
	_poly_px(img, 1, 1, [Vector2(0.5, 0.22), Vector2(0.84, 0.83), Vector2(0.16, 0.83)], blanc)
	_disque_px(img, 1, 1, Vector2(0.5, 0.70), 0.085, noir)
	for f in [Vector2(0.37, 0.52), Vector2(0.46, 0.44), Vector2(0.55, 0.44), Vector2(0.63, 0.52), Vector2(0.34, 0.70)]:
		_trait_px(img, 1, 1, Vector2(0.5, 0.70), f, 0.028, noir)
	# 6, 7 : sur le blanc de la plaque
	img.fill_rect(Rect2i(2 * n, n, 2 * n, n), blanc)
	# 6 : personne debout
	_disque_px(img, 2, 1, Vector2(0.5, 0.14), 0.10, encre)
	_poly_px(img, 2, 1, [Vector2(0.37, 0.28), Vector2(0.63, 0.28), Vector2(0.63, 0.62), Vector2(0.37, 0.62)], encre)
	for s in [-1.0, 1.0]:
		_trait_px(img, 2, 1, Vector2(0.5 + s * 0.065, 0.60), Vector2(0.5 + s * 0.065, 0.93), 0.055, encre)
		_trait_px(img, 2, 1, Vector2(0.5 + s * 0.19, 0.31), Vector2(0.5 + s * 0.19, 0.58), 0.040, encre)
	# 7 : poids à anneau
	_poly_px(img, 3, 1, [Vector2(0.30, 0.40), Vector2(0.70, 0.40), Vector2(0.88, 0.94), Vector2(0.12, 0.94)], encre)
	_disque_px(img, 3, 1, Vector2(0.5, 0.27), 0.12, encre, 0.07)
	img.generate_mipmaps()
	return img


## Pièce de détail posée sous `parent` : de près seulement, sans ombre.
static func _detail(parent: Node3D, m: Mesh, miroir_z: bool = false) -> void:
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.name = "Details"
	mi.mesh = m
	mi.visibility_range_end = PORTEE_DETAILS
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if miroir_z:
		mi.scale = Vector3(1, 1, -1)
	parent.add_child(mi)


## Texte figé de la plaque (encre sombre), lisible de l'intérieur ; de près seulement.
static func _texte_plaque(v: VehiculeRemontee, cab: Node3D, texte: String, x: float, z: float) -> void:
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.mesh = RemonteeKit.maillage_texte(texte, 48, 0.00052, 2.0, HORIZONTAL_ALIGNMENT_LEFT)
	mi.material_override = VehiculeRemontee._mat_texte(Color(0.15, 0.21, 0.31))
	mi.position = Vector3(x, -0.0005, -z if v.miroir else z)
	mi.rotation = Vector3(0, -PI * 0.5, 0)
	if v.miroir:
		mi.scale = Vector3(-1, 1, 1)        # (véhicule en miroir : texte remis à l'endroit, comme les numéros)
	mi.visibility_range_end = PORTEE_DETAILS
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.set_meta(MeshMerge.SANS_FUSION, true)
	cab.add_child(mi)


## Une paire de skis debout, semelles l'une contre l'autre, talons à l'origine (1,68 m), et ses deux bâtons.
static func _paire(leger: bool) -> ArrayMesh:
	var p: Pile = Pile.new()
	for s in [-1.0, 1.0]:
		var an: Array = []
		for q in [[0.0, 0.046, 0.004], [0.55, 0.038, 0.004], [0.85, 0.036, 0.004], [1.45, 0.050, 0.006], [1.60, 0.040, 0.022], [1.68, 0.012, 0.050]]:
			if leger and float(q[0]) in [0.55, 1.45]:
				continue
			var z0: float = s * float(q[2])
			an.append([Vector3(-q[1], q[0], z0), Vector3(q[1], q[0], z0), Vector3(q[1], q[0], z0 + s * 0.014), Vector3(-q[1], q[0], z0 + s * 0.014)])
		p.profile("skis", an, true)
		for f in [[0.62, 0.16], [0.95, 0.12]]:
			p.boite("noir_mat", Vector3(0.055, f[1], 0.045), Vector3(0, f[0], s * 0.040))
		if not leger:
			p.barre("acier", Vector3(0.062 * s, 0.06, 0.018), Vector3(0.05 * s, 1.22, 0.028), 0.013, 0.013, Vector3.BACK)
			p.boite("noir_mat", Vector3(0.03, 0.13, 0.03), Vector3(0.05 * s, 1.26, 0.028))
	return p.maillage(func(m: String) -> Material: return _mat_skis() if m == "skis" else matiere(m))


static var _ski: StandardMaterial3D = null


static func _mat_skis() -> StandardMaterial3D:
	_verrou.lock()
	var deja: StandardMaterial3D = _ski
	_verrou.unlock()
	return deja if deja != null else FilPrincipal.demander(_ski_neuve)


static func _ski_neuve() -> StandardMaterial3D:
	_verrou.lock()
	if _ski == null:
		_ski = StandardMaterial3D.new()
		_ski.resource_name = "skis_fentes"
		_ski.vertex_color_use_as_albedo = true          # (couleur de l'instance)
		_ski.roughness = 0.35
		_ski.cull_mode = BaseMaterial3D.CULL_DISABLED
	var r: StandardMaterial3D = _ski
	_verrou.unlock()
	return r


# --- véhicule -----------------------------------------------------------------------------------------------------

## Pose de la paire de skis de la fente i (repère de la caisse) : debout dans la fente, talon au fond du caisson.
static func pose_skis(i: int, k: float, y_talon: float = Y_TALON) -> Transform3D:
	var f: Vector3 = fente(i, k)
	return Transform3D(Basis(Vector3.UP, -A_FENTE), Vector3(f.x, y_talon, f.z))


const COULEURS_SKIS: Array = [Color(0.12, 0.55, 0.15), Color(0.70, 0.10, 0.10), Color(0.12, 0.25, 0.62), Color(0.82, 0.82, 0.80), Color(0.08, 0.08, 0.09),
	Color(0.85, 0.45, 0.06), Color(0.10, 0.50, 0.55), Color(0.75, 0.65, 0.10), Color(0.45, 0.12, 0.45)]
## Fente de chaque paire, de la première à la dernière : au milieu, puis en s'écartant.
const ORDRE_FENTES: Array = [4, 6, 2, 8, 0, 5, 3, 7, 1]


## Caisse, vantaux, skis dans les fentes et numéro, sous le véhicule `v`.
static func poser(v: VehiculeRemontee, nom: String, hs: float) -> void:
	var k: float = kx(nom)
	var mm: Dictionary = maillages(nom, v.famille, v.teinte)
	var cab: Node3D = Node3D.new()
	cab.name = "Caisse"
	cab.position = Vector3(0, -hs - 0.10, 0)
	v.add_child(cab)
	VehiculeRemontee._piece_mi(cab, "Coque", mm["caisse"])
	for sz in [-1.0, 1.0]:
		var n: Node3D = Node3D.new()
		n.name = "Vantail%s" % ("Avant" if sz < 0 else "Arriere")
		cab.add_child(n)
		VehiculeRemontee._piece_mi(n, "Vantail", mm["porte_m" if sz < 0 else "porte_p"])
		if mm.has("details_m"):
			_detail(n, mm["details_m" if sz < 0 else "details_p"])
		v._portes.append([n, Vector3.ZERO, Vector3(DEBOITE, 0, sz * Z_PORTE)])
	# numéro blanc en bas des vitres d'extrémité et sur le tympan des portes
	var no: String = "%02d" % v.numero
	var dn: Vector2 = demi(-1.84, k)
	for sz in [-1.0, 1.0]:
		v._numero(cab, no, Vector3(-sz * (dn.x - E_MONTANT - 0.10), -1.84, sz * (dn.y + 0.022)), 0.0 if sz > 0 else PI, 56, 0.0011, Color(1, 1, 1), 0.0, "%02d")
	v._numero(cab, no, Vector3(demi(0.0, k).x - 0.035, 0.115, 0.0), PI * 0.5, 56, 0.0016, Color(1, 1, 1), 0.0, "%02d")
	if mm.has("details"):
		# intérieur : plaque des places et de la charge au-dessus des portes, numéro sur le montant d'angle
		_detail(cab, mm["details"], v.miroir)
		var places: int = 8 if nom.ends_with("_8") else 10
		var xt: float = demi(0.0, k).x - 0.09 - 0.045 - 0.004
		_texte_plaque(v, cab, "%d" % places, xt, Z_PLAQUE[1])
		_texte_plaque(v, cab, "%d kg" % (places * KG_PAR_PLACE), xt, Z_PLAQUE[3])
		var na: Array = numero_angle(k)
		var pn: Vector3 = na[0]
		# (véhicule en miroir : les détails sont retournés en z pour rester lisibles, le numéro suit son fond)
		v._numero(cab, no, Vector3(pn.x, pn.y, -pn.z if v.miroir else pn.z), PI - float(na[1]) if v.miroir else float(na[1]), 56, 0.0008,
			Color(1, 1, 1), 0.0, "%02d")
	# inscriptions de la livrée de la station : en bas des vitres des bouts
	var ins: Node3D = Node3D.new()
	ins.name = "Inscriptions"
	cab.add_child(ins)
	v._logo_station(ins, 1.0)
	var di: Vector2 = demi(-1.62, k)
	for c in ins.get_children():
		if not (c is Node3D):
			continue
		var q: Vector3 = (c as Node3D).position
		if absf(q.x) > absf(q.z):
			ins.remove_child(c)
			c.free()
			continue
		(c as Node3D).position = Vector3(q.x * 0.55, -1.62, signf(q.z) * (di.y + 0.035))
		(c as Node3D).rotation.x = 0.0
		(c as Node3D).scale *= 0.55
	poser_skis(v, cab, k, Y_TALON, mm["skis"])


## Skis debout dans les fentes du plancher (Y_PL), sous `cab` : une instance par paire, montrées selon les occupants
## (maj_skis) ; talons à `y_talon`. Sert aussi à l'Omega V du modèle acheté (VehiculeRemontee._caisse_glb).
static func poser_skis(v: VehiculeRemontee, cab: Node3D, k: float, y_talon: float, paire: Mesh) -> void:
	var mu: MultiMesh = MultiMesh.new()
	mu.transform_format = MultiMesh.TRANSFORM_3D
	mu.use_colors = true
	mu.mesh = paire
	mu.instance_count = N_FENTES
	for i in range(N_FENTES):
		mu.set_instance_transform(i, pose_skis(ORDRE_FENTES[i], k, y_talon))
	mu.visible_instance_count = 0
	var mi: MultiMeshInstance3D = MultiMeshInstance3D.new()
	mi.name = "SkisFentes"
	mi.multimesh = mu
	mi.visible = false
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.visibility_range_end = v.portee_passagers()
	mi.visibility_range_end_margin = 10.0
	cab.add_child(mi)
	v.skis_fentes = mi


## Fentes à skis seules (quads sombres sur le plancher, Y_PL), pour un plancher qui n'en a pas (Omega V du modèle).
static func fentes_seules(k: float) -> ArrayMesh:
	var p: Pile = Pile.new()
	for i in range(N_FENTES):
		var c: Vector3 = fente(i, k) + Vector3(0, 0.004, 0)
		var u: Vector3 = Vector3(cos(A_FENTE), 0, sin(A_FENTE)) * FENTE.x * 0.5
		var w: Vector3 = Vector3(-sin(A_FENTE), 0, cos(A_FENTE)) * FENTE.y * 0.5
		p.quad("joint", c - u - w, c + u - w, c + u + w, c - u + w, Vector3.UP)
	return p.maillage(func(m: String) -> Material: return matiere(m))


## Skis dans les fentes : ceux du joueur et des passagers dessinés (trois sur quatre en ont, ESTIMÉ).
static func maj_skis(v: VehiculeRemontee) -> void:
	var n: int = mini((v._pax_n * 3 + 2) / 4 + (1 if v._skis_joueur else 0), N_FENTES)
	if n > 0 and not v.skis_fentes.has_meta("a_lui"):
		# (véhicule copié d'un modèle : ses skis à lui, à la première occupation)
		# (refait instance par instance : duplicate() recopie le tampon avant le nombre d'instances — « Cannot set a
		# buffer on a Multimesh that is a different size »)
		var m0: MultiMesh = v.skis_fentes.multimesh
		var mu: MultiMesh = MultiMesh.new()
		mu.transform_format = MultiMesh.TRANSFORM_3D
		mu.use_colors = true
		mu.mesh = m0.mesh
		mu.instance_count = m0.instance_count
		for i in range(mu.instance_count):
			mu.set_instance_transform(i, m0.get_instance_transform(i))
			mu.set_instance_color(i, COULEURS_SKIS[(i + v.numero * 5) % COULEURS_SKIS.size()])
		v.skis_fentes.multimesh = mu
		v.skis_fentes.set_meta("a_lui", true)
	if v.skis_fentes.has_meta("a_lui"):
		v.skis_fentes.multimesh.visible_instance_count = n
	v.skis_fentes.visible = n > 0


## Suspente en caisson galvanisé cintré, poutre horizontale sur quatre pattes à silentblocs, levier des portes et son
## câble sous gaine jusqu'au linteau, barrette.
static func suspente(v: VehiculeRemontee, hs: float) -> void:
	var leger: bool = OS.has_feature("web") or PerfManager.allege
	var y0: float = -hs - 0.10
	var n3: Node3D = Node3D.new()
	n3.name = "SuspenteModele"
	v.add_child(n3)
	var yb: float = y0 + 0.60
	var a: Vector3 = v.pivot
	var b: Vector3 = Vector3(0.56, minf(a.y - 0.45, -0.45), 0)
	var pts: PackedVector3Array = PackedVector3Array([a])
	var n: int = 7 if leger else 14
	for i in range(n + 1):
		var u: float = float(i) / n
		var w: float = 1.0 - u
		pts.append(b * w * w * w + Vector3(0.67, lerpf(b.y, yb, 0.45), 0) * 3.0 * w * w * u + Vector3(0.62, yb, 0) * 3.0 * w * u * u + Vector3(0.10, yb, 0) * u * u * u)
	RemonteeKit.caisson(n3, pts, 0.10, 0.12, 0.085, "galva_pylone")
	RemonteeKit.poutre(n3, Vector3(0.12, yb, 0), Vector3(-0.42, yb, 0), 0.10, 0.12, "galva_pylone")
	for x in [0.06, -0.36]:
		RemonteeKit.cylindre(n3, 0.035, 0.035, 0.15, Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(x, yb, 0)), "noir_mat", 8)
		for sz in [-1.0, 1.0]:
			var pied: Vector3 = Vector3(x + (0.05 if x > 0 else -0.05), y0 + Y_TOIT - 0.01, sz * 0.24)
			RemonteeKit.poutre(n3, Vector3(x, yb, sz * 0.055), pied, 0.06, 0.018, "galva_pylone")
			RemonteeKit.cylindre(n3, 0.04, 0.045, 0.045, Transform3D(Basis.IDENTITY, pied), "noir_mat", 8)
	# levier : console sur le bras, axe en travers, ressort, galet
	v._mi_suspente = LEVIER
	RemonteeKit.boite_en(n3, Vector3(0.16, 0.09, 0.05), Vector3(LEVIER.x - 0.10, LEVIER.y, LEVIER.z - 0.01), "galva_pylone")
	var trav: Basis = Basis(Vector3.FORWARD, PI * 0.5)
	RemonteeKit.cylindre(n3, 0.015, 0.015, 0.10, Transform3D(trav, LEVIER), "acier", 8)
	if not leger:
		RemonteeKit.ressort(n3, LEVIER + Vector3(-0.075, 0, 0), Vector3.RIGHT, 0.05, 0.028, 0.005, 4, "acier_noir")
	var lev: Node3D = Node3D.new()
	lev.name = "LevierPortes"
	lev.position = LEVIER
	lev.rotation.x = -angle_levier(0.0)
	lev.set_meta("cmd", "portes_rx")
	v.add_child(lev)
	RemonteeKit.poutre(lev, Vector3(-0.012, 0, 0), Vector3(-0.012, 0, LEVIER_L), 0.018, 0.045, "galva_pylone")
	RemonteeKit.cylindre(lev, R_GALET, R_GALET, 0.032, Transform3D(trav, Vector3(0.012, 0, LEVIER_L)), "noir_mat", 8 if leger else 14)
	v._commandes.append(lev)
	v.commande.merge({"portes_rampe": [LEVIER, LEVIER_L, LEVIER_A]})
	# gaine noire du levier au toit, barrette claire en travers du bras (dans le sens de la marche)
	var g: Curve3D = Curve3D.new()
	g.bake_interval = 0.12 if leger else 0.05
	for q in [[LEVIER + Vector3(-0.03, -0.05, 0.03), Vector3(0, -0.12, 0)], [Vector3(0.70, lerpf(-1.05, yb, 0.6), 0.075), Vector3(0, -0.22, 0)],
			[Vector3(0.44, yb - 0.10, 0.12), Vector3(-0.12, -0.10, 0)], [Vector3(0.36, y0 + Y_TOIT - 0.02, 0.12), Vector3(0, -0.08, 0)]]:
		g.add_point(q[0], -(q[1] as Vector3), q[1])
	RemonteeKit.tube(n3, g.get_baked_points(), 0.011, "noir_mat", 5)
	RemonteeKit.boite_en(n3, Vector3(0.012, 0.04, 0.46), Vector3(0.69, -1.22, 0), "blanc_plaque")


## Angle du levier au-dessus de l'horizontale pour une ouverture t : rampe en S, sans choc aux deux bouts.
static func angle_levier(t: float) -> float:
	return LEVIER_A * (2.0 * smoothstep(0.0, 1.0, clampf(t, 0.0, 1.0)) - 1.0)


## Centre du galet (repère du véhicule, balancement nul) pour une ouverture t.
static func galet(t: float) -> Vector3:
	var a: float = angle_levier(t)
	return LEVIER + Vector3(0.012, sin(a) * LEVIER_L, cos(a) * LEVIER_L)
