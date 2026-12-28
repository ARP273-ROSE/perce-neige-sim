class_name SkieurMesh
extends RefCounted
## Skieurs réalistes (demande d'un utilisateur du 06/10/2026 : « redesign
## complètement les passagers pour qu'ils soient bien réalistes, mes
## skieurs »). Maillages procéduraux : formes organiques (tubes à section
## elliptique, ellipsoïdes), proportions d'un adulte de 1,75 m, tenue de
## ski complète. Repère : origine aux pieds (ou au sol sous l'assise),
## regard vers −Z, X à droite, Y en haut.
##
## Chaque sommet porte en UV2.x le numéro de sa PIÈCE (peau, veste,
## pantalon, chaussure…) : skieur.gdshader choisit les couleurs par
## passager (INSTANCE_CUSTOM = graines aléatoires), de sorte que tous les
## passagers d'un même maillage sont habillés différemment.
##
## Deux niveaux de détail dans le même maillage (LOD Godot, mêmes
## sommets) : complet de près, allégé au loin.

# --- Pièces (UV2.x) ---------------------------------------------------------
const P_PEAU: int = 0
const P_VESTE: int = 1
const P_VESTE2: int = 2        # empiècement (épaules), poignets, col
const P_PANTALON: int = 3
const P_CHAUSSURE: int = 4
const P_BOUCLE: int = 5        # boucles, carres (métal)
const P_SEMELLE: int = 6       # semelles, strap, fermeture éclair (noir)
const P_GANT: int = 7
const P_CASQUE: int = 8
const P_ECRAN: int = 9         # écran du masque / verres (miroir)
const P_MASQUE: int = 10       # monture et sangle
const P_SAC: int = 11
const P_BONNET: int = 12
const P_CHEVEUX: int = 13
const P_TOUR_COU: int = 14     # tour de cou (ou peau, selon le passager)
const P_SKI: int = 15          # dessus des skis
const P_SKI_MOTIF: int = 16
const P_SKI_SEMELLE: int = 17
const P_FIXATION: int = 18
const P_BATON: int = 19
const P_POIGNEE: int = 20
const P_SURF: int = 21
const P_TELEPHONE: int = 22
const P_POMPON: int = 23

const POSES: Array[String] = ["skis", "libre", "telephone", "enfant", "assis"]
# torse de la veste : [t de l'ourlet (0) au haut (1), demi-largeur, demi-
# épaisseur, décalage avant/arrière]
const PROFIL_TORSE: Array = [[0.0, 0.196, 0.142, -0.002], [0.12, 0.188, 0.136, 0.0], [0.30, 0.180, 0.130, 0.0],
	[0.50, 0.188, 0.134, -0.008], [0.68, 0.198, 0.140, -0.016], [0.80, 0.198, 0.130, -0.010],
	[0.88, 0.200, 0.120, -0.002], [0.94, 0.182, 0.108, 0.004], [0.98, 0.135, 0.094, 0.008], [1.0, 0.090, 0.084, 0.010]]


## Surface du torse (veste) à la hauteur relative t et au décalage latéral
## x : profondeur z de la face avant (sg = −1) ou arrière (sg = +1).
static func _z_torse(t: float, x: float, sg: float, k: float) -> float:
	var a: Array = PROFIL_TORSE[0]
	var b: Array = PROFIL_TORSE[PROFIL_TORSE.size() - 1]
	for i in range(PROFIL_TORSE.size() - 1):
		if t >= float(PROFIL_TORSE[i][0]) and t <= float(PROFIL_TORSE[i + 1][0]):
			a = PROFIL_TORSE[i]
			b = PROFIL_TORSE[i + 1]
			break
	var u: float = clampf((t - float(a[0])) / maxf(float(b[0]) - float(a[0]), 1e-6), 0.0, 1.0)
	var rx: float = lerpf(float(a[1]), float(b[1]), u) * k
	var rz: float = lerpf(float(a[2]), float(b[2]), u) * k
	var dz: float = lerpf(float(a[3]), float(b[3]), u) * k
	var q: float = clampf(x / rx, -0.98, 0.98)
	return dz + sg * rz * sqrt(1.0 - q * q)
# matériel tenu à droite (repère du passager) : main droite sur les skis
const ANCRE_SKIS: Vector3 = Vector3(0.34, 0.0, -0.03)
const ANCRE_BATONS: Vector3 = Vector3(0.44, 0.0, 0.06)
const ANCRE_SURF: Vector3 = Vector3(0.37, 0.0, -0.02)
const ANCRE_SKIS_ASSIS: Vector3 = Vector3(0.0, 0.0, -0.62)

const _AVANT_HORAIRE: bool = true   # convention Godot (cf. RollerMesh)


# --- Constructeur de maillage --------------------------------------------------

class Bati extends RefCounted:
	var v: PackedVector3Array = PackedVector3Array()
	var n: PackedVector3Array = PackedVector3Array()
	var u2: PackedVector2Array = PackedVector2Array()
	var i_haut: PackedInt32Array = PackedInt32Array()
	var i_bas: PackedInt32Array = PackedInt32Array()
	var lod: int = 0          # 0 : détail (i_haut), 1 : allégé (i_bas), 2 : les deux

	func pt(p: Vector3, nn: Vector3, part: int) -> int:
		v.append(p)
		n.append(nn.normalized() if nn.length() > 1e-9 else Vector3.UP)
		u2.append(Vector2(float(part), 0.0))
		return v.size() - 1

	func tri(a: int, b: int, c: int) -> void:
		var nr: Vector3 = n[a] + n[b] + n[c]
		var g: float = (v[b] - v[a]).cross(v[c] - v[a]).dot(nr)
		var horaire: bool = g < 0.0
		if horaire != SkieurMesh._AVANT_HORAIRE:
			var t: int = b
			b = c
			c = t
		if lod == 0 or lod == 2:
			i_haut.append_array([a, b, c])
		if lod == 1 or lod == 2:
			i_bas.append_array([a, b, c])

	func quad(a: int, b: int, c: int, d: int) -> void:
		tri(a, b, c)
		tri(a, c, d)

	## Grille (lignes × colonnes fermées en anneau si `anneau`).
	func grille(g: Array, anneau: bool) -> void:
		for r in range(g.size() - 1):
			var l0: Array = g[r]
			var l1: Array = g[r + 1]
			var nc: int = l0.size()
			var lim: int = nc if anneau else nc - 1
			for c in range(lim):
				var c1: int = (c + 1) % nc
				quad(l0[c], l1[c], l1[c1], l0[c1])

	func commit(mat: Material) -> ArrayMesh:
		var arrays: Array = []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = v
		arrays[Mesh.ARRAY_NORMAL] = n
		arrays[Mesh.ARRAY_TEX_UV2] = u2
		arrays[Mesh.ARRAY_INDEX] = i_haut
		var lods: Dictionary = {}
		if i_bas.size() > 0 and i_bas.size() < i_haut.size():
			lods[0.012] = i_bas      # ~1 cm d'écart : au-delà de quelques mètres
		var m: ArrayMesh = ArrayMesh.new()
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], lods)
		m.surface_set_material(0, mat)
		return m


# --- Primitives (émises deux fois : détail, puis allégé) ------------------------

static func _ellipsoide(b: Bati, c: Vector3, r: Vector3, rot: Basis, part: int,
		th0: float = 0.0, th1: float = PI) -> void:
	for niveau in [0, 1]:
		b.lod = niveau
		var nu: int = 14 if niveau == 0 else 7
		var nv: int = 9 if niveau == 0 else 4
		var g: Array = []
		for j in range(nv + 1):
			var th: float = lerpf(th0, th1, float(j) / float(nv))
			var ligne: Array = []
			for i in range(nu):
				var ph: float = TAU * float(i) / float(nu)
				var d: Vector3 = Vector3(sin(th) * cos(ph), cos(th), sin(th) * sin(ph))
				var p: Vector3 = c + rot * Vector3(d.x * r.x, d.y * r.y, d.z * r.z)
				var nn: Vector3 = rot * Vector3(d.x / r.x, d.y / r.y, d.z / r.z)
				ligne.append(b.pt(p, nn, part))
			g.append(ligne)
		b.grille(g, true)


