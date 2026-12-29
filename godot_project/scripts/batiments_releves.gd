## Bâtiments relevés de la station ouverte : `batiments.bin` (annexe du paquet, écrite par outils/batiments_releves.py).
## Chaque bâtiment est une liste de corps (contour et plan de toit lus au LiDAR) et une façade (matières, teintes, niveaux,
## balcons, fenêtres) lue sur photo ou estimée. Dans les zones du fichier ils remplacent les bâtiments de decor.bin ; sans
## décor haute définition et dans la page web, ils sont seuls. DecorPC les pose dans ses carrés, avec ses matières.
## Le fichier est contrôlé en entier avant tout usage : au moindre écart il est refusé, et l'ancien décor reste.
## (Sans class_name, et `dp` sans son type : DecorPC charge ce script, un cycle entre les deux noms ne se compile pas à froid.)
extends RefCounted

const FICHIER: String = "res://data/station/batiments.bin"
const TAILLE_MAX: int = 4 * 1024 * 1024
const BATIMENTS_MAX: int = 30000
const ZONES_MAX: int = 64
const HORIZON_DM: int = 1000000                # coordonnées admises, dm
const TETE_BATI: int = 40
const PENTE_NUE: float = 1.0                   # au-delà, la neige ne tient pas : brisis de tôle à la teinte du toit
const EP_RIVE: float = 0.24
const DEBORD: float = 0.45                     # avant-toit, m — ESTIMÉ (l'emprise de la carte est tantôt le mur, tantôt le toit)

## Zones remplacées : [centre, rayon].
var zones: Array = []
## Bâtiments : {c, style, estime, etage, n_bas, n_haut, balcons, cotes, fenetres, g_murs, g_bas, g_haut, murs, bas, haut, balcon,
## toit, niveau, corps: [{pts, h, a, b, pied}], tir}
var batiments: Array = []


static func octets() -> PackedByteArray:
	var brut: PackedByteArray = DonneesStation.octets("batiments.bin", FICHIER)
	return brut if brut.size() >= 16 and brut.size() <= TAILLE_MAX and brut.slice(0, 4).get_string_from_ascii() == "PNBR" else PackedByteArray()


static var _present: Dictionary = {}           # identifiant de station → vrai s'il y a un fichier recevable


static func disponible() -> bool:
	if not _present.has(DonneesStation.id_station):
		_present[DonneesStation.id_station] = not octets().is_empty()
	return _present[DonneesStation.id_station]


## Lit et contrôle tout le fichier. Faux (et rien de gardé) s'il manque ou s'il est mal formé.
func lire(b: PackedByteArray) -> bool:
	zones = []
	batiments = []
	if b.is_empty():
		return false
	var raison: String = _lire(b)
	if raison != "":
		zones = []
		batiments = []
		push_error("Bâtiments relevés : batiments.bin refusé (%s)" % raison)
		return false
	return true


func _lire(b: PackedByteArray) -> String:
	var fin: int = b.size()
	if fin < 16 or fin > TAILLE_MAX or b.slice(0, 4).get_string_from_ascii() != "PNBR" or b.decode_u32(4) != 1:
		return "en-tête"
	var nz: int = b.decode_u32(8)
	var nb: int = b.decode_u32(12)
	if nz < 1 or nz > ZONES_MAX or nb > BATIMENTS_MAX or 16 + 12 * nz + TETE_BATI * nb > fin:
		return "nombres"
	var o: int = 16
	for i in range(nz):
		var zx: int = b.decode_s32(o)
		var zz: int = b.decode_s32(o + 4)
		var zr: int = b.decode_u32(o + 8)
		if absi(zx) > HORIZON_DM or absi(zz) > HORIZON_DM or zr > 200000:
			return "zone"
		zones.append([Vector2(zx, zz) * 0.1, float(zr) * 0.1])
		o += 12
	for i in range(nb):
		if o + TETE_BATI > fin:
			return "fin prématurée"
		var nc: int = b[o]
		var x0: int = b.decode_s32(o + 30)
		var z0: int = b.decode_s32(o + 34)
		if nc < 1 or b[o + 1] > 4 or b[o + 3] < 100 or b[o + 3] > 200 or b[o + 6] > 3 or b[o + 8] > 4 or b.decode_u16(o + 38) > 400 or absi(x0) > HORIZON_DM or absi(z0) > HORIZON_DM:
			return "bâtiment %d" % i
		for k in [9, 10, 11]:
			if b[o + k] > 9 or b[o + k] == 7 or b[o + k] == 4:
				return "matière du bâtiment %d" % i
		var c0: Vector2 = Vector2(x0, z0) * 0.1
		var f: Dictionary = {"c": c0, "style": int(b[o + 1]), "estime": int(b[o + 2]), "etage": float(b[o + 3]) * 0.02,
			"n_bas": int(b[o + 4]), "n_haut": int(b[o + 5]), "balcons": int(b[o + 6]), "cotes": int(b[o + 7]), "fenetres": int(b[o + 8]),
			"g_murs": int(b[o + 9]), "g_bas": int(b[o + 10]), "g_haut": int(b[o + 11]), "murs": _mate(_rvb(b, o + 12)), "bas": _mate(_rvb(b, o + 15)),
			"haut": _mate(_rvb(b, o + 18)), "balcon": _mate(_rvb(b, o + 21)), "toit": _rvb(b, o + 24), "niveau": float(b.decode_s16(o + 28)) * 0.01,
			"fleche": float(b.decode_u16(o + 38)) * 0.1, "corps": [], "tir": hash(Vector2i(x0, z0))}
		o += TETE_BATI
		for j in range(nc):
			if o + 8 > fin:
				return "fin prématurée"
			var n: int = b[o]
			var sa: int = b.decode_s16(o + 4)
			var sb: int = b.decode_s16(o + 6)
			if n < 3 or b[o + 1] > 1 or o + 8 + 5 * n > fin or absi(sa) > 3000 or absi(sb) > 3000:
				return "corps %d du bâtiment %d" % [j, i]
			var pts: PackedVector2Array = PackedVector2Array()
			for k in range(n):
				pts.append(c0 + Vector2(b.decode_s16(o + 8 + 4 * k), b.decode_s16(o + 10 + 4 * k)) * 0.1)
			(f["corps"] as Array).append({"pts": pts, "h": float(b.decode_s16(o + 2)) * 0.01, "a": float(sa) * 0.001, "b": float(sb) * 0.001,
				"tour": b[o + 1] == 1, "pied": b.slice(o + 8 + 4 * n, o + 8 + 5 * n)})
			o += 8 + 5 * n
		batiments.append(f)
	return "" if o == fin else "octets en trop"


