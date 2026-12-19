class_name ChariotMidi
## Chariot et suspente du téléphérique de l'Aiguille du Midi d'après le modèle 3D acheté de la cabine
## (res://modeles_prives/, hors dépôt ; sans lui, le chariot dessiné de VehiculeRemontee._cabine_tph) : une rangée de
## huit galets à bandage orange sur le porteur (dessinés par le moteur : maillage_galet), quatre balanciers de deux
## galets articulés par la ligne
## (articuler_paires_tph), le corps (palonniers, poutre, attaches du tracteur, articulation) et la suspente, articulée
## au flanc du chariot (rien sous le porteur : le sabot des pylônes y passe). Échelle unique, celle de la caisse en
## longueur (0,3991) ; chariot redressé à plat ; mât VERTICAL comme dans le modèle, DX_SUSPENTE m à côté du porteur, la
## caisse centrée sous lui : le chariot est posé DX_SUSPENTE m en dedans de l'axe de la caisse, vers l'intérieur de la
## ligne (mât vers l'extérieur), et Telepherique.dx_porteur_tph décale d'autant porteur, tracteur et sabots.
## Pivots : Cimes-modeles/outils/m23_chariot_midi.py (repère du véhicule : origine sur l'axe du porteur, au milieu des
## galets ; x en travers, y en haut, z le long de la voie).

const MODELE: String = "chariot_midi"

## Pivots des pièces (m23_chariot_midi.py).
const PIVOTS: Dictionary = {
	"cadre": Vector3(0.0000, 0.0000, 0.0000),
	"galet_0": Vector3(0.0000, 0.2091, -1.6715),
	"galet_1": Vector3(0.0000, 0.2091, -1.2251),
	"galet_2": Vector3(0.0000, 0.2091, -0.6787),
	"galet_3": Vector3(0.0000, 0.2091, -0.2309),
	"galet_4": Vector3(0.0000, 0.2091, 0.2315),
	"galet_5": Vector3(0.0000, 0.2091, 0.6820),
	"galet_6": Vector3(0.0000, 0.2091, 1.2217),
	"galet_7": Vector3(0.0000, 0.2091, 1.6709),
	"paire_0": Vector3(0.0000, 0.0000, -1.4483),
	"paire_1": Vector3(0.0000, 0.0000, -0.4548),
	"paire_2": Vector3(0.0000, 0.0000, 0.4568),
	"paire_3": Vector3(0.0000, 0.0000, 1.4463),
	"suspente": Vector3(0.0000, 0.0000, 0.0000),
}
## Articulation chariot / suspente (axe en travers) : centre du balancement de la caisse.
const ARTICULATION: Vector3 = Vector3(0.0000, -0.2404, -0.0204)
## Rayon des galets au fond de la gorge (posés sur le porteur, R_CABLE).
const R_GALET: float = 0.1856
## Axe du mât de suspente (et de la caisse) à côté de l'axe du porteur, en travers (modèle : 0,73 × 0,3991).
const DX_SUSPENTE: float = 0.2914

static var _verrou: Mutex = Mutex.new()
static var _cache: Dictionary = {}       # rouge ? -> {pièce : maillage habillé}
static var _galets: Dictionary = {}      # léger ? -> maillage du galet dessiné