## Tube à section elliptique le long d'une polyligne (membres, torse) :
## rx le long de `lat` (latéral), rz perpendiculaire. Bouts fermés au besoin.
static func _tube(b: Bati, pts: Array, rx: Array, rz: Array, part: int, lat: Vector3 = Vector3.RIGHT,
		bout0: bool = false, bout1: bool = false, parts: Array = []) -> void:
	for niveau in [0, 1]:
		b.lod = niveau
		var ns: int = 14 if niveau == 0 else 6
		var g: Array = []
		var axes: Array = []
		for k in range(pts.size()):
			var p0: Vector3 = pts[maxi(k - 1, 0)]
			var p1: Vector3 = pts[mini(k + 1, pts.size() - 1)]
			var t: Vector3 = (p1 - p0).normalized()
			var x: Vector3 = (lat - t * lat.dot(t)).normalized()
			if x.length() < 0.5:
				x = Vector3.FORWARD.cross(t).normalized()
			var z: Vector3 = t.cross(x).normalized()
			axes.append([x, z, t])
			var pk: int = parts[k] if k < parts.size() else part
			var pk_av: int = parts[k - 1] if (k > 0 and k - 1 < parts.size()) else pk
			# changement de pièce : l'anneau est dédoublé (couture nette)
			var passes: Array = [pk_av, pk] if pk_av != pk else [pk]
			for pp in passes:
				var ligne: Array = []
				for i in range(ns):
					var ph: float = TAU * float(i) / float(ns)
					var e: Vector3 = x * (cos(ph) * float(rx[k])) + z * (sin(ph) * float(rz[k]))
					var nn: Vector3 = x * (cos(ph) / float(rx[k])) + z * (sin(ph) / float(rz[k]))
					ligne.append(b.pt((pts[k] as Vector3) + e, nn, pp))
				g.append(ligne)
		# lignes d'un même anneau dédoublé : pas de facette entre elles
		for r in range(g.size() - 1):
			var l0: Array = g[r]
			var l1: Array = g[r + 1]
			if b.v[l0[0]].distance_to(b.v[l1[0]]) < 1e-7 and b.v[l0[1]].distance_to(b.v[l1[1]]) < 1e-7:
				continue
			var nc: int = l0.size()
			for c in range(nc):
				b.quad(l0[c], l1[c], l1[(c + 1) % nc], l0[(c + 1) % nc])
		for fin in [0, 1]:
			if (fin == 0 and not bout0) or (fin == 1 and not bout1):
				continue
			var k2: int = 0 if fin == 0 else pts.size() - 1
			var t2: Vector3 = (axes[k2] as Array)[2]
			var nn2: Vector3 = -t2 if fin == 0 else t2
			var pk2: int = parts[k2] if k2 < parts.size() else part
			var centre: int = b.pt(pts[k2], nn2, pk2)
			var bord: Array = []
			for idx in (g[0 if fin == 0 else g.size() - 1] as Array):
				bord.append(b.pt(b.v[idx], nn2, pk2))
			for i in range(bord.size()):
				b.tri(centre, bord[i], bord[(i + 1) % bord.size()])
	b.lod = 0


static func _boite(b: Bati, c: Vector3, h: Vector3, rot: Basis, part: int, deux_niveaux: bool = true) -> void:
	b.lod = 2 if deux_niveaux else 0
	var ax: Array = [rot.x * h.x, rot.y * h.y, rot.z * h.z]
	var nrm: Array = [rot.x, rot.y, rot.z]
	for k in range(3):
		var u: Vector3 = ax[k]
		var vv: Vector3 = ax[(k + 1) % 3]
		var w: Vector3 = ax[(k + 2) % 3]
		for sg in [-1.0, 1.0]:
			var f: Vector3 = c + u * sg
			var nn: Vector3 = (nrm[k] as Vector3) * sg
			b.quad(b.pt(f - vv - w, nn, part), b.pt(f + vv - w, nn, part),
				b.pt(f + vv + w, nn, part), b.pt(f - vv + w, nn, part))
	b.lod = 0


## Bande cylindrique d'axe vertical (masque, sangle, lunettes) : rayon R
## autour de `c`, angles [a0, a1] comptés depuis l'avant (−Z), hauteur h.
static func _bande(b: Bati, c: Vector3, rx: float, rz: float, a0: float, a1: float, h: float,
		part: int, rot: Basis = Basis.IDENTITY, bombe: float = 0.0) -> void:
	for niveau in [0, 1]:
		b.lod = niveau
		var na: int = 16 if niveau == 0 else 6
		var g: Array = []
		for j in range(3):
			var y: float = lerpf(-h * 0.5, h * 0.5, float(j) / 2.0)
			var ligne: Array = []
			for i in range(na + 1):
				var a: float = lerpf(a0, a1, float(i) / float(na))
				var gonfle: float = 1.0 + bombe * (1.0 - absf(y) / (h * 0.5))
				var d: Vector3 = Vector3(sin(a), 0.0, -cos(a))
				var p: Vector3 = c + rot * Vector3(d.x * rx * gonfle, y, d.z * rz * gonfle)
				var nn: Vector3 = rot * Vector3(d.x / rx, 0.0, d.z / rz)
				ligne.append(b.pt(p, nn, part))
			g.append(ligne)
		b.grille(g, false)
	b.lod = 0


# --- Squelette par pose -----------------------------------------------------

## Points clés d'une pose (repère du passager). `k` : échelle du corps,
## `kt` : échelle de la tête (un enfant a la tête proportionnellement grosse).
static func _squelette(pose: String) -> Dictionary:
	var s: Dictionary = {}
	var k: float = 0.70 if pose == "enfant" else 1.0
	s.k = k
	s.kt = 0.86 if pose == "enfant" else 1.0
	if pose == "assis":
		for sx in [-1.0, 1.0]:
			var c: String = "d" if sx > 0.0 else "g"
			s["hanche_" + c] = Vector3(sx * 0.095, 0.55, 0.02)
			s["genou_" + c] = Vector3(sx * 0.105, 0.54, -0.40)
			s["cheville_" + c] = Vector3(sx * 0.11, 0.11, -0.43)
			# bras serrés, mains sur les cuisses (comme sur la goutte) : coudes écartés, les voisins se traversaient
			# (places de 0,46 m en cabine, 0,50 m au télésiège — banc_posture du 22/12/2026)
			s["epaule_" + c] = Vector3(sx * 0.17, 1.035, 0.03)
			s["coude_" + c] = Vector3(sx * 0.17, 0.80, -0.04)
			s["poignet_" + c] = Vector3(sx * 0.15, 0.63, -0.26)
			s["main_" + c] = Vector3(sx * 0.12, 0.61, -0.35)
		s.bassin = Vector3(0.0, 0.56, 0.03)
		s.ourlet = 0.52
		s.haut_torse = 1.11
		s.tete = Vector3(0.0, 1.265, 0.0)
		s.tangage = 0.0
		return s
	for sx in [-1.0, 1.0]:
		var c2: String = "d" if sx > 0.0 else "g"
		s["hanche_" + c2] = Vector3(sx * 0.09, 0.90, 0.0) * k
		s["genou_" + c2] = Vector3(sx * 0.10, 0.50, -0.025) * k
		s["cheville_" + c2] = Vector3(sx * 0.10, 0.11, 0.03) * k
		s["epaule_" + c2] = Vector3(sx * 0.190, 1.405, 0.01) * k
		s["coude_" + c2] = Vector3(sx * 0.228, 1.14, 0.045) * k
		s["poignet_" + c2] = Vector3(sx * 0.238, 0.905, 0.0) * k
		s["main_" + c2] = Vector3(sx * 0.236, 0.81, -0.02) * k
	s.bassin = Vector3(0.0, 0.93, 0.01) * k
	s.ourlet = 0.84 * k
	s.haut_torse = 1.49 * k
	s.tete = Vector3(0.0, 1.640, 0.0) * k
	s.tangage = 0.0
	match pose:
		"skis":
			# main droite sur les skis tenus debout à sa droite
			s.coude_d = Vector3(0.285, 1.17, 0.03)
			s.poignet_d = Vector3(0.305, 1.05, -0.03)
			s.main_d = Vector3(0.325, 1.02, -0.06)
		"telephone":
			s.coude_d = Vector3(0.21, 1.13, -0.04)
			s.poignet_d = Vector3(0.08, 1.16, -0.21)
			s.main_d = Vector3(0.035, 1.185, -0.26)
			s.coude_g = Vector3(-0.21, 1.12, -0.03)
			s.poignet_g = Vector3(-0.075, 1.15, -0.20)
			s.main_g = Vector3(-0.03, 1.175, -0.255)
			s.tangage = 0.42
	return s


# --- Le skieur ----------------------------------------------------------------

static func materiau() -> ShaderMaterial:
	return FilPrincipal.demander(_materiau_neuf)


static func _materiau_neuf() -> ShaderMaterial:
	var mat: ShaderMaterial = ShaderMaterial.new()
	mat.shader = load("res://scripts/skieur.gdshader")
	return mat


## Passager complet, sans son sac ni son matériel (MultiMesh séparés).
## `coiffe` : "casque" (masque de ski) ou "bonnet" (lunettes, cheveux).
static func passager(pose: String, coiffe: String, mat: Material) -> ArrayMesh:
	return passager_squelette(_squelette(pose), pose, coiffe, mat)


## Squelette d'une pose, à modifier avant passager_squelette() (le skieur
## jouable : images de la marche, postures de ski).
static func squelette(pose: String) -> Dictionary:
	return _squelette(pose)