static func _rvb(b: PackedByteArray, o: int) -> Color:
	return Color(float(b[o]) / 255.0, float(b[o + 1]) / 255.0, float(b[o + 2]) / 255.0)


## Teinte lue sur une photo prise au soleil → teinte de matière. Mesuré sur les mêmes vues (28/12/2026), rapporté à la neige de
## chaque image : murs clairs 0,45 à 0,65 sur les photos contre 0,70 à 0,87 dans le jeu, bois 0,12 à 0,27 contre 0,02 à 0,11,
## rouges un tiers trop saturés. Donc un contraste resserré et une couleur assagie, la même règle pour toutes les teintes.
static func _mate(c: Color) -> Color:
	var l: Color = c.srgb_to_linear()
	var y: float = maxf(l.get_luminance(), 0.002)
	l = l.lerp(Color(y, y, y), 0.32) * (0.48 * pow(y, 0.64) / y)
	return Color(minf(l.r, 1.0), minf(l.g, 1.0), minf(l.b, 1.0)).linear_to_srgb()


func dans_zone(c: Vector2) -> bool:
	for z in zones:
		if c.distance_squared_to(z[0]) < float(z[1]) * float(z[1]):
			return true
	return false


## Pose un bâtiment sur le sol du jeu (fil principal : lit le relief). Le sol moyen relevé et celui du jeu sont pris aux mêmes
## points : avec le relief au mètre l'écart est nul, avec un relief plus grossier le bâtiment suit le sol affiché.
static func poser(f: Dictionary, sol: Callable) -> void:
	var s: float = 0.0
	var n: int = 0
	var long_porte: float = 0.0
	f["porte"] = Vector2i(-1, -1)
	for j in range((f["corps"] as Array).size()):
		var c: Dictionary = f["corps"][j]
		var pts: PackedVector2Array = c["pts"]
		var sols: PackedFloat32Array = PackedFloat32Array()
		for p in pts:
			var y: float = sol.call(p)
			sols.append(y)
			s += y
			n += 1
		c["sols"] = sols
		for i in range(pts.size()):
			var lg: float = pts[i].distance_to(pts[(i + 1) % pts.size()])
			if (c["pied"] as PackedByteArray)[i] == 0 and lg > long_porte:
				long_porte = lg
				f["porte"] = Vector2i(j, i)
	f["y"] = s / float(maxi(n, 1))
	f["halos"] = []
	f["mat"] = []
	var dp: Vector2i = f["porte"]
	if dp.x < 0 or long_porte < 3.0:
		f["porte"] = Vector2i(-1, -1)
		return
	var q: PackedVector2Array = f["corps"][dp.x]["pts"]
	var a: Vector2 = q[(dp.y + 1) % q.size()]
	var t: Vector2 = (q[dp.y] - a) / long_porte
	var nm: Vector2 = Vector2(-t.y, t.x)
	var m: Vector2 = a + t * (long_porte * 0.5)
	f["seuil"] = sol.call(m + nm * 0.8)
	f["entree"] = [m, nm]                      # (le bourrelet de la rue s'ouvre devant : RoutesDecor)
	if int(f["style"]) != 3:
		(f["halos"] as Array).append(_halo_sol(m + nm * 1.8, 5.0, HALO_PORTE, sol, nm, m))