## Galet dessiné par le moteur, à la place des galets du modèle (retour d'utilisateur du 19/12/2026 : « reprends une vraie
## photo des galets […] qui tournent et qui ne sont pas carrés ») — photos du chariot du 2e tronçon, reportage n° 1000 de
## remontees-mecaniques.net (2007) : roue d'aluminium coulé gris clair, voile en retrait raidi de dix nervures
## rayonnantes avec dix alvéoles rondes entre elles, moyeu saillant boulonné ; large bandage orange en deux bourrelets
## de part et d'autre de la gorge où roule le porteur. Huit galets en ligne, par paires sur balanciers (inchangé).
## Cotes (mètres, axe x ; a le long de l'axe, r au rayon) : gorge R_GALET (pose du chariot inchangée) ; bandage Ø 0,43
## sur 0,12 de large et 3,4 cm d'épaisseur, deux bourrelets égaux (retour d'utilisateur du 19/12/2026 : « diminue
## l'épaisseur du truc orange », 0,17 × 4,4 cm avant), jour de 1,8 cm entre les deux galets d'une paire (entraxe 0,446
## du modèle) ; jante r 0,16 à 0,18 ; voile à |a| 0,045 ; nervures de r 0,07 à 0,15 ; moyeu r 0,066, chapeau sombre
## r 0,045 ; tout ESTIMÉ sur photo
## (le Ø du bandage au rapport de l'entraxe d'une paire, le reste au rapport du Ø). Révolution à 40 côtés (complet) ou
## 20 (léger, sans alvéoles ni boulons). Une alvéole de chaque face, sombre (masse d'équilibrage), et des nervures
## inégales d'un rien : on voit le galet tourner.
const R_BANDAGE: float = 0.214
## Profils (a, r), parcourus dans le sens trigonométrique autour de la matière (normale extérieure à droite).
const PROFIL_BANDAGE: Array = [Vector2(0.060, 0.180), Vector2(0.060, 0.209), Vector2(0.055, 0.214), Vector2(0.036, 0.214),
	Vector2(0.028, 0.207), Vector2(0.016, 0.192), Vector2(0.0, 0.1856), Vector2(-0.016, 0.192), Vector2(-0.028, 0.207),
	Vector2(-0.036, 0.214), Vector2(-0.055, 0.214), Vector2(-0.060, 0.209), Vector2(-0.060, 0.180)]
const PROFIL_ROUE: Array = [Vector2(0.09, 0.0), Vector2(0.09, 0.060), Vector2(0.045, 0.066), Vector2(0.045, 0.150),
	Vector2(0.062, 0.160), Vector2(0.062, 0.180), Vector2(-0.062, 0.180), Vector2(-0.062, 0.160), Vector2(-0.045, 0.150),
	Vector2(-0.045, 0.066), Vector2(-0.09, 0.060), Vector2(-0.09, 0.0)]
const PROFIL_CHAPEAU: Array = [Vector2(0.10, 0.0), Vector2(0.10, 0.035), Vector2(0.09, 0.045)]


static func maillage_galet(leger: bool) -> ArrayMesh:
	_verrou.lock()
	var m: ArrayMesh = _galets.get(leger)
	_verrou.unlock()
	if m != null:
		return m
	var n: int = 20 if leger else 40
	m = ArrayMesh.new()
	for nom in ["orange_sabot", "alu_pince", "peinture_anthracite"]:
		var st: SurfaceTool = SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		_remplir(st, nom, n, leger)
		var k0: int = m.get_surface_count()
		MeshMerge.valider(st, m)
		if m.get_surface_count() > k0:
			m.surface_set_material(k0, RemonteeKit.mat(nom))
	_verrou.lock()
	if not _galets.has(leger):
		_galets[leger] = m
	m = _galets[leger]
	_verrou.unlock()
	return m


## Pièces du galet d'une matière (maillage_galet).
static func _remplir(st: SurfaceTool, nom: String, n: int, leger: bool) -> void:
	if nom == "orange_sabot":
		_tour(st, PROFIL_BANDAGE, n)
		return
	if nom == "peinture_anthracite":
		_tour(st, PROFIL_CHAPEAU, maxi(n / 2, 12))
		var gauche: Array = []
		for i in range(PROFIL_CHAPEAU.size() - 1, -1, -1):
			gauche.append(Vector2(-(PROFIL_CHAPEAU[i] as Vector2).x, (PROFIL_CHAPEAU[i] as Vector2).y))
		_tour(st, gauche, maxi(n / 2, 12))
		for sa in [-1.0, 1.0]:
			# alvéoles rondes entre les nervures (complet) ; l'une, sombre, aussi en léger
			for i in (range(10) if not leger else [0]):
				var t: float = TAU * (i + 0.5) / 10.0
				_disque(st, Vector3(sa * 0.0462, cos(t) * 0.108, sin(t) * 0.108), Vector3(sa, 0, 0), 0.024 if i == 0 else 0.021, 10)
		return
	_tour(st, PROFIL_ROUE, n)
	for sa in [-1.0, 1.0]:
		for i in range(10):
			# nervures du voile, de la jante au moyeu ; une sur deux un peu plus épaisse (le motif ne se fige pas)
			var t: float = TAU * i / 10.0
			var e_r: Vector3 = Vector3(0.0, cos(t), sin(t))
			var e_t: Vector3 = Vector3(0.0, -sin(t), cos(t))
			var l: float = 0.150 - 0.066
			_boite(st, Vector3(sa * 0.053, 0.0, 0.0) + e_r * (0.066 + l * 0.5), Vector3(sa, 0, 0), e_r, e_t,
				Vector3(0.008, l * 0.5, 0.008 if i % 2 == 0 else 0.0065))
		if not leger:
			for i in range(6):
				# boulons du moyeu
				var t: float = TAU * i / 6.0 + 0.3
				_boite(st, Vector3(sa * 0.096, cos(t) * 0.053, sin(t) * 0.053), Vector3(sa, 0, 0),
					Vector3(0.0, cos(t), sin(t)), Vector3(0.0, -sin(t), cos(t)), Vector3(0.008, 0.007, 0.007))