## Posture de glisse (skieur jouable chaussé, fantôme) : genoux fléchis,
## buste plus bas, bras en avant, mains à hauteur des hanches pour tenir les
## bâtons. Repère : avant = −z ; le dessous des chaussures à y = 0.
static func squelette_glisse() -> Dictionary:
	var s: Dictionary = _squelette("libre")
	var bas: float = 0.10
	for k in ["bassin", "tete", "epaule_g", "epaule_d"]:
		s[k] = (s[k] as Vector3) + Vector3(0.0, -bas, 0.04)
	s.ourlet = float(s.ourlet) - bas
	s.haut_torse = float(s.haut_torse) - bas
	for c in ["g", "d"]:
		var sx: float = -1.0 if c == "g" else 1.0
		s["hanche_" + c] = Vector3(sx * 0.09, 0.80, 0.06)
		s["genou_" + c] = Vector3(sx * 0.10, 0.47, -0.13)
		s["coude_" + c] = Vector3(sx * 0.25, 1.06, -0.10)
		s["poignet_" + c] = Vector3(sx * 0.27, 0.93, -0.25)
		s["main_" + c] = Vector3(sx * 0.27, 0.90, -0.31)
	return s


## Schuss (retour d'utilisateur, 07/10/2026 : « ça serait bien que le skieur se mette
## effectivement en mode schuss ou chasse-neige ») : recroquevillé, bassin
## 30 cm plus bas, genoux pliés en avant, buste penché, mains devant.
static func squelette_schuss() -> Dictionary:
	var s: Dictionary = _squelette("libre")
	var bas: float = 0.32
	for k in ["bassin", "epaule_g", "epaule_d"]:
		s[k] = (s[k] as Vector3) + Vector3(0.0, -bas, -0.12)
	# (l'avant est en −z : retour d'utilisateur, 08/10/2026, « la tête va en arrière au lieu
	# d'en avant »)
	s.tete = Vector3(0.0, 1.64 - bas - 0.10, -0.30)
	s.ourlet = float(s.ourlet) - bas
	s.haut_torse = float(s.haut_torse) - bas
	s.tangage = 0.75
	for c in ["g", "d"]:
		var sx: float = -1.0 if c == "g" else 1.0
		s["hanche_" + c] = Vector3(sx * 0.09, 0.60, 0.10)
		s["genou_" + c] = Vector3(sx * 0.10, 0.40, -0.26)
		s["coude_" + c] = Vector3(sx * 0.20, 0.82, -0.18)
		s["poignet_" + c] = Vector3(sx * 0.16, 0.72, -0.40)
		s["main_" + c] = Vector3(sx * 0.15, 0.70, -0.46)
	return s


## Poussée simultanée sur les bâtons (retour d'utilisateur, 09/10/2026 : « quand le skieur
## pousse sur ses bâtons, tu peux l'animer, là tu mets du schuss ») : quatre
## images d'un cycle — 0 bras levés devant, bâtons plantés ; 1 le buste
## plonge, mains qui descendent ; 2 buste cassé, mains aux hanches ; 3 bras
## tendus derrière, bâtons décollés. POUSSEE_MAINS donne la main (repère
## skieur) image par image, POUSSEE_POINTES la pointe des bâtons.
const POUSSEE_MAINS: Array = [Vector3(0.24, 1.18, -0.52), Vector3(0.24, 0.98, -0.30),
	Vector3(0.24, 0.80, 0.02), Vector3(0.22, 0.78, 0.30)]
const POUSSEE_POINTES: Array = [Vector3(0.30, 0.0, -0.10), Vector3(0.30, 0.0, 0.12),
	Vector3(0.32, 0.0, 0.42), Vector3(0.30, 0.30, 0.85)]


static func squelette_poussee(k: int) -> Dictionary:
	var s: Dictionary = squelette_glisse()
	var bas: float = [0.02, 0.10, 0.20, 0.14][k]
	var avant: float = [0.00, -0.06, -0.14, -0.10][k]
	for n in ["bassin", "epaule_g", "epaule_d"]:
		s[n] = (s[n] as Vector3) + Vector3(0.0, -bas, avant)
	s.tete = (s.tete as Vector3) + Vector3(0.0, -bas - 0.04 * k, avant * 1.6)
	s.ourlet = float(s.ourlet) - bas
	s.haut_torse = float(s.haut_torse) - bas
	s.tangage = [0.10, 0.35, 0.65, 0.50][k]
	for c in ["g", "d"]:
		var sx: float = -1.0 if c == "g" else 1.0
		var m: Vector3 = POUSSEE_MAINS[k]
		var main: Vector3 = Vector3(sx * m.x, m.y, m.z)
		var ep: Vector3 = s["epaule_" + c]
		s["main_" + c] = main
		s["poignet_" + c] = main + (ep - main).normalized() * 0.06
		s["coude_" + c] = ep.lerp(main, 0.5) + Vector3(sx * 0.06, -0.04, 0.04)
		s["genou_" + c] = (s["genou_" + c] as Vector3) + Vector3(0.0, -bas * 0.4, -bas * 0.5)
		s["hanche_" + c] = (s["hanche_" + c] as Vector3) + Vector3(0.0, -bas * 0.8, 0.0)
	return s


## Chasse-neige : jambes écartées, genoux rentrés, buste droit, bâtons
## derrière.
static func squelette_chasse() -> Dictionary:
	var s: Dictionary = squelette_glisse()
	for c in ["g", "d"]:
		var sx: float = -1.0 if c == "g" else 1.0
		s["hanche_" + c] = Vector3(sx * 0.12, 0.80, 0.04)
		s["genou_" + c] = Vector3(sx * 0.19, 0.47, -0.10)
		s["cheville_" + c] = Vector3(sx * CHASSE_X, 0.11, 0.03)
		s["coude_" + c] = Vector3(sx * 0.27, 1.02, 0.02)
		s["poignet_" + c] = Vector3(sx * 0.31, 0.88, -0.10)
		s["main_" + c] = Vector3(sx * 0.32, 0.84, -0.15)
	# les pieds pivotent comme les skis (pointes rentrées, 22°) — retour d'utilisateur,
	# 08/10/2026 : « le chasse-neige, les skis le font mais pas les pieds »
	s["chasse"] = CHASSE_ANGLE
	return s