## Voisin retiré (gare à sa place) : les murs de `f` qu'il cachait en entier redeviennent visibles, jusqu'au sol.
static func rouvrir(f: Dictionary, retire: Dictionary) -> void:
	for c in f["corps"]:
		var pts: PackedVector2Array = c["pts"]
		var pied: PackedByteArray = c["pied"]
		for i in range(pts.size()):
			if pied[i] != 255:
				continue
			var a: Vector2 = pts[i]
			var b: Vector2 = pts[(i + 1) % pts.size()]
			var t: Vector2 = (b - a).normalized()
			var m: Vector2 = (a + b) * 0.5 + Vector2(t.y, -t.x) * 0.35
			for c2 in retire["corps"]:
				if Geometry2D.is_point_in_polygon(m, c2["pts"]):
					pied[i] = 0
					break
		c["pied"] = pied


## Près d'une gare, où le sol du jeu est aplani, un voisin peut être posé plus bas que le relevé : le mur qui le domine reprend
## au toit que le voisin a vraiment, et ses étages reçoivent leurs fenêtres (grand mur aveugle au bas d'Aime 2000, 29/12/2026).
static func recaler(f: Dictionary, voisins: Array) -> void:
	for c in f["corps"]:
		var pts: PackedVector2Array = c["pts"]
		var pied: PackedByteArray = c["pied"]
		for i in range(pts.size()):
			if pied[i] == 0 or pied[i] == 255:
				continue
			var a: Vector2 = pts[i]
			var b: Vector2 = pts[(i + 1) % pts.size()]
			var t: Vector2 = (b - a).normalized()
			var m: Vector2 = (a + b) * 0.5 + Vector2(t.y, -t.x) * 0.35
			var y: float = -INF
			for g in voisins:
				for c2 in g["corps"]:
					if Geometry2D.is_point_in_polygon(m, c2["pts"]):
						y = maxf(y, toit_en(g, c2, m))
			if y == -INF:
				pied[i] = 0
			elif float(f["y"]) + float(pied[i] - 61) * 0.3 - y > 1.5:
				if not c.has("pied_y"):
					c["pied_y"] = {}
				c["pied_y"][i] = y
		c["pied"] = pied


## Lampadaire devant l'entrée d'un immeuble, à l'écart des murs, des pistes et des autres (fil principal ; `libre` : place nue ?).
static func eclairer(f: Dictionary, sol: Callable, libre: Callable) -> bool:
	if int(f["style"]) in [0, 3] or (f["porte"] as Vector2i).x < 0:
		return false
	var dp: Vector2i = f["porte"]
	var q: PackedVector2Array = f["corps"][dp.x]["pts"]
	var a: Vector2 = q[(dp.y + 1) % q.size()]
	var t: Vector2 = (q[dp.y] - a).normalized()
	var nm: Vector2 = Vector2(-t.y, t.x)
	var m: Vector2 = (a + q[dp.y]) * 0.5
	for e in [Vector2(5.0, 6.0), Vector2(-5.0, 6.0), Vector2(8.0, 4.0), Vector2(-8.0, 4.0), Vector2(12.0, 3.0), Vector2(-12.0, 3.0), Vector2(5.0, 3.0), Vector2(-5.0, 3.0)]:
		var p: Vector2 = m + t * e.x + nm * e.y
		if bool(libre.call(p)):
			(f["halos"] as Array).append(_halo_sol(p, 9.0, HALO_LAMPE, sol))
			f["mat"] = [p, float(sol.call(p)), -nm]
			return true
	return false


const COULEUR_LAMPE: Color = Color(1.0, 0.80, 0.52)      # celle des candélabres des gares (EclairagesNuit)
const HALO_PORTE: float = 0.38                            # racine de la clarté ajoutée au centre — ESTIMÉ, réglé sur captures
const HALO_LAMPE: float = 0.46
const H_LAMPE: float = 5.0


## Halo posé sur la neige : [centre, force, [[point, éloignement 0 à 1], …]] en trois couronnes de dix points. `nm`, `m` : mur à
## ne pas traverser.
static func _halo_sol(c: Vector2, r: float, force: float, sol: Callable, nm: Vector2 = Vector2.ZERO, m: Vector2 = Vector2.ZERO) -> Array:
	var pts: Array = [[Vector3(c.x, float(sol.call(c)) + 0.12, c.y), 0.0]]
	for k in range(1, 4):
		for i in range(10):
			var p: Vector2 = c + Vector2.from_angle(TAU * float(i) / 10.0) * (r * float(k) / 3.0)
			if nm != Vector2.ZERO:
				p -= nm * minf((p - m).dot(nm), 0.0)
			pts.append([Vector3(p.x, float(sol.call(p)) + 0.12, p.y), float(k) / 3.0])
	return [c, force, pts]