## Triangle tourné vers `nrm` (Godot : faces avant dans le sens horaire).
static func _tri(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, na: Vector3, nb: Vector3, nc: Vector3) -> void:
	if (b - a).cross(c - a).dot(na + nb + nc) > 0.0:
		var x: Vector3 = b
		b = c
		c = x
		var y: Vector3 = nb
		nb = nc
		nc = y
	st.set_normal(na)
	st.add_vertex(a)
	st.set_normal(nb)
	st.add_vertex(b)
	st.set_normal(nc)
	st.add_vertex(c)


## Solide de révolution autour de x : profil (a, r), normales lisses autour de l'axe, vives d'un segment à l'autre.
static func _tour(st: SurfaceTool, prof: Array, n: int) -> void:
	for i in range(prof.size() - 1):
		var p0: Vector2 = prof[i]
		var p1: Vector2 = prof[i + 1]
		var d: Vector2 = p1 - p0
		var n2: Vector2 = Vector2(d.y, -d.x).normalized()
		for k in range(n):
			var t0: float = TAU * k / n
			var t1: float = TAU * (k + 1) / n
			var c0: Vector2 = Vector2(cos(t0), sin(t0))
			var c1: Vector2 = Vector2(cos(t1), sin(t1))
			var a0: Vector3 = Vector3(p0.x, p0.y * c0.x, p0.y * c0.y)
			var a1: Vector3 = Vector3(p0.x, p0.y * c1.x, p0.y * c1.y)
			var b0: Vector3 = Vector3(p1.x, p1.y * c0.x, p1.y * c0.y)
			var b1: Vector3 = Vector3(p1.x, p1.y * c1.x, p1.y * c1.y)
			var n0: Vector3 = Vector3(n2.x, n2.y * c0.x, n2.y * c0.y)
			var n1: Vector3 = Vector3(n2.x, n2.y * c1.x, n2.y * c1.y)
			if p0.y > 1e-5:
				_tri(st, a0, a1, b0, n0, n1, n0)
			if p1.y > 1e-5:
				_tri(st, a1, b1, b0, n1, n1, n0)


## Boîte centrée en `c`, axes (unitaires) u, v, w, demi-côtés h ; la face −u (contre le voile) n'est pas posée.
static func _boite(st: SurfaceTool, c: Vector3, u: Vector3, v: Vector3, w: Vector3, h: Vector3) -> void:
	var ax: Array = [u * h.x, v * h.y, w * h.z]
	for f in [[0, 1.0], [1, 1.0], [1, -1.0], [2, 1.0], [2, -1.0]]:
		var i: int = f[0]
		var nn: Vector3 = (ax[i] as Vector3).normalized() * float(f[1])
		var o: Vector3 = c + (ax[i] as Vector3) * float(f[1])
		var p: Vector3 = ax[(i + 1) % 3]
		var q: Vector3 = ax[(i + 2) % 3]
		_tri(st, o - p - q, o + p - q, o + p + q, nn, nn, nn)
		_tri(st, o - p - q, o + p + q, o - p + q, nn, nn, nn)


## Disque plat de rayon r, normale nn, centré en c.
static func _disque(st: SurfaceTool, c: Vector3, nn: Vector3, r: float, n: int) -> void:
	var u: Vector3 = Vector3.UP if absf(nn.y) < 0.9 else Vector3.RIGHT
	u = (u - nn * u.dot(nn)).normalized()
	var w: Vector3 = nn.cross(u)
	for k in range(n):
		var t0: float = TAU * k / n
		var t1: float = TAU * (k + 1) / n
		_tri(st, c, c + (u * cos(t0) + w * sin(t0)) * r, c + (u * cos(t1) + w * sin(t1)) * r, nn, nn, nn)