## Passager sur un squelette donné (cf. squelette()).
static func passager_squelette(s: Dictionary, pose: String, coiffe: String, mat: Material) -> ArrayMesh:
	# (« casque_f », « bonnet_f » : une fille — queue de cheval, cheveux longs ; retour d'essai PC/PWA du 01/12/2026)
	var fille: bool = coiffe.ends_with("_f")
	coiffe = coiffe.trim_suffix("_f")
	var b: Bati = Bati.new()
	var k: float = s.k
	var assis: bool = pose == "assis"
	# -- jambes : chaussures de ski, pantalon bouffant par-dessus
	# (« sans_tibias » : skieur jouable chaussé — chaussures avec les skis, rigides comme une fixation, cuisses et bas
	# de jambe à part, posés chaque image de la hanche au genou et du genou au haut de la chaussure :
	# SkieurJoueur._poser_jambes ; retours d'utilisateur du 28/11/2026 : « ton ski reste à plat dans les virages et la
	# fixation a l'air articulée », puis « quand on carve, le buste reste droit, l'angle se fait au niveau du bassin »)
	var sans_tibias: bool = bool(s.get("sans_tibias", false))
	for c in ["g", "d"]:
		var sx: float = -1.0 if c == "g" else 1.0
		var ch: Vector3 = s["cheville_" + c]
		var ge: Vector3 = s["genou_" + c]
		var ha: Vector3 = s["hanche_" + c]
		if sans_tibias:
			continue            # (cuisses et bas de jambe : SkieurJoueur._poser_jambes, chaque image)
		_chaussure(b, ch, sx, k, sx * float(s.get("chasse", 0.0)), float(s.get("dy_pieds", 0.0)))
		var bas: Vector3 = ch + Vector3(0.0, 0.13 * k, -0.01 * k)
		var mi_tibia: Vector3 = bas.lerp(ge, 0.5)
		var mi_cuisse: Vector3 = ge.lerp(ha, 0.5) + Vector3(0.0, 0.0, -0.01 * k)
		_tube(b, [bas, bas + (ge - bas).normalized() * 0.06 * k, mi_tibia, ge, mi_cuisse, ha],
			[0.090 * k, 0.084 * k, 0.074 * k, 0.073 * k, 0.086 * k, 0.082 * k],
			[0.094 * k, 0.086 * k, 0.078 * k, 0.078 * k, 0.088 * k, 0.084 * k],
			P_PANTALON, Vector3.RIGHT, true, false)
	_ellipsoide(b, s.bassin + Vector3(0.0, 0.0, -0.008) * k, Vector3(0.165, 0.11, 0.112) * k,
		Basis.IDENTITY, P_PANTALON)
	# -- torse : veste (bas) et empiècement (haut), col montant
	var y0: float = s.ourlet
	var y1: float = s.haut_torse
	var z_dos: float = 0.02 * k if assis else 0.0
	var prof: Array = PROFIL_TORSE
	var pts: Array = []
	var rxs: Array = []
	var rzs: Array = []
	var parts: Array = []
	for e in prof:
		var y: float = lerpf(y0, y1, float(e[0]))
		pts.append(Vector3(0.0, y, float(e[3]) * k + z_dos))
		rxs.append(float(e[1]) * k)
		rzs.append(float(e[2]) * k)
		parts.append(P_VESTE if float(e[0]) < 0.66 else P_VESTE2)
	_tube(b, pts, rxs, rzs, P_VESTE, Vector3.RIGHT, true, false, parts)
	# fermeture éclair et poches (fines bandes sombres sur le devant)
	var zip_z: float = -0.142 * k + z_dos
	_boite(b, Vector3(0.0, lerpf(y0, y1, 0.48), zip_z), Vector3(0.006 * k, (y1 - y0) * 0.46, 0.004),
		Basis.IDENTITY, P_SEMELLE, false)
	for sx2 in [-1.0, 1.0]:
		_boite(b, Vector3(sx2 * 0.11 * k, lerpf(y0, y1, 0.22), zip_z + 0.012 * k),
			Vector3(0.05 * k, 0.004, 0.004), Basis(Vector3.FORWARD, sx2 * 0.5), P_SEMELLE, false)
	var tete: Vector3 = s.tete
	var col_bas: Vector3 = Vector3(0.0, y1 - 0.03 * k, 0.008 * k + z_dos)
	var col_haut: Vector3 = Vector3(0.0, tete.y - 0.085 * s.kt, 0.004 * k + z_dos)
	_tube(b, [col_bas, col_haut], [0.078 * k, 0.074 * k], [0.075 * k, 0.072 * k], P_VESTE2,
		Vector3.RIGHT, false, false)
	# -- bras : manches bouffantes, poignets, gants à manchette
	for c3 in ["g", "d"]:
		var sxa: float = -1.0 if c3 == "g" else 1.0
		var ep: Vector3 = s["epaule_" + c3]
		var co: Vector3 = s["coude_" + c3]
		var po: Vector3 = s["poignet_" + c3]
		var ma: Vector3 = s["main_" + c3]
		_ellipsoide(b, ep + Vector3(-sxa * 0.030, -0.030, 0.0) * k, Vector3(0.066, 0.060, 0.076) * k,
			Basis.IDENTITY, P_VESTE)
		var lat_bras: Vector3 = Vector3(0.0, 0.0, 1.0).cross(co - ep).normalized()
		if lat_bras.length() < 0.5:
			lat_bras = Vector3.RIGHT
		var dir_av: Vector3 = (po - co).normalized()
		var manchette: Vector3 = po - dir_av * 0.03 * k
		# (épaule arrondie : la manche naît dans le torse, sans bord carré — retour d'essai du 02/12/2026)
		var axe_b: Vector3 = (co - ep).normalized()
		var ep0: Vector3 = ep + Vector3(-sxa * 0.034, -0.026, 0.0) * k
		_tube(b, [ep0 - axe_b * 0.052 * k, ep0 - axe_b * 0.038 * k, ep0 - axe_b * 0.012 * k, ep0 + axe_b * 0.030 * k,
			ep.lerp(co, 0.5), co, co.lerp(manchette, 0.55), manchette, po],
			[0.018 * k, 0.044 * k, 0.062 * k, 0.067 * k, 0.064 * k, 0.059 * k, 0.056 * k, 0.054 * k, 0.050 * k],
			[0.018 * k, 0.044 * k, 0.064 * k, 0.068 * k, 0.064 * k, 0.060 * k, 0.056 * k, 0.054 * k, 0.050 * k],
			P_VESTE, lat_bras, true, false,
			[P_VESTE, P_VESTE, P_VESTE, P_VESTE, P_VESTE, P_VESTE, P_VESTE, P_VESTE2, P_VESTE2])
		_gant(b, po, ma, sxa, k)
	# -- tête
	var tang: Basis = Basis(Vector3.RIGHT, -float(s.tangage))
	var kt: float = s.kt
	var pivot: Vector3 = Vector3(0.0, tete.y - 0.10 * kt, tete.z)
	var cou_bas: Vector3 = Vector3(0.0, y1 - 0.02 * k, 0.006 * k + z_dos)
	_tube(b, [cou_bas, pivot + tang * Vector3(0.0, 0.05 * kt, 0.0)], [0.050 * kt, 0.048 * kt],
		[0.052 * kt, 0.050 * kt], P_TOUR_COU)
	var T: Callable = func(p: Vector3) -> Vector3: return pivot + tang * ((p - pivot))
	_ellipsoide(b, T.call(tete + Vector3(0.0, 0.0, 0.005) * kt), Vector3(0.080, 0.103, 0.098) * kt, tang, P_PEAU)
	_ellipsoide(b, T.call(tete + Vector3(0.0, -0.045, -0.030) * kt), Vector3(0.066, 0.066, 0.066) * kt, tang, P_PEAU)
	_ellipsoide(b, T.call(tete + Vector3(0.0, -0.006, -0.097) * kt), Vector3(0.013, 0.021, 0.017) * kt, tang, P_PEAU)
	# tour de cou porté sur le menton : couleur peau chez ceux qui n'en
	# ont pas (cou et menton), sinon tissu
	_tube(b, [T.call(tete + Vector3(0.0, -0.118, -0.004) * kt), T.call(tete + Vector3(0.0, -0.085, -0.010) * kt),
		T.call(tete + Vector3(0.0, -0.052, -0.018) * kt)],
		[0.068 * kt, 0.070 * kt, 0.068 * kt], [0.074 * kt, 0.082 * kt, 0.080 * kt], P_TOUR_COU,
		tang * Vector3.RIGHT, false, false)
	if coiffe == "casque":
		var rc: Basis = tang * Basis(Vector3.RIGHT, 0.22)
		_ellipsoide(b, T.call(tete + Vector3(0.0, 0.028, 0.012) * kt), Vector3(0.106, 0.102, 0.126) * kt,
			rc, P_CASQUE, 0.0, deg_to_rad(104.0))
		for sxh in [-1.0, 1.0]:
			_ellipsoide(b, T.call(tete + Vector3(sxh * 0.096, -0.022, 0.014) * kt),
				Vector3(0.026, 0.046, 0.044) * kt, tang, P_CASQUE)
		# masque : monture, écran bombé, sangle
		var cm: Vector3 = T.call(tete + Vector3(0.0, -0.006, 0.018) * kt)
		_bande(b, cm, 0.111 * kt, 0.124 * kt, deg_to_rad(-80.0), deg_to_rad(80.0), 0.090 * kt, P_MASQUE, tang)
		_bande(b, cm, 0.116 * kt, 0.130 * kt, deg_to_rad(-72.0), deg_to_rad(72.0), 0.078 * kt, P_ECRAN, tang, 0.05)
		_bande(b, cm + tang * Vector3(0.0, 0.006, 0.0), 0.109 * kt, 0.124 * kt, deg_to_rad(76.0),
			deg_to_rad(284.0), 0.034 * kt, P_MASQUE, tang)
	else:
		# bonnet à revers et pompon, cheveux, lunettes de soleil
		_ellipsoide(b, T.call(tete + Vector3(0.0, 0.020, 0.006) * kt), Vector3(0.091, 0.098, 0.106) * kt,
			tang, P_BONNET, 0.0, deg_to_rad(96.0))
		var cr: Vector3 = T.call(tete + Vector3(0.0, 0.004, 0.006) * kt)
		_bande(b, cr, 0.094 * kt, 0.108 * kt, 0.0, TAU, 0.040 * kt, P_BONNET, tang, 0.05)
		_ellipsoide(b, T.call(tete + Vector3(0.0, 0.122, 0.012) * kt), Vector3(0.036, 0.034, 0.036) * kt, tang, P_POMPON)
		_ellipsoide(b, T.call(tete + Vector3(0.0, -0.035, 0.052) * kt), Vector3(0.086, 0.074, 0.066) * kt, tang, P_CHEVEUX)
		var cl: Vector3 = T.call(tete + Vector3(0.0, -0.012, 0.010) * kt)
		_bande(b, cl, 0.098 * kt, 0.112 * kt, deg_to_rad(-60.0), deg_to_rad(60.0), 0.036 * kt, P_ECRAN, tang, 0.03)
		_bande(b, cl + tang * Vector3(0.0, 0.022 * kt, 0.0), 0.097 * kt, 0.111 * kt, deg_to_rad(-62.0),
			deg_to_rad(62.0), 0.007 * kt, P_MASQUE, tang)
	if fille:
		# queue de cheval qui sort sous le casque (ou le bonnet) et tombe dans le dos, mèches sur les côtés
		_tube(b, [T.call(tete + Vector3(0.0, -0.010, 0.095) * kt), T.call(tete + Vector3(0.0, -0.090, 0.135) * kt),
			T.call(tete + Vector3(0.0, -0.200, 0.140) * kt), T.call(tete + Vector3(0.0, -0.290, 0.120) * kt)],
			[0.030 * kt, 0.036 * kt, 0.030 * kt, 0.014 * kt], [0.026 * kt, 0.030 * kt, 0.024 * kt, 0.012 * kt],
			P_CHEVEUX, tang * Vector3.RIGHT, false, true)
		for sxh2 in [-1.0, 1.0]:
			_ellipsoide(b, T.call(tete + Vector3(sxh2 * 0.078, -0.080, 0.030) * kt), Vector3(0.022, 0.060, 0.040) * kt,
				tang, P_CHEVEUX)
	if pose == "telephone":
		var ph: Vector3 = (s.main_d + s.main_g) * 0.5 + Vector3(0.0, 0.012, 0.0)
		var rot_ph: Basis = Basis(Vector3.RIGHT, deg_to_rad(-52.0))
		_boite(b, ph, Vector3(0.037, 0.075, 0.0045), rot_ph, P_SEMELLE)
		_boite(b, ph + rot_ph * Vector3(0.0, 0.0, -0.0047), Vector3(0.033, 0.069, 0.0005), rot_ph, P_TELEPHONE)
	return b.commit(mat)