static func _lueur(d: Dictionary) -> SurfaceTool:
	if not d.has("f_halo"):
		var st0 := SurfaceTool.new()
		st0.begin(Mesh.PRIMITIVE_TRIANGLES)
		d["f_halo"] = st0
	return d["f_halo"]


static func _sommet(st: SurfaceTool, p: Vector3, force: float) -> void:
	st.set_color(Color(COULEUR_LAMPE.r * force, COULEUR_LAMPE.g * force, COULEUR_LAMPE.b * force))
	st.add_vertex(p)


## (fil de travail) Halos, mât et tête du lampadaire d'un bâtiment.
static func _lampes(dp: Node3D, d: Dictionary, f: Dictionary) -> void:
	for h in f["halos"]:
		var st: SurfaceTool = _lueur(d)
		var p: Array = h[2]
		for k in range(3):
			for i in range(10):
				var i2: int = (i + 1) % 10
				var o0: int = 0 if k == 0 else 1 + 10 * (k - 1) + i
				var o1: int = 0 if k == 0 else 1 + 10 * (k - 1) + i2
				for s in ([o0, 1 + i, 1 + i2] if k == 0 else [o0, 1 + 10 * k + i, 1 + 10 * k + i2, o0, 1 + 10 * k + i2, o1]):
					var e: float = 1.0 - float(p[s][1])
					_sommet(st, p[s][0], float(h[1]) * e * (0.6 + 0.4 * e))
	if (f["mat"] as Array).is_empty():
		return
	var b: Vector3 = _v(f["mat"][0], f["mat"][1])
	var bras: Vector2 = f["mat"][2]
	d["#teinte"] = {}
	dp._boite(d, "f_poutre", b - Vector3(0.06, 0.4, 0.06), Vector3(0.12, 0, 0), Vector3(0, 0, 0.12), Vector3(0, H_LAMPE + 0.4, 0))
	dp._boite(d, "f_poutre", b + Vector3(0, H_LAMPE - 0.08, 0) - _v(Vector2(-bras.y, bras.x) * 0.1, 0.0), _v(Vector2(-bras.y, bras.x) * 0.2, 0.0), _v(bras * 0.9, 0.0), Vector3(0, 0.08, 0))
	var t: Vector3 = b + _v(bras * 0.7, H_LAMPE - 0.14)
	var tete: SurfaceTool = _lueur(d)
	for s in [[-1, 0, 0], [1, 0, 0], [0, 0, 1], [0, 0, -1]]:
		for v in [Vector3(s[0], 0, s[2]) * 0.16, Vector3(-s[2], 0, s[0]) * 0.16, Vector3(0, -0.16, 0)]:
			_sommet(tete, t + v, 1.0)


## Lueur d'une applique sur un mur, bornée au mur.
static func _lueur_mur(d: Dictionary, p: Vector2, t: Vector2, nm: Vector2, y: float, gauche: float, droite: float, haut: float) -> void:
	var st: SurfaceTool = _lueur(d)
	var o: Vector3 = _v(p + nm * 0.10, y)
	for i in range(10):
		var l: Array = []
		for k in [i, i + 1]:
			var e: Vector2 = Vector2.from_angle(TAU * float(k) / 10.0) * 2.6
			l.append(o + _v(t * clampf(e.x, -gauche, droite), minf(e.y, haut)))
		_sommet(st, o, 0.42)
		_sommet(st, l[0], 0.0)
		_sommet(st, l[1], 0.0)
	# applique
	for s in [Vector3(0, 0.12, 0), Vector3(0, -0.12, 0)]:
		_sommet(st, o + _v(t * 0.14, 0.0), 1.0)
		_sommet(st, o - _v(t * 0.14, 0.0), 1.0)
		_sommet(st, o + s + _v(nm * 0.12, 0.0), 1.0)


static func toit_en(f: Dictionary, c: Dictionary, p: Vector2) -> float:
	var q: Vector2 = p - (f["c"] as Vector2)
	return float(f["y"]) + float(c["h"]) + float(c["a"]) * q.x + float(c["b"]) * q.y


static func _mur(d: Dictionary, genre: int, teinte: Color) -> SurfaceTool:
	if not d.has("f_mur"):
		var st0 := SurfaceTool.new()
		st0.begin(Mesh.PRIMITIVE_TRIANGLES)
		d["f_mur"] = st0
	teinte.a = (float(genre) + 0.5) / 16.0
	(d["f_mur"] as SurfaceTool).set_color(teinte)
	return d["f_mur"]