static func existe() -> bool:
	return Modeles3D.existe(MODELE)


## Maillages habillés des pièces ; 1er tronçon (`rouge`) : corps rouge, galets nus (photos), comme le chariot dessiné.
static func maillages(rouge: bool) -> Dictionary:
	_verrou.lock()
	var deja: Dictionary = _cache.get(rouge, {})
	_verrou.unlock()
	if not deja.is_empty():
		return deja
	var res: Dictionary = {}
	var habit: Callable = func(k: String) -> Material:
		var nom: String = k if not k.is_empty() else "peinture_anthracite"
		if rouge and nom == "peinture_anthracite":
			nom = "cabine_rouge"
		return RemonteeKit.mat(nom)
	var src: Dictionary = Modeles3D.maillages(MODELE)
	for k in src:
		if String(k).begins_with("galet_"):
			continue          # (galets du modèle masqués : maillage_galet)
		res[k] = Modeles3D.habiller(src[k], habit)
	_verrou.lock()
	if not _cache.has(rouge):
		_cache[rouge] = res
	res = _cache[rouge]
	_verrou.unlock()
	return res


## Pose le chariot dans `ch` (nœud « Pince » du véhicule) et la suspente dans le véhicule `v` ; renvoie le pivot du
## balancement (l'articulation). Les balanciers passent par v._paire_tph (posés par la ligne), les galets roulent
## (v._galets_roul, méta r). `cote` (v.cote_tph, ±1) : côté extérieur de la ligne, où va le mât ; sur la voie −x, le
## chariot et la suspente sont posés en miroir.
static func poser(v: VehiculeRemontee, ch: Node3D, rouge: bool, cote: float) -> Vector3:
	var sx: float = -1.0 if cote < 0.0 else 1.0
	var x_ch: float = -sx * DX_SUSPENTE              # axe du porteur dans le repère du véhicule (caisse en x = 0)
	ch.position.x = x_ch
	ch.scale = Vector3(sx, 1.0, 1.0)
	var mm: Dictionary = maillages(rouge)
	var mi := func(pere: Node3D, nom: String, pos: Vector3) -> MeshInstance3D:
		var m: MeshInstance3D = MeshInstance3D.new()
		m.name = nom
		m.mesh = mm.get(nom)
		m.position = pos
		pere.add_child(m)
		return m
	mi.call(ch, "cadre", PIVOTS["cadre"])
	for k in range(4):
		var pp: Vector3 = PIVOTS["paire_%d" % k]
		var ga: Vector3 = PIVOTS["galet_%d" % (2 * k)]
		var gb: Vector3 = PIVOTS["galet_%d" % (2 * k + 1)]
		var paire: Node3D = v._paire_tph(ch, 0.0, pp.z, absf(gb.z - ga.z) * 0.5)
		mi.call(paire, "paire_%d" % k, Vector3.ZERO)
		for j in [2 * k, 2 * k + 1]:
			var gn: Node3D = Node3D.new()
			gn.name = "GaletChariot"
			gn.position = (PIVOTS["galet_%d" % j] as Vector3) - pp
			gn.set_meta("r", R_GALET)
			paire.add_child(gn)
			# (galets du modèle masqués : ceux du moteur, de révolution, à la même place — retour d'utilisateur du 19/12/2026)
			var mg: MeshInstance3D = MeshInstance3D.new()
			mg.name = "galet_%d" % j
			mg.mesh = maillage_galet(PerfManager.allege or OS.has_feature("web"))
			gn.add_child(mg)
			v._galets_roul.append(gn)
	var sus: Node3D = Node3D.new()
	sus.name = "SuspenteMidi"
	sus.position = Vector3(x_ch, 0.0, 0.0)
	sus.scale = Vector3(sx, 1.0, 1.0)
	v.add_child(sus)
	mi.call(sus, "suspente", PIVOTS["suspente"])
	return Vector3(x_ch, ARTICULATION.y, ARTICULATION.z)