## `lacet` : rotation (rad) de la chaussure autour de la verticale de la
## cheville — pointe rentrée en chasse-neige, comme le ski.
## `dy` : chaussure remontée (pieds ramenés sous le siège, VehiculeRemontee.squelette_assis).
static func _chaussure(b: Bati, ch: Vector3, sx: float, k: float, lacet: float = 0.0, dy: float = 0.0) -> void:
	var kk: float = maxf(k, 0.80)    # pointure : les chaussures d'enfant restent grosses
	var z_pied: float = ch.z - 0.075 * kk
	var rot: Basis = Basis(Vector3.UP, lacet)
	var piv: Vector3 = Vector3(ch.x, 0.0, ch.z)
	var tp: Callable = func(p: Vector3) -> Vector3:
		return piv + rot * (p - piv) + Vector3(0.0, dy, 0.0)
	# semelle, coque du pied, tige avec inclinaison vers l'avant
	_boite(b, tp.call(Vector3(ch.x, 0.016 * kk, z_pied)), Vector3(0.056, 0.016, 0.158) * kk, rot, P_SEMELLE)
	_ellipsoide(b, tp.call(Vector3(ch.x, 0.066 * kk, z_pied - 0.01 * kk)), Vector3(0.060, 0.052, 0.150) * kk,
		rot, P_CHAUSSURE)
	var bas: Vector3 = Vector3(ch.x, 0.05 * kk, ch.z + 0.012 * kk)
	var haut: Vector3 = Vector3(ch.x, 0.335 * kk, ch.z - 0.035 * kk)
	var lat: Vector3 = rot * Vector3.RIGHT
	_tube(b, [tp.call(bas), tp.call(bas.lerp(haut, 0.5)), tp.call(haut)], [0.064 * kk, 0.065 * kk, 0.068 * kk],
		[0.080 * kk, 0.077 * kk, 0.078 * kk], P_CHAUSSURE, lat, true, true)
	# strap en haut, boucles côté extérieur
	_tube(b, [tp.call(haut - Vector3(0.0, 0.035, -0.006) * kk), tp.call(haut + Vector3(0.0, 0.002, 0.0))],
		[0.070 * kk, 0.071 * kk], [0.081 * kk, 0.082 * kk], P_SEMELLE, lat)
	for j in range(3):
		var y: float = [0.10, 0.19, 0.27][j] * kk
		var t: float = clampf((y - bas.y) / (haut.y - bas.y), 0.0, 1.0)
		var p: Vector3 = bas.lerp(haut, t)
		var zf: float = p.z - (0.083 if j > 0 else 0.07) * kk
		_boite(b, tp.call(Vector3(p.x + sx * 0.035 * kk, y, zf)), Vector3(0.018, 0.007, 0.012) * kk,
			rot * Basis(Vector3.UP, sx * 0.6), P_BOUCLE, false)


static func _gant(b: Bati, po: Vector3, ma: Vector3, sx: float, k: float) -> void:
	var d: Vector3 = (ma - po).normalized()
	var lat: Vector3 = Vector3.RIGHT if absf(d.dot(Vector3.RIGHT)) < 0.8 else Vector3.FORWARD
	_tube(b, [po - d * 0.03 * k, po + d * 0.035 * k], [0.054 * k, 0.050 * k], [0.054 * k, 0.050 * k],
		P_GANT, lat, false, true)
	var x: Vector3 = (lat - d * lat.dot(d)).normalized()
	var z: Vector3 = d.cross(x).normalized()
	var rot: Basis = Basis(x, d, z)
	_ellipsoide(b, po + d * 0.085 * k, Vector3(0.046, 0.075, 0.030) * k, rot, P_GANT)
	_ellipsoide(b, po + d * 0.06 * k + x * (-sx) * 0.035 * k - z * 0.01 * k,
		Vector3(0.017, 0.040, 0.017) * k, rot * Basis(Vector3.FORWARD, sx * 0.5), P_GANT)


## Sac à dos (même transformée que le passager).
static func sac(pose: String, mat: Material) -> ArrayMesh:
	var b: Bati = Bati.new()
	var s: Dictionary = _squelette(pose)
	var k: float = s.k
	var z_dos: float = 0.02 * k if pose == "assis" else 0.0
	var y0: float = s.ourlet
	var y1: float = s.haut_torse
	var yc: float = lerpf(y0, y1, 0.55)
	var hc: float = (y1 - y0) * 0.33
	_ellipsoide(b, Vector3(0.0, yc, 0.205 * k + z_dos), Vector3(0.150 * k, hc, 0.085 * k),
		Basis.IDENTITY, P_SAC)
	_boite(b, Vector3(0.0, yc + hc * 0.15, 0.27 * k + z_dos), Vector3(0.10 * k, hc * 0.55, 0.02 * k),
		Basis.IDENTITY, P_SEMELLE)
	for sx in [-1.0, 1.0]:
		# du haut du sac, par-dessus l'épaule, puis le long de la poitrine,
		# à 7 mm de la veste
		var pts_b: Array = []
		var x_b: float = sx * 0.095 * k
		for tv in [0.82, 0.90, 0.95]:
			pts_b.append(Vector3(x_b, lerpf(y0, y1, tv), _z_torse(tv, x_b, 1.0, k) + 0.007 + z_dos))
		pts_b.append(Vector3(x_b, y1 + 0.004 * k, 0.012 * k + z_dos))
		for tv2 in [0.95, 0.88, 0.76, 0.62, 0.50]:
			var xx: float = sx * lerpf(0.095, 0.115, (0.95 - tv2) / 0.45) * k
			pts_b.append(Vector3(xx, lerpf(y0, y1, tv2), _z_torse(tv2, xx, -1.0, k) - 0.007 + z_dos))
		var rxb: Array = []
		var rzb: Array = []
		for q in pts_b:
			rxb.append(0.021 * k)
			rzb.append(0.005)
		_tube(b, pts_b, rxb, rzb, P_SAC, Vector3.RIGHT, true, true)
	return b.commit(mat)


# --- Matériel -------------------------------------------------------------------

## Paire de skis tenue debout, spatules en haut, semelle contre semelle
## (freins emboîtés) : cintrés, spatules relevées, fixations, carres.
static func skis(mat: Material) -> ArrayMesh:
	var b: Bati = Bati.new()
	var L: float = 1.70
	# (hauteur depuis le talon, demi-largeur)
	var prof: Array = [[0.0, 0.030], [0.025, 0.050], [0.08, 0.056], [0.30, 0.053], [0.60, 0.046],
		[0.85, 0.0425], [1.10, 0.047], [1.35, 0.057], [1.48, 0.062], [1.57, 0.058], [1.64, 0.047],
		[1.68, 0.030], [1.70, 0.012]]
	var ep: float = 0.016
	for sg in [-1.0, 1.0]:
		for niveau in [0, 1]:
			b.lod = niveau
			var g: Array = []
			var pas: int = 1 if niveau == 0 else 3
			var ks: Array = []
			var q: int = 0
			while q < prof.size():
				ks.append(q)
				q += pas
			if ks[ks.size() - 1] != prof.size() - 1:
				ks.append(prof.size() - 1)
			for kk in ks:
				var y: float = float(prof[kk][0]) * L / 1.70
				var w: float = prof[kk][1]
				# spatule et talon relevés vers le dessus (extérieur)
				var lev: float = 0.0
				if y > 1.42:
					lev = 0.075 * pow((y - 1.42) / 0.28, 2.0)
				elif y < 0.12:
					lev = 0.012 * pow((0.12 - y) / 0.12, 2.0)
				var x_semelle: float = sg * (0.006 + lev)
				var x_dessus: float = x_semelle + sg * ep
				var part_dessus: int = P_SKI_MOTIF if (y > 1.10 and y < 1.36) or y < 0.10 else P_SKI
				var ligne: Array = []
				# 4 coins : semelle avant, dessus avant, dessus arrière, semelle arrière
				ligne.append(b.pt(Vector3(x_semelle, y, -w), Vector3(-sg, 0.0, 0.0), P_SKI_SEMELLE))
				ligne.append(b.pt(Vector3(x_semelle, y, -w), Vector3(0.0, 0.0, -1.0), P_BOUCLE))
				ligne.append(b.pt(Vector3(x_dessus, y, -w), Vector3(0.0, 0.0, -1.0), P_BOUCLE))
				ligne.append(b.pt(Vector3(x_dessus, y, -w), Vector3(sg, 0.0, 0.0), part_dessus))
				ligne.append(b.pt(Vector3(x_dessus, y, w), Vector3(sg, 0.0, 0.0), part_dessus))
				ligne.append(b.pt(Vector3(x_dessus, y, w), Vector3(0.0, 0.0, 1.0), P_BOUCLE))
				ligne.append(b.pt(Vector3(x_semelle, y, w), Vector3(0.0, 0.0, 1.0), P_BOUCLE))
				ligne.append(b.pt(Vector3(x_semelle, y, w), Vector3(-sg, 0.0, 0.0), P_SKI_SEMELLE))
				g.append(ligne)
			# faces : semelle (0-7), carre (1-2), dessus (3-4), carre (5-6)
			for r in range(g.size() - 1):
				var l0: Array = g[r]
				var l1: Array = g[r + 1]
				for paire in [[0, 7], [1, 2], [3, 4], [5, 6]]:
					b.quad(l0[paire[0]], l1[paire[0]], l1[paire[1]], l0[paire[1]])
		b.lod = 0
		# fixations : butée (avant) et talonnière, freins
		var xo: float = sg * (0.006 + ep)
		_boite(b, Vector3(xo + sg * 0.024, 0.965, 0.0), Vector3(0.024, 0.050, 0.036), Basis.IDENTITY, P_FIXATION)
		_boite(b, Vector3(xo + sg * 0.030, 0.640, 0.0), Vector3(0.030, 0.065, 0.034), Basis.IDENTITY, P_FIXATION)
		_boite(b, Vector3(xo + sg * 0.010, 0.80, 0.0), Vector3(0.010, 0.11, 0.030), Basis.IDENTITY, P_SEMELLE, false)
		for sz in [-1.0, 1.0]:
			_boite(b, Vector3(xo + sg * 0.012, 0.70, sz * 0.050), Vector3(0.006, 0.050, 0.008),
				Basis(Vector3.RIGHT, sz * 0.25), P_SEMELLE, false)
	return b.commit(mat)