## (fil de travail) Un corps de bâtiment : murs par bandes de matière, fenêtres et balcons aux étages, toit et neige.
## `d` : surfaces du carré ; avec « #detail », seulement ce qui se voit de près (linteaux, garde-corps), par les outils de DecorPC.
## Rend le nombre de fenêtres dessinées (bancs : façades aveugles).
static func corps(dp: Node3D, d: Dictionary, f: Dictionary, j: int, leger: bool = false) -> int:
	var baies: int = 0
	var c: Dictionary = f["corps"][j]
	if bool(c["tour"]):
		# cage d'escalier ronde, tout entière dans la matière du bas
		f = f.duplicate()
		f.merge({"g_murs": f["g_bas"], "murs": f["bas"], "n_bas": 0, "n_haut": 0, "balcons": 0}, true)
	var pts: PackedVector2Array = c["pts"]
	var pied: PackedByteArray = c["pied"]
	var pied_y: Dictionary = c.get("pied_y", {})      # (recaler)
	var sols: PackedFloat32Array = c["sols"]
	var n: int = pts.size()
	var det: bool = bool(d.get("#detail", false))
	var tir: int = int(f["tir"]) + 37 * j
	var H: float = f["etage"]
	var y_ref: float = f["y"]
	var y_niv: float = y_ref + float(f["niveau"])
	var bv: Color = f["balcon"]
	bv.a = 1.0
	d["#teinte"] = {"f_bois": bv, "f_vert": bv, "f_crepi": f["murs"], "#volet": Color(0.30, 0.22, 0.17), "#bois": bv}
	var debords: PackedFloat32Array = PackedFloat32Array()
	debords.resize(n)
	var pente: float = Vector2(c["a"], c["b"]).length()
	var nu: bool = pente > PENTE_NUE
	# (le bas du bardage du haut est de niveau sur tout le corps, compté depuis son égout le plus bas)
	var y_haut: float = INF
	for p in pts:
		y_haut = minf(y_haut, toit_en(f, c, p))
	y_haut -= (float(f["n_haut"]) - 0.4) * H
	for i in range(n):
		var i2: int = (i + 1) % n
		if pied[i] == 255:
			continue
		# (de B vers A : dehors à droite, comme les outils de DecorPC)
		var a: Vector2 = pts[i2]
		var b: Vector2 = pts[i]
		var lg: float = a.distance_to(b)
		if lg < 0.05:
			continue
		var ya: float = toit_en(f, c, a)
		var yb: float = toit_en(f, c, b)
		var au_sol: bool = pied[i] == 0
		var y0: float = minf(sols[i], sols[i2]) - 0.6 if au_sol else float(pied_y.get(i, y_ref + float(pied[i] - 61) * 0.3)) - 0.35
		var y_h: float = minf(ya, yb)
		if maxf(ya, yb) - y0 < 0.4:
			continue
		if y_h - y0 > 1.0:
			debords[i] = DEBORD if not nu else 0.06
		y0 = minf(y0, y_h)
		var t: Vector2 = (b - a) / lg
		var nm: Vector2 = Vector2(-t.y, t.x)
		# (sur une pente, le premier étage est celui qui sort de terre au point bas ; plus haut, chaque baie regarde son sol)
		var e_min: int = ceili((minf(sols[i], sols[i2]) - y_niv) / H - 0.2) if au_sol else ceili((y0 + 0.35 - y_niv) / H - 0.12)
		var y_rdc: float = y_niv + float(e_min) * H
		if not det:
			# (mur au-dessus d'un voisin plus bas : son pied, caché, descend quand même au sol. Près d'une gare le sol du jeu est
			# aplani et le voisin posé plus bas que le relevé, ou retiré : le mur s'arrêtait en l'air, à Aime 2000)
			var y_m: float = y0 if au_sol else minf(y0, minf(sols[i], sols[i2]) - 0.6)
			_bandes(dp, d, f, a, b, y0, ya, yb, y_rdc if au_sol else y_niv, y_haut, y_m)
			if not leger and au_sol and posmod(int(f["tir"]), 3) == 0 and lg > 5.0 and not nu and y_h - y0 < 16.0:
				dp._guirlande(d, a, b, nm, y_h - 0.35)
		if nu or lg < 1.9 or int(f["style"]) == 3 and lg < 4.0:
			continue
		baies += _ouvertures(dp, d, f, a, b, t, nm, lg, ya, yb, e_min, au_sol, f["porte"] == Vector2i(j, i), tir + 101 * i, leger,
			sols[i2] if au_sol else -INF, sols[i] if au_sol else -INF)
	if not det:
		_toit(dp, d, f, c, debords, nu, tir)
		if j == 0:
			_lampes(dp, d, f)
		if j == 0 and float(f["fleche"]) > 0.0:
			_fleche(dp, d, f)
	return baies


## Murs d'une arête : bas, murs, haut. La pointe d'un pignon prend la matière du haut.
static func _bandes(dp: Node3D, d: Dictionary, f: Dictionary, a: Vector2, b: Vector2, y0: float, ya: float, yb: float, y_rdc: float, y_haut: float, y_m: float) -> void:
	var y_h: float = minf(ya, yb)
	var H: float = f["etage"]
	var y1: float = clampf(y_rdc + float(f["n_bas"]) * H - 0.15, y0, y_h) if int(f["n_bas"]) > 0 else y0
	var y2: float = clampf(y_haut, y1, y_h) if int(f["n_haut"]) > 0 else y_h
	# (un mur trop bas pour trois bandes garde les murs, pas un bas qui mange tout)
	if y_h - y0 < 1.6 * H and int(f["n_bas"]) > 0:
		y1 = minf(y1, y0 + 1.0)
	# (la bande la plus basse descend jusqu'à y_m)
	if y1 > y0 + 0.01:
		dp._quad(_mur(d, f["g_bas"], f["bas"]), _v(a, y_m), _v(b, y_m), _v(b, y1), _v(a, y1))
		y_m = y1
	var pointe: bool = absf(ya - yb) > 0.02
	var en_haut: bool = int(f["n_haut"]) > 0
	if y2 > y1 + 0.01 or (pointe and not en_haut):
		var va: float = ya if not en_haut else y2
		var vb: float = yb if not en_haut else y2
		dp._quad(_mur(d, f["g_murs"], f["murs"]), _v(a, y_m), _v(b, y_m), _v(b, vb), _v(a, va))
		y_m = y2
	if en_haut and maxf(ya, yb) > y2 + 0.01:
		dp._quad(_mur(d, f["g_haut"], f["haut"]), _v(a, y_m), _v(b, y_m), _v(b, yb), _v(a, ya))


static func _v(q: Vector2, y: float) -> Vector3:
	return Vector3(q.x, y, q.y)


## Fenêtres, porte et balcons d'un mur, sur la grille d'étages du bâtiment.
static func _ouvertures(dp: Node3D, d: Dictionary, f: Dictionary, a: Vector2, b: Vector2, t: Vector2, nm: Vector2, lg: float,
		ya: float, yb: float, e_min: int, au_sol: bool, porte: bool, tir: int, leger: bool, sa: float, sb: float) -> int:
	var genre: int = f["fenetres"]
	var baies: int = 0
	var y_porte: float = INF
	if porte:
		# entrée au milieu de la plus longue façade de plain-pied, sur son pas de porte, et son applique
		var ps: Vector2 = a + t * (lg * 0.5)
		y_porte = maxf(float(f["seuil"]), minf(sa, sb)) + 0.12
		var y_mur: float = (ya + yb) * 0.5
		if y_porte + 2.5 > y_mur:
			y_porte = INF
		else:
			var immeuble: bool = int(f["style"]) != 0
			dp._porte(d, ps, t, nm, y_porte, int(f["style"]))
			dp._boite(d, "f_gris", _v(ps - t * (1.5 if immeuble else 0.9), y_porte - 1.0), _v(t * (3.0 if immeuble else 1.8), 0.0), Vector3(0, 0.98, 0), _v(nm * 1.5, 0.0))
			if not bool(d.get("#detail", false)) and int(f["style"]) != 3:
				_lueur_mur(d, ps, t, nm, y_porte + 2.25, lg * 0.5, lg * 0.5, y_mur - y_porte - 2.3)
	if genre == 4:
		return baies
	var H: float = f["etage"]
	var y_niv: float = float(f["y"]) + float(f["niveau"])
	var pas: float = [2.9, 3.3, 2.8, 3.4, 3.0][genre]
	var nf: int = maxi(1, int(lg / pas))
	pas = lg / float(nf)
	var cotes: int = (1 if nm.y < -0.38 else 0) | (4 if nm.y > 0.38 else 0) | (2 if nm.x > 0.38 else 0) | (8 if nm.x < -0.38 else 0)
	var bal: int = f["balcons"]
	if (cotes & int(f["cotes"])) == 0 or lg < 4.2 or int(f["style"]) >= 2:
		bal = 0
	var y_mx: float = maxf(ya, yb)
	var e: int = e_min - 1
	var n_bal: int = 0
	var y_bal0: float = INF
	while e < e_min + 40:
		e += 1
		var yp: float = y_niv + float(e) * H
		if yp + 2.0 > y_mx:
			break
		var balcon: bool = bal > 0 and (yp > maxf(sa, sb) + 1.8 or not au_sol) and yp + 2.2 < minf(ya, yb)
		var w: float = 0.60
		var h: float = 1.2
		var dy: float = 0.95
		if genre == 1:
			w = 1.05
			dy = 0.75
			h = 1.4
		elif genre == 2:
			w = pas * 0.46
			h = 1.3
		if balcon:
			dy = 0.12
			h = 2.05
			w = maxf(w, 0.8)
		w = minf(w, pas * 0.47)
		for k in range(nf):
			var u: float = (float(k) + 0.5) * pas
			var haut: float = minf(lerpf(ya, yb, clampf((u - w) / lg, 0.0, 1.0)), lerpf(ya, yb, clampf((u + w) / lg, 0.0, 1.0)))
			var sol_u: float = lerpf(sa, sb, u / lg) if au_sol else -INF
			if yp < sol_u - 0.3 * H:
				continue
			if absf(u - lg * 0.5) < w + 1.3 and yp + dy < y_porte + 2.75 and yp + dy + h > y_porte - 0.1:
				continue
			if yp + dy + h > haut - 0.25 or (genre == 3 and hash(Vector3i(tir, k, e)) % 3 != 0):
				continue
			dp._fenetre(d, a + t * u, t, nm, yp + dy, w, h, false, hash(Vector3i(tir & 0xfffffff, k, e)))
			baies += 1
		if not balcon:
			continue
		n_bal += 1
		y_bal0 = minf(y_bal0, yp)
		if bal == 2:
			# (un balcon pour deux fenêtres, décalé d'un bâtiment à l'autre)
			var k2: int = 0
			while k2 < nf:
				var m: int = mini(2, nf - k2)
				dp._balcon(d, a + t * (float(k2) * pas + 0.35), a + t * (float(k2 + m) * pas - 0.35), nm, yp - 0.02, 1.15)
				k2 += m
		else:
			dp._balcon(d, a + t * 0.25, b - t * 0.25, nm, yp - 0.02, 1.25)
	if bal == 3 and n_bal > 0 and not leger:
		# loggias : refends entre les appartements, du premier balcon à l'égout
		var hs: float = minf(ya, yb) - 0.1 - y_bal0
		var nr: int = maxi(1, nf / 2)
		for k3 in range(nr + 1):
			dp._boite(d, "f_crepi", _v(a + t * (0.1 + (lg - 0.4) * float(k3) / float(nr)), y_bal0 - 0.15), _v(t * 0.2, 0.0), Vector3(0, hs, 0), _v(nm * 1.3, 0.0), false, 0)
	return baies