## Skis chaussés (le skieur jouable sur la neige) : deux skis à plat sous
## les chaussures, spatule vers l'avant (−z), semelle à y = 0. Même profil
## que skis() ; chaussure centrée à 0,80 m de la queue, entre la talonnière
## (0,64 m) et la butée (0,965 m).
const CENTRE_CHAUSSURE: float = 0.80
## Chasse-neige (09/10/2026, « les skis le font mais pas les pieds et les
## jambes ») : chaque ski pivote autour de SA CHAUSSURE (avant : autour de
## la spatule, ce qui écartait les skis de 34 cm de plus que les pieds) ;
## pieds à ±0,30 m, spatules presque jointes, jambes en A, genoux rentrés.
const CHASSE_ANGLE: float = 0.31          # rad (≈ 18°)
const CHASSE_X: float = 0.30              # m, demi-écart des pieds
## `chasse` : angle (rad) du chasse-neige — chaque ski pivote autour de sa
## spatule, les talons s'écartent, les pieds sont plus larges.
static func skis_aux_pieds(mat: Material, chasse: float = 0.0, chaussures: bool = false, un_seul: bool = false,
		detail: bool = false) -> ArrayMesh:
	var b: Bati = Bati.new()
	if detail and Modeles3D.existe(MODELE_SKI):
		for sx in ([1.0] if un_seul else [-1.0, 1.0]):
			var xc: float = 0.0 if un_seul else sx * (0.10 if chasse == 0.0 else CHASSE_X)
			var xf: Transform3D = Transform3D(Basis(Vector3.UP, sx * chasse), Vector3(xc, 0.0, -0.05))
			_glb_dans(b, "ski", xf, sx < 0.0)
			if chaussures:
				_glb_dans(b, "chaussure", xf, sx < 0.0)
		return b.commit(mat)
	var prof: Array = [[0.0, 0.030], [0.025, 0.050], [0.08, 0.056], [0.30, 0.053], [0.60, 0.046],
		[0.85, 0.0425], [1.10, 0.047], [1.35, 0.057], [1.48, 0.062], [1.57, 0.058], [1.64, 0.047],
		[1.68, 0.030], [1.70, 0.012]]
	var ep: float = 0.016
	var zc: float = -0.05                 # milieu de la chaussure (repère du skieur)
	b.lod = 2
	for sx in ([1.0] if un_seul else [-1.0, 1.0]):
		var xc: float = 0.0 if un_seul else sx * (0.10 if chasse == 0.0 else CHASSE_X)
		var piv: Vector3 = Vector3(xc, 0.0, zc)        # la chaussure
		var rot: Basis = Basis(Vector3.UP, sx * chasse)
		var tourne: Callable = func(p: Vector3) -> Vector3:
			return piv + rot * (p - piv)
		var nrot: Callable = func(nv: Vector3) -> Vector3:
			return rot * nv
		var g: Array = []
		for e in prof:
			var y: float = e[0]
			var w: float = e[1]
			var lev: float = 0.0
			if y > 1.42:
				lev = 0.075 * pow((y - 1.42) / 0.28, 2.0)
			elif y < 0.12:
				lev = 0.012 * pow((0.12 - y) / 0.12, 2.0)
			var z: float = zc - (y - CENTRE_CHAUSSURE)
			var dessus: int = P_SKI_MOTIF if (y > 1.10 and y < 1.36) or y < 0.10 else P_SKI
			g.append([
				b.pt(tourne.call(Vector3(xc - w, lev, z)), Vector3.DOWN, P_SKI_SEMELLE),
				b.pt(tourne.call(Vector3(xc + w, lev, z)), Vector3.DOWN, P_SKI_SEMELLE),
				b.pt(tourne.call(Vector3(xc - w, lev, z)), nrot.call(Vector3.LEFT), P_BOUCLE),
				b.pt(tourne.call(Vector3(xc - w, lev + ep, z)), nrot.call(Vector3.LEFT), P_BOUCLE),
				b.pt(tourne.call(Vector3(xc - w, lev + ep, z)), Vector3.UP, dessus),
				b.pt(tourne.call(Vector3(xc + w, lev + ep, z)), Vector3.UP, dessus),
				b.pt(tourne.call(Vector3(xc + w, lev + ep, z)), nrot.call(Vector3.RIGHT), P_BOUCLE),
				b.pt(tourne.call(Vector3(xc + w, lev, z)), nrot.call(Vector3.RIGHT), P_BOUCLE)])
		for r in range(g.size() - 1):
			var l0: Array = g[r]
			var l1: Array = g[r + 1]
			for paire in [[0, 1], [2, 3], [4, 5], [6, 7]]:
				b.quad(l0[paire[0]], l1[paire[0]], l1[paire[1]], l0[paire[1]])
		# fixations : butée et talonnière
		_boite(b, tourne.call(Vector3(xc, ep + 0.022, zc - (0.965 - CENTRE_CHAUSSURE))), Vector3(0.036, 0.022, 0.026),
			rot, P_FIXATION)
		_boite(b, tourne.call(Vector3(xc, ep + 0.028, zc - (0.64 - CENTRE_CHAUSSURE))), Vector3(0.034, 0.028, 0.032),
			rot, P_FIXATION)
		if chaussures:
			# la chaussure prise dans la fixation (même place que celle du corps, posé Y_CHAUSSURE plus haut)
			var n0: int = b.v.size()
			_chaussure(b, Vector3(xc, 0.11, 0.03), sx, 1.0, sx * chasse)
			for iv in range(n0, b.v.size()):
				b.v[iv] = b.v[iv] + Vector3(0.0, Y_CHAUSSURE, 0.0)
			b.lod = 2
	b.lod = 0
	return b.commit(mat)


## Ski (avec sa fixation) et chaussure d'après un modèle 3D acheté (Modeles3D, res://modeles_prives/, hors dépôt ;
## textures de marque non reprises : couleurs des parts du skieur) : skieur jouable seulement (`detail`). Repère : milieu
## de la chaussure sur la semelle du ski, spatule vers −z, pied droit (le gauche en miroir) ; ski ramené à 1,70 m.
const MODELE_SKI: String = "equipement_ski"


## Ajoute au bâti la pièce `piece` du modèle, transformée par `xf` (miroir en x d'abord si `miroir`). Part de chaque
## surface : son nom (« p15 »…) ; dessous du ski : semelle.
static func _glb_dans(b: Bati, piece: String, xf: Transform3D, miroir: bool, modele: String = MODELE_SKI) -> void:
	var m: Mesh = Modeles3D.maillages(modele).get(piece)
	if m == null:
		return
	var sm: Vector3 = Vector3(-1.0 if miroir else 1.0, 1.0, 1.0)
	for k in range(m.get_surface_count()):
		var m0: Material = m.surface_get_material(k)
		var part: int = int((m0.resource_name if m0 != null else "p15").trim_prefix("_t").trim_prefix("p"))
		var a: Array = m.surface_get_arrays(k)
		var V: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		var N: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
		var I: PackedInt32Array = a[Mesh.ARRAY_INDEX]
		var base: int = b.v.size()
		for i in range(V.size()):
			var nn: Vector3 = xf.basis * (N[i] * sm)
			var pp: int = P_SKI_SEMELLE if part == P_SKI and N[i].y < -0.5 else part
			b.pt(xf * (V[i] * sm), nn, pp)
		for t in range(0, I.size(), 3):
			b.tri(base + I[t], base + I[t + 1], base + I[t + 2])


## Semelle des chaussures au-dessus de la semelle des skis (corps chaussé posé d'autant plus haut :
## SkieurJoueur._apparence_ski).
const Y_CHAUSSURE: float = 0.045
## Bas de jambe du skieur chaussé (pantalon sur le haut de la chaussure), à SA place dans la chaussure : un tube de
## longueur 1 le long de +y, tiré du haut de la chaussure (TIBIA_BAS, repère des skis) au genou.
const TIBIA_BAS: Vector3 = Vector3(0.10, 0.11 + 0.13 + Y_CHAUSSURE, 0.02)


## Une chaussure seule, semelle à y = 0 (marche, skis à la main).
static func botte(mat: Material) -> ArrayMesh:
	var b: Bati = Bati.new()
	_chaussure(b, Vector3(0.0, 0.11, 0.03), 1.0, 1.0)
	return b.commit(mat)


## Marche en chaussures de ski, skis debout contre l'épaule droite : `phase` = distance parcourue (m), `allure` 0 (à
## l'arrêt) à 1. Même squelette « sans_tibias » que la glisse. Transformées : corps, bottes, cuisses, tibias, skis.
static func poser_marche(pose: Dictionary, phase: float, allure: float) -> Dictionary:
	var bassin: Vector3 = pose["bassin"]
	var w: float = phase * TAU / 1.15
	var P: Vector3 = Vector3(0.0, bassin.y + 0.02 * absf(cos(w)) * allure, 0.0)
	var bottes: Array = []
	var cuisses: Array = []
	var tibias: Array = []
	for i in range(2):
		var sx: float = -1.0 if i == 0 else 1.0
		var f: float = w + (PI if i == 0 else 0.0)
		var F: Vector3 = Vector3(sx * 0.10, maxf(0.0, cos(f)) * 0.10 * allure, -sin(f) * 0.27 * allure)
		bottes.append(Transform3D(Basis(Vector3.RIGHT, -maxf(0.0, cos(f)) * 0.25 * allure), F))
		var A: Vector3 = F + Vector3(0.0, 0.24, 0.02)
		var H: Vector3 = P + ((pose["hanche"][i] as Vector3) - bassin)
		var l1: float = float(pose["l1"][i])
		var l2: float = float(pose["l2"][i])
		var ha: Vector3 = A - H
		var d: float = clampf(ha.length(), absf(l1 - l2) + 0.01, l1 + l2 - 0.002)
		var ua: Vector3 = ha.normalized()
		var ca: float = clampf((l1 * l1 + d * d - l2 * l2) / (2.0 * l1 * d), -1.0, 1.0)
		var pp: Vector3 = (Vector3.FORWARD - ua * ua.dot(Vector3.FORWARD)).normalized()
		var K: Vector3 = H + ua * (l1 * ca) + pp * (l1 * sqrt(maxf(1.0 - ca * ca, 0.0)))
		cuisses.append(segment(K, H))
		tibias.append(segment(A, K))
	# skis debout (spatules en haut), dans la main droite, un peu penchés vers l'épaule
	var skis: Array = []
	for j in range(2):
		var bs: Basis = Basis(Vector3.BACK, -0.06) * Basis(Vector3.RIGHT, PI * 0.5) * Basis(Vector3.BACK, PI * j)
		skis.append(Transform3D(bs, Vector3(0.36 + 0.02 * j, 0.95, -0.30 - 0.05 * j)))
	return {"corps": Transform3D(Basis.IDENTITY, P - bassin), "bottes": bottes, "cuisses": cuisses, "tibias": tibias, "skis": skis}


## Cuisse : tube de longueur 1 le long de +y, du genou (0) à la hanche (1), rotule comprise.
static func cuisse(mat: Material) -> ArrayMesh:
	var b: Bati = Bati.new()
	_tube(b, [Vector3(0.0, -0.20, 0.0), Vector3(0.0, -0.16, 0.0), Vector3(0.0, -0.08, 0.0), Vector3.ZERO, Vector3(0.0, 0.5, 0.0), Vector3(0.0, 1.0, 0.0)],
		[0.022, 0.050, 0.072, 0.077, 0.086, 0.082], [0.024, 0.053, 0.076, 0.081, 0.088, 0.084], P_PANTALON, Vector3.RIGHT, true, true)
	return b.commit(mat)


static func tibia(mat: Material) -> ArrayMesh:
	var b: Bati = Bati.new()
	_tube(b, [Vector3.ZERO, Vector3(0.0, 0.15, 0.0), Vector3(0.0, 0.5, 0.0), Vector3(0.0, 1.0, 0.0), Vector3(0.0, 1.10, 0.0), Vector3(0.0, 1.16, 0.0)],
		[0.090, 0.084, 0.076, 0.076, 0.060, 0.024], [0.094, 0.086, 0.080, 0.080, 0.062, 0.026], P_PANTALON, Vector3.RIGHT, true, true)
	return b.commit(mat)


## Pose chaussée d'un squelette « sans_tibias » : bassin, hanches, longueurs de cuisse et de tibia (genou au haut de
## la chaussure), écart des pieds, ouverture du chasse-neige.
static func pose_chaussee(s1: Dictionary) -> Dictionary:
	var po: Dictionary = {"bassin": s1["bassin"], "hanche": [s1["hanche_g"], s1["hanche_d"]], "l1": [], "l2": [],
		"ecart": absf((s1["cheville_d"] as Vector3).x), "chasse": float(s1.get("chasse", 0.0)),
		"genou": [s1["genou_g"], s1["genou_d"]]}
	for c in ["g", "d"]:
		var ge: Vector3 = s1["genou_" + c]
		po["l1"].append((s1["hanche_" + c] as Vector3).distance_to(ge))
		po["l2"].append(ge.distance_to((s1["cheville_" + c] as Vector3) + Vector3(0.0, 0.13, -0.01)))
	return po


## Attitude en virage (retours d'utilisateur du 28/11/2026 : « ton ski reste à plat dans les virages et la fixation a
## l'air articulée, ce qui n'est pas le cas », puis « quand on carve, le buste reste droit, l'angle se fait au niveau
## du bassin, et là y a que ton ski intérieur qui touche la neige ; il faut que la carre du ski extérieur touche
## aussi, donc que la jambe extérieure se fléchisse moins pour que les deux skis touchent la neige tout le temps, et
## t'adaptes en fonction de la phase du virage et de l'angle d'inclinaison » ; les skieurs des pistes pareil, 28/11) :
##   - l'inclinaison φ (suivie de la vitesse × rotation du virage, donc de sa phase : nulle au changement de carres,
##     au plus fort au milieu) incline les JAMBES et le BASSIN, de la neige au bassin ;
##   - le BUSTE n'en garde que PART_BUSTE : l'angle se casse aux hanches (angulation) ;
##   - chaque ski est posé sur la neige, sur sa carre (roulis ANGULATION × φ par rapport à la verticale), à son écart
##     d'un pied à l'autre LE LONG DE LA NEIGE : les deux skis touchent, chacun sur sa carre ;
##   - le bassin incliné met la hanche intérieure plus bas : la jambe intérieure plie davantage, l'extérieure reste
##     plus tendue — cinématique inverse à deux segments (cuisse, tibia) de la hanche au haut de la chaussure,
##     genou vers l'avant et un peu rentré dans le virage. Les chaussures font corps avec les skis.
## Repère du corps (avant −z) : `nl` normale de la neige, `vl` verticale, `pose` de pose_chaussee. Rend les
## transformées (même repère) du corps sans jambes, des deux skis chaussés, des cuisses et des tibias (tubes unité).
const ANGULATION: float = 1.15
const CARRE_MAX: float = deg_to_rad(70.0)
const PART_BUSTE: float = 0.25
const DEMI_LARGEUR_SKI: float = 0.045