## Toit d'un corps : rive à la teinte lue sur la photo aérienne, manteau de neige ; les avant-toits ne débordent que des murs
## visibles (jamais au-dessus d'un faîtage ou d'une noue).
static func _toit(dp: Node3D, d: Dictionary, f: Dictionary, c: Dictionary, debords: PackedFloat32Array, nu: bool, tir: int) -> void:
	var pts: PackedVector2Array = c["pts"]
	var n: int = pts.size()
	var q: PackedVector2Array = PackedVector2Array()
	for i in range(n):
		q.append(_coin(pts[(i - 1 + n) % n], pts[i], pts[(i + 1) % n], debords[(i - 1 + n) % n], debords[i]))
	var tri: PackedInt32Array = Geometry2D.triangulate_polygon(q)
	if tri.is_empty():
		q = pts
		tri = Geometry2D.triangulate_polygon(q)
	if tri.is_empty():
		q = Geometry2D.convex_hull(pts)
		q.resize(q.size() - 1)
		tri = Geometry2D.triangulate_polygon(q)
		debords.fill(0.0)
	var ne: float = 0.0 if nu else dp._neige_toit(int(f["tir"]), Vector2.ZERO)
	var teinte: Color = f["toit"]
	for i in range(n):
		if debords[i] <= 0.0:
			continue
		var i2: int = (i + 1) % n
		var a: Vector2 = q[i2]
		var b: Vector2 = q[i]
		if a.distance_to(b) < 0.05:
			continue
		var ya: float = toit_en(f, c, a)
		var yb: float = toit_en(f, c, b)
		dp._quad(_mur(d, 9, teinte), _v(a, ya - 0.06), _v(b, yb - 0.06), _v(b, yb + EP_RIVE), _v(a, ya + EP_RIVE))
		if ne > 0.0:
			dp._quad(_mur(d, 4, Color.WHITE), _v(a, ya + EP_RIVE), _v(b, yb + EP_RIVE), _v(b, yb + EP_RIVE + ne), _v(a, ya + EP_RIVE + ne))
			# (deux triangles orientés un par un : à l'angle où l'avant-toit finit sur le mur, le premier est vide et ne dit pas
			# de quel côté tourner l'autre ; la sous-face disparaissait, on voyait le ciel au-dessus du mur)
			var so: SurfaceTool = _mur(d, 5, Color(0.36, 0.24, 0.16))
			var m1: Vector3 = _v(pts[i], toit_en(f, c, pts[i]) - 0.06)
			var m2: Vector3 = _v(pts[i2], toit_en(f, c, pts[i2]) - 0.06)
			if b.distance_to(pts[i]) > 0.02:
				dp._tri_vers(so, _v(a, ya - 0.06), _v(b, yb - 0.06), m1, Vector3.DOWN)
			if a.distance_to(pts[i2]) > 0.02:
				dp._tri_vers(so, _v(a, ya - 0.06), m1, m2, Vector3.DOWN)
	var st: SurfaceTool = _mur(d, 4 if ne > 0.0 else 9, Color.WHITE if ne > 0.0 else teinte)
	var plus: float = EP_RIVE + ne
	for k in range(0, tri.size(), 3):
		var p: Array = [q[tri[k]], q[tri[k + 1]], q[tri[k + 2]]]
		dp._tri(st, _v(p[0], toit_en(f, c, p[0]) + plus), _v(p[1], toit_en(f, c, p[1]) + plus), _v(p[2], toit_en(f, c, p[2]) + plus), true)
	# souche de cheminée ou de ventilation (le relevé n'en garde pas de si petites : place et cotes ESTIMÉES)
	if int(f["style"]) > 1 or nu or tir % 2 != 0:
		return
	var m: Vector2 = Vector2.ZERO
	var r: Rect2 = Rect2(pts[0], Vector2.ZERO)
	for p2 in pts:
		m += p2 / float(n)
		r = r.expand(p2)
	if r.get_area() < 60.0 or not Geometry2D.is_point_in_polygon(m, pts):
		return
	var ax: Vector2 = (pts[1] - pts[0]).normalized()
	var tr: Vector2 = Vector2(-ax.y, ax.x)
	var yc: float = toit_en(f, c, m)
	dp._boite(d, "f_pierre", _v(m - ax * 0.4 - tr * 0.35, yc - 0.4), _v(ax * 0.8, 0.0), _v(tr * 0.7, 0.0), Vector3(0, 1.9, 0), false, 0)
	dp._boite(d, "f_neige", _v(m - ax * 0.5 - tr * 0.45, yc + 1.5), _v(ax, 0.0), _v(tr * 0.9, 0.0), Vector3(0, 0.22, 0), false, 0)