static func poser_carve(pose: Dictionary, nl: Vector3, vl: Vector3, phi: float) -> Dictionary:
	var f: Vector3 = (Vector3.FORWARD - nl * nl.dot(Vector3.FORWARD)).normalized()
	var lat: Vector3 = f.cross(nl).normalized()                      # à droite, le long de la neige
	# skis : sur la carre, roulés par rapport à la verticale ; posés sur leur carre (relevés de la demi-largeur)
	var carre: float = clampf(phi * ANGULATION, -CARRE_MAX, CARRE_MAX)
	var u0: Vector3 = (vl - f * f.dot(vl)).normalized()
	var u: Vector3 = u0.rotated(f, -carre)
	var bski: Basis = Basis(u.cross(-f), u, -f)
	var leve: float = DEMI_LARGEUR_SKI * sin(u.angle_to(nl))
	# bassin et buste
	var bassin: Vector3 = pose["bassin"]
	var up_l: Vector3 = vl.rotated(f, -phi)
	var bp: Basis = Basis(f, -phi)
	var bt: Basis = Basis(f, -phi * PART_BUSTE)
	# (29/11/2026 : « tu peux faire descendre le bassin encore plus bas en carving ») — jusqu'à 30 % plus bas
	var lh: float = (bassin.y + Y_CHAUSSURE) * (1.0 - 0.30 * pow(minf(absf(phi) / 1.1, 1.0), 1.3))
	var P: Vector3 = up_l * lh - f * bassin.z
	var ecart: float = float(pose["ecart"])
	var chasse: float = float(pose["chasse"])
	var skis: Array = []
	var cuisses: Array = []
	var tibias: Array = []
	for i in range(2):
		var sx: float = -1.0 if i == 0 else 1.0
		var bs: Basis = bski * Basis(Vector3.UP, sx * chasse)
		var F: Vector3 = lat * (sx * ecart) + nl * leve
		skis.append(Transform3D(bs, F))
		var A: Vector3 = F + bs * Vector3(0.0, TIBIA_BAS.y, TIBIA_BAS.z)
		var H: Vector3 = P + bp * ((pose["hanche"][i] as Vector3) - bassin)
		var l1: float = float(pose["l1"][i])
		var l2: float = float(pose["l2"][i])
		var ha: Vector3 = A - H
		var d: float = clampf(ha.length(), absf(l1 - l2) + 0.01, l1 + l2 - 0.002)
		var ua: Vector3 = ha.normalized()
		var ca: float = clampf((l1 * l1 + d * d - l2 * l2) / (2.0 * l1 * d), -1.0, 1.0)
		# genou : vers l'avant, un peu rentré dans le virage (et vers l'intérieur au chasse-neige)
		var pole: Vector3 = f - lat * (0.35 * clampf(phi, -1.0, 1.0)) - lat * (sx * (0.25 if chasse > 0.0 else 0.0))
		var pp: Vector3 = (pole - ua * pole.dot(ua)).normalized()
		var K: Vector3 = H + ua * (l1 * ca) + pp * (l1 * sqrt(maxf(1.0 - ca * ca, 0.0)))
		cuisses.append(segment(K, H))
		tibias.append(segment(A, K))
	return {"corps": Transform3D(bt, P - bt * bassin), "skis": skis, "cuisses": cuisses, "tibias": tibias}


## Transformée d'un tube de longueur 1 (le long de +y) tiré de a à b.
static func segment(a: Vector3, b: Vector3) -> Transform3D:
	var ax: Vector3 = b - a
	var l: float = maxf(ax.length(), 0.01)
	var y: Vector3 = ax / l
	var x: Vector3 = (Vector3.RIGHT - y * y.x).normalized()
	return Transform3D(Basis(x, y * l, x.cross(y)), a)


## Un bâton seul, debout du pied (0, 0, 0) à la poignée (0, 1,15, 0) :
## posé par le skieur jouable entre sa main et la neige.
## `detail` (skieur jouable) : le bâton du modèle acheté s'il est là (Modeles3D « baton », res://modeles_prives/, hors
## dépôt : tube, poignée, rondelle et pointe, au même repère ; Cimes-modeles m25_baton.py).
const LONG_BATON: float = 1.15
const MODELE_BATON: String = "baton"
static func baton(mat: Material, detail: bool = false) -> ArrayMesh:
	var b: Bati = Bati.new()
	if detail and Modeles3D.existe(MODELE_BATON):
		_glb_dans(b, "baton", Transform3D.IDENTITY, false, MODELE_BATON)
		return b.commit(mat)
	var pied: Vector3 = Vector3.ZERO
	var tete: Vector3 = Vector3(0.0, LONG_BATON, 0.0)
	var d: Vector3 = Vector3.UP
	_tube(b, [pied + d * 0.02, pied.lerp(tete, 0.5), tete - d * 0.12], [0.0055, 0.0085, 0.0095],
		[0.0055, 0.0085, 0.0095], P_BATON, Vector3.RIGHT, true, false)
	_tube(b, [tete - d * 0.14, tete - d * 0.06, tete], [0.015, 0.017, 0.016], [0.015, 0.017, 0.016],
		P_POIGNEE, Vector3.RIGHT, false, true)
	_bande(b, pied + d * 0.09, 0.042, 0.042, 0.0, TAU, 0.006, P_POIGNEE, Basis.IDENTITY)
	return b.commit(mat)


## Deux bâtons appuyés : tube effilé, poignée, dragonne, rondelle.
static func batons(mat: Material) -> ArrayMesh:
	var b: Bati = Bati.new()
	for sz in [-0.018, 0.018]:
		var pied: Vector3 = Vector3(0.0, 0.0, sz)
		var tete: Vector3 = Vector3(-0.07, 1.20, sz - 0.04)
		var d: Vector3 = (tete - pied).normalized()
		_tube(b, [pied + d * 0.02, pied.lerp(tete, 0.5), tete - d * 0.12], [0.0055, 0.0085, 0.0095],
			[0.0055, 0.0085, 0.0095], P_BATON, Vector3.RIGHT, true, false)
		_tube(b, [tete - d * 0.14, tete - d * 0.06, tete], [0.015, 0.017, 0.016], [0.015, 0.017, 0.016],
			P_POIGNEE, Vector3.RIGHT, false, true)
		var rot: Basis = Basis(Vector3.FORWARD, -atan2(d.x, d.y))
		_bande(b, pied + d * 0.09, 0.042, 0.042, 0.0, TAU, 0.006, P_POIGNEE, rot)
		_tube(b, [tete - d * 0.04, tete - d * 0.04 + Vector3(0.03, -0.09, 0.0), tete - d * 0.10 + Vector3(0.015, -0.13, 0.0)],
			[0.004, 0.004, 0.004], [0.010, 0.010, 0.010], P_SEMELLE)
	return b.commit(mat)


## Snowboard tenu debout : planche aux bouts arrondis, deux fixations à
## spoiler et sangles.
static func surf(mat: Material) -> ArrayMesh:
	var b: Bati = Bati.new()
	var L: float = 1.55
	var ep: float = 0.013
	for niveau in [0, 1]:
		b.lod = niveau
		var n_ys: int = 22 if niveau == 0 else 8
		var g: Array = []
		for j in range(n_ys + 1):
			var t: float = float(j) / float(n_ys)
			var y: float = t * L
			var w: float = 0.125 + 0.020 * pow(2.0 * t - 1.0, 2.0)
			var bout: float = 0.11
			if y < bout:
				w *= sqrt(maxf(1.0 - pow((bout - y) / bout, 2.0), 0.0))
			elif y > L - bout:
				w *= sqrt(maxf(1.0 - pow((y - (L - bout)) / bout, 2.0), 0.0))
			w = maxf(w, 0.004)
			var lev: float = 0.03 * (pow(maxf(0.0, (y - (L - 0.16)) / 0.16), 2.0) + pow(maxf(0.0, (0.16 - y) / 0.16), 2.0))
			var x0: float = lev
			var x1: float = lev + ep
			g.append([
				b.pt(Vector3(x0, y, -w), Vector3(-1, 0, 0), P_SKI_SEMELLE),
				b.pt(Vector3(x0, y, -w), Vector3(0, 0, -1), P_BOUCLE),
				b.pt(Vector3(x1, y, -w), Vector3(0, 0, -1), P_BOUCLE),
				b.pt(Vector3(x1, y, -w), Vector3(1, 0, 0), P_SURF),
				b.pt(Vector3(x1, y, w), Vector3(1, 0, 0), P_SURF),
				b.pt(Vector3(x1, y, w), Vector3(0, 0, 1), P_BOUCLE),
				b.pt(Vector3(x0, y, w), Vector3(0, 0, 1), P_BOUCLE),
				b.pt(Vector3(x0, y, w), Vector3(-1, 0, 0), P_SKI_SEMELLE)])
		for r in range(g.size() - 1):
			var l0: Array = g[r]
			var l1: Array = g[r + 1]
			for paire in [[0, 7], [1, 2], [3, 4], [5, 6]]:
				b.quad(l0[paire[0]], l1[paire[0]], l1[paire[1]], l0[paire[1]])
	b.lod = 0
	for y in [0.55, 1.00]:
		var x: float = 0.013
		_boite(b, Vector3(x + 0.012, y, 0.0), Vector3(0.012, 0.075, 0.115), Basis.IDENTITY, P_FIXATION)
		_boite(b, Vector3(x + 0.095, y + 0.06, 0.10), Vector3(0.085, 0.012, 0.07),
			Basis(Vector3.FORWARD, 0.15), P_FIXATION)
		for dy in [-0.035, 0.035]:
			_boite(b, Vector3(x + 0.060, y + dy, 0.0), Vector3(0.008, 0.016, 0.105), Basis.IDENTITY, P_SEMELLE)
	return b.commit(mat)