## Flèche d'un clocher : pyramide à huit pans de tôle au milieu du bâtiment, croix en bout (hauteur : celle de la fiche).
static func _fleche(dp: Node3D, d: Dictionary, f: Dictionary) -> void:
	var m: Vector2 = Vector2.ZERO
	var s: float = 0.0
	for c in f["corps"]:
		var pts: PackedVector2Array = c["pts"]
		for i in range(pts.size()):
			var q: Vector2 = pts[(i + 1) % pts.size()]
			var x: float = (pts[i] - pts[0]).cross(q - pts[0])
			m += ((pts[0] + pts[i] + q) / 3.0 - pts[0]) * x + pts[0] * x
			s += x
	if absf(s) < 0.1:
		return
	m /= s
	var y: float = INF
	for c in f["corps"]:
		y = minf(y, toit_en(f, c, m))
	var h: float = f["fleche"]
	var r: float = h * 0.20
	var pointe: Vector3 = _v(m, y + h)
	for k in range(8):
		var a: Vector2 = m + Vector2.from_angle(TAU * float(k) / 8.0) * r
		var b: Vector2 = m + Vector2.from_angle(TAU * float(k + 1) / 8.0) * r
		dp._tri_vers(_mur(d, 9, f["toit"]), _v(a, y - 0.8), _v(b, y - 0.8), pointe, _v((a + b) * 0.5 - m, 0.2))
	dp._boite(d, "f_poutre", pointe - Vector3(0.05, 0.4, 0.05), Vector3(0.1, 0, 0), Vector3(0, 0, 0.1), Vector3(0, 1.5, 0), false)
	dp._boite(d, "f_poutre", pointe + Vector3(-0.35, 0.6, -0.05), Vector3(0.7, 0, 0), Vector3(0, 0, 0.1), Vector3(0, 0.1, 0), false)


## Coin p d'un contour élargi de d1 le long de l'arête o → p et de d2 le long de p → s (contour de sens direct en x, z).
static func _coin(o: Vector2, p: Vector2, s: Vector2, d1: float, d2: float) -> Vector2:
	var t1: Vector2 = (p - o).normalized()
	var t2: Vector2 = (s - p).normalized()
	var n1: Vector2 = Vector2(t1.y, -t1.x)
	var n2: Vector2 = Vector2(t2.y, -t2.x)
	var det: float = n1.cross(n2)
	if absf(det) < 0.25:
		return p + (n1 if d1 > d2 else n2) * (maxf(d1, d2) if minf(d1, d2) > 0.0 else 0.0)
	var v: Vector2 = Vector2(d1 * n2.y - d2 * n1.y, d2 * n1.x - d1 * n2.x) / det
	return p + v.limit_length(1.1)
