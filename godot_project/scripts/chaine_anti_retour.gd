extends RefCounted
## Chaîne à dents pivotantes des rampes d'une gare à tapis (GareTapis ; Perdrix 1974). Elle tourne au-dessus du rail, à
## l'aplomb de la plaque qui dépasse au milieu des deux pinces (Cabine1974.Y_PLAQUE). Une dent pend, tenue vers l'arrière par
## une butée : la cabine qui va plus vite que la chaîne la replie vers l'avant et passe, la dent retombe (clac) ; la cabine qui
## ralentit sous la vitesse de la chaîne est rattrapée, la dent bute sur la plaque (clac sourd) et la pousse jusqu'en haut.
## Témoignage et vidéos d'un habitué ; schéma du reportage (place, sens) ; texte d'époque : la chaîne marche 8 s après chaque
## débrayage (vidéo : dix). Longueur des dents relevée sur une image, le tube de la suspente (11 cm) pour échelle, à 5 cm près ;
## hauteurs, rayon des pignons et maillons : ESTIMÉS.
## Dessin : chaque dent (MultiMesh) est posée d'après sa place sur la boucle, sans mémoire : repliée par la plaque, en pendule
## après son passage, couchée par son poids sur le brin du dessus. Les maillons avancent dans le nuanceur.

const GareTapis: GDScript = preload("res://scripts/gare_tapis.gd")
const U0: float = 4.6                  # m du nez : pignon du bas (schéma : au tiers de la rampe)
const U1: float = 9.4                  # pignon du haut
const U0_LANCEUR: float = 3.0
const U1_LANCEUR: float = 9.6
const R: float = 0.16                  # pignons
const PAS: float = 0.18                # un clac toutes les 0,30 s dans la cabine, la chaîne à 0,6 m/s (trois vidéos)
const DENT: float = 0.165              # de l'axe d'une dent à sa pointe
const MORSURE: float = 0.065           # m, pointe sous le haut de la plaque, au pignon du bas
const SORTIE: float = 0.08             # m dont la chaîne s'écarte du rail d'un bout à l'autre : la dent lâche la plaque avant le pignon
const PLI_MAX: float = deg_to_rad(80.0)
const EP: float = 0.5 * VehiculeRemontee.Cabine1974.EP_PLAQUE + 0.011      # de l'axe de la dent qui pousse au milieu de la plaque
const X: float = VehiculeRemontee.Cabine1974.X_TUBE
const ECART_LAMES: float = 0.0275      # demi-écart des deux lames d'une dent

var lg: LigneRemontee
var _gare: WeakRef
## Lien FAIBLE : la gare tient déjà ses chaînes ; tenue en retour, ni l'une ni les autres n'étaient jamais libérées, et le jeu
## plantait en se fermant (01/01/2027, banc_versions sur le PC).
var gare: RefCounted:
	get:
		return _gare.get_ref() if _gare != null else null
	set(g):
		_gare = weakref(g)
var aval: bool
var arrivee: bool
var pieces: Array = []                 # nœuds à ne pas fusionner
var avance: float = 0.0                # m de chaîne
var reste: float = 0.0                 # m de chaîne avant l'arrêt
var attente: float = 0.0               # m de retard au départ : la dent doit se trouver derrière la plaque à la prise
var suivie: bool = false               # gare proche : dents posées et sons relevés à la dernière image
var cabine: int = -1                   # celle que la chaîne sert
var evenements: Array = []             # [0 dent passée | 1 prise | 2 dent qui bascule au pignon du haut, point (repère de la ligne), image]
var comptes: PackedInt32Array = PackedInt32Array([0, 0, 0])     # depuis la construction, par genre
var _rep: Transform3D                  # z : marche ; y : normale ; origine : axe de la chaîne, brin du dessous, au pignon du bas
var _inv: Transform3D
var _l: float
var _tour: float
var _n: int
var _pas: float
var _mm: MultiMesh
var _mat: ShaderMaterial
var _pignons: Array = []
var poses: Array[Transform3D] = []     # des dents, dans le repère de la chaîne (sans écran, le MultiMesh ne les rend pas)
var _passees: int = 0
var _z_avant: float = -INF
var _prise_faite: bool = false
static var _pieces: Dictionary = {}
static var _verrou: Mutex = Mutex.new()


## Pièces partagées libérées en quittant le jeu (RemonteesDomaine), avant la carte graphique.
static func vider() -> void:
	_verrou.lock()
	_pieces.clear()
	_verrou.unlock()


static func _piece(cle: String) -> ArrayMesh:
	_verrou.lock()
	var m: ArrayMesh = _pieces.get(cle)
	_verrou.unlock()
	return m


## Garde la pièce neuve, ou rend celle qu'un autre fil a rangée entre-temps.
static func _ranger(cle: String, neuve: ArrayMesh) -> ArrayMesh:
	_verrou.lock()
	if not _pieces.has(cle):
		_pieces[cle] = neuve
	var m: ArrayMesh = _pieces[cle]
	_verrou.unlock()
	return m


func _init(g: RefCounted, n: Node3D, aval_: bool, arrivee_: bool) -> void:
	gare = g
	lg = g.lg
	aval = aval_
	arrivee = arrivee_
	_rep = _repere()
	_inv = _rep.affine_inverse()
	_tour = 2.0 * _l + TAU * R
	_n = int(round(_tour / PAS))
	_pas = _tour / _n
	poses.resize(_n)
	_dessiner(n)
	_poser(INF, INF, 0.0)


func _plaque(u: float) -> Vector3:
	var s: float = lg.s_gare(aval, u if arrivee else lg.longueur_zone(aval) - u)
	return (lg.point(s)[0] as Vector3) + lg._dehors(s) * X + Vector3(0, VehiculeRemontee.Cabine1974.Y_PLAQUE, 0)


func _repere() -> Transform3D:
	var a: Vector3 = _plaque(U0) if arrivee else _plaque(U1_LANCEUR)
	var b: Vector3 = _plaque(U1) if arrivee else _plaque(U0_LANCEUR)
	var dy: float = DENT - MORSURE
	if not arrivee:                       # au-dessus de toutes les plaques : elle ne sert pas
		dy = DENT + 0.03
		var plus: float = 0.0
		for k in range(1, 20):
			plus = maxf(plus, _plaque(lerpf(U1_LANCEUR, U0_LANCEUR, k / 20.0)).y - lerpf(a.y, b.y, k / 20.0))
		dy += plus
	a.y += dy
	b.y += dy + (SORTIE if arrivee else 0.0)
	var t: Vector3 = (b - a).normalized()
	var haut: Vector3 = (Vector3.UP - t * t.y).normalized()
	_l = a.distance_to(b)
	return Transform3D(Basis(haut.cross(t), haut, t), a)


# --- marche ---

## `d` : m de chaîne à pleine marche depuis la dernière image (régime compris), pour v_tapis = 1 (elle va à la vitesse des tapis).
func avancer(d: float, pres: bool) -> void:
	suivie = pres
	var z0: float = lg.s_gare(aval, GareTapis.X_PLAT)
	var p: Array = gare.prise(lg.vitesse)
	var qui: int = -1
	var u: float = -1.0
	for i in lg._vehicules.size():
		var x: float = float(lg._vehicules[i][1]) - z0
		if x >= 0.0 and x < U1 + 0.6 - GareTapis.X_PLAT and x + GareTapis.X_PLAT > u:
			u = x + GareTapis.X_PLAT
			qui = i
	var v: float = gare.v_tapis
	if qui != cabine:
		cabine = qui
		_z_avant = -INF
		_prise_faite = false
		avance = fposmod(avance, _tour)
		if qui >= 0:
			reste = v * GareTapis.T_CHAINE
			attente = _retard(u, p) if p[1] < INF else 0.0
	var pousse: bool = qui >= 0 and u >= float(p[1]) and u < U1 - 0.2
	var pas: float = v * d
	if attente > 0.0:
		attente -= pas
		pas = maxf(-attente, 0.0)
	if reste <= 0.0 and not pousse:
		if qui < 0:
			return
		pas = 0.0
	reste -= pas
	if pres and floor((avance + pas) / _pas) > floor(avance / _pas):
		_noter(2, _rep * Vector3(0, 2.0 * R, _l))
	avance += pas
	var z: float = INF
	if qui >= 0:
		z = (_inv * _plaque(u)).z
		if pousse:                        # la dent qui pousse reste contre la plaque (écart d'intégration rattrapé)
			avance += clampf(wrapf(z - EP - avance, -_pas * 0.5, _pas * 0.5), -0.01, 0.01)
		if pres:
			_entendre(z, u, p)
	if pres:
		_mat.set_shader_parameter("avance", avance)
		for g in _pignons:
			(g[0] as Node3D).transform = (g[1] as Transform3D) * Transform3D(Basis(Vector3.RIGHT, avance / R), Vector3.ZERO)
		_poser(z, u, (gare.vitesse(u, 1.0e4, lg.vitesse) - (v if pas > 0.0 else 0.0)) if qui >= 0 else 0.0)


## Retard à prendre pour qu'une dent se trouve contre la plaque quand la cabine, à u, arrive au point de prise.
func _retard(u: float, p: Array) -> float:
	var t: float = 0.0
	var x: float = u
	while x < float(p[1]):
		var v: float = gare.vitesse(x, 1.0e4, lg.vitesse)
		t += 0.005 / v
		x += 0.005
	return fposmod(avance + gare.v_tapis * t - ((_inv * _plaque(p[1])).z - EP), _pas)


## Une dent passée : la plaque l'a repliée et relâchée depuis la dernière image. La prise : la dent qui rattrape la cabine.
func _entendre(z: float, u: float, p: Array) -> void:
	if u < float(p[0]):
		var k: int = int(floor((z - EP - _lache(z) - avance) / _pas))
		if _z_avant > -INF and k > _passees and z > 0.0 and z < _l:
			_noter(0, _rep * Vector3(0, 0, z))
		_passees = k
		_z_avant = z
	elif u >= float(p[1]) and not _prise_faite:
		_prise_faite = true
		if _z_avant > -INF:
			_noter(1, _rep * Vector3(0, 0, z))


func _noter(genre: int, p: Vector3) -> void:
	comptes[genre] += 1
	evenements.append([genre, p, Engine.get_process_frames()])
	if evenements.size() > 8:
		evenements = evenements.slice(-8)


## Hauteur de l'axe des dents au-dessus du haut de la plaque, quand celle-ci est à z du pignon du bas.
func _haut(z: float) -> float:
	var s: float = float(_haut_z[clampi(int(z / _l * (_haut_z.size() - 1)), 0, _haut_z.size() - 1)]) if not _haut_z.is_empty() else 0.1
	return s


var _haut_z: PackedFloat32Array = PackedFloat32Array()
var _couchee: int = -1                 # dent encore couchée sur la plaque quand la cabine devient plus lente que la chaîne


## Avance de la plaque sur l'axe de la dent quand elle lâche la pointe.
func _lache(z: float) -> float:
	var h: float = _haut(z)
	return sqrt(maxf(DENT * DENT - h * h, 0.0))


# --- dessin ---

## Pli d'une dent à p mètres sur la boucle : son poids seul. ψ : angle du brin (0 dessous, π dessus).
func _pli(p: float, psi: float) -> float:
	var q: float = p - _l - PI * R
	if q >= 0.0 and q < 0.2:              # elle bascule en passant sur le brin du dessus
		return PLI_MAX * smoothstep(0.0, 0.2, q)
	var gz: float = -_rep.basis.z.y
	var gy: float = -_rep.basis.y.y
	var a: float = atan2(gz * cos(psi) + gy * sin(psi), gz * sin(psi) - gy * cos(psi))
	if q < 0.0 or a < 0.0:
		return 0.0
	return minf(a, PLI_MAX)


func _poser(z: float, u: float, dv: float) -> void:
	if _haut_z.is_empty():
		_haut_z.resize(49)
		for k in range(49):
			var uz: float = lerpf(U0, U1, k / 48.0) if arrivee else lerpf(U1_LANCEUR, U0_LANCEUR, k / 48.0)
			_haut_z[k] = clampf(-(_inv * _plaque(uz)).y, 0.02, DENT + 0.2)
	var pr: Array = gare.prise(lg.vitesse)
	var passe: bool = z < INF and u < float(pr[0])
	var lente: bool = z < INF and not passe and u < float(pr[1])
	if not lente:
		_couchee = -1
	for k in range(_n):
		var p: float = fposmod(avance + k * _pas, _tour)
		var psi: float = 0.0
		var o: Vector3 = Vector3(0, 0, p)
		if p > 2.0 * _l + PI * R:
			psi = PI + (p - 2.0 * _l - PI * R) / R
			o = Vector3(0, R - R * cos(psi), R * sin(psi))
		elif p > _l + PI * R:
			psi = PI
			o = Vector3(0, 2.0 * R, 2.0 * _l + PI * R - p)
		elif p > _l:
			psi = (p - _l) / R
			o = Vector3(0, R - R * cos(psi), _l + R * sin(psi))
		var pli: float = _pli(p, psi)
		# (cabine rattrapée : la dent couchée sur la plaque se redresse devant elle, celle d'après, déjà retombée, la prendra)
		if (passe or lente and k == _couchee) and p <= _l:
			var d: float = z - p + EP
			var h: float = _haut(z)
			if d > 0.0 and h < DENT:
				var dl: float = _lache(z)
				if d < dl + 2.0 * EP:          # couchée contre le haut de la plaque, puis la pointe posée dessus jusqu'à son bord arrière
					pli = atan2(minf(d, dl), h)
					_couchee = k
				elif dv > 0.05:
					var w: float = sqrt(1.5 * GareTapis.G / DENT) * (d - dl - 2.0 * EP) / dv
					pli = acos(h / DENT) * cos(w) if w < PI * 0.5 else 0.0
		poses[k] = Transform3D(Basis(Vector3.RIGHT, -(psi + pli)), o)
		_mm.set_instance_transform(k, poses[k])


const CODE_MAILLONS: String = """
shader_type spatial;
render_mode cull_disabled;
uniform float avance = 0.0;
uniform float l = 4.0;
void vertex() {
	// UV.x : milieu du maillon sur la boucle ; VERTEX : ses points autour de ce milieu (y vers l'extérieur de la boucle)
	float r = %f;
	float p = mod(UV.x + avance, 2.0 * l + 6.2831853 * r);
	float a = 0.0;
	vec2 c = vec2(p, 0.0);
	if (p > 2.0 * l + 3.14159265 * r) {
		a = 3.14159265 + (p - 2.0 * l - 3.14159265 * r) / r;
		c = vec2(r * sin(a), r - r * cos(a));
	} else if (p > l + 3.14159265 * r) {
		a = 3.14159265;
		c = vec2(2.0 * l + 3.14159265 * r - p, 2.0 * r);
	} else if (p > l) {
		a = (p - l) / r;
		c = vec2(l + r * sin(a), r - r * cos(a));
	}
	vec2 t = vec2(cos(a), sin(a));
	vec2 e = vec2(sin(a), -cos(a));
	VERTEX.zy = c + t * VERTEX.z + e * VERTEX.y;
	NORMAL.zy = t * NORMAL.z + e * NORMAL.y;
}
void fragment() {
	ALBEDO = vec3(0.045, 0.043, 0.040);
	ROUGHNESS = 0.45;
	METALLIC = 0.5;
}
"""


func _dessiner(n: Node3D) -> void:
	_mm = MultiMesh.new()
	_mm.transform_format = MultiMesh.TRANSFORM_3D
	_mm.mesh = _dent()
	_mm.instance_count = _n
	var dents: MultiMeshInstance3D = MultiMeshInstance3D.new()
	dents.name = "Dents"
	dents.multimesh = _mm
	dents.visibility_range_end = 90.0
	_mat = GareTapis._matiere(CODE_MAILLONS % R)
	_mat.set_shader_parameter("l", _l)
	var maillons: MeshInstance3D = MeshInstance3D.new()
	maillons.name = "Maillons"
	maillons.mesh = _maillons(_n * 3, _tour)
	maillons.material_override = _mat
	maillons.visibility_range_end = 45.0
	for e in [dents, maillons]:
		e.transform = _rep
		e.custom_aabb = AABB(Vector3(-0.1, -0.25, -0.4), Vector3(0.2, 0.85, _l + 0.8))
		n.add_child(e)
		pieces.append(e)
	for z in [0.0, _l]:
		var mi: MeshInstance3D = MeshInstance3D.new()
		mi.name = "Pignon"
		mi.mesh = _pignon()
		mi.transform = _rep.translated_local(Vector3(0, R, z))
		mi.visibility_range_end = 60.0
		n.add_child(mi)
		pieces.append(mi)
		_pignons.append([mi, mi.transform])
	# joues entre les deux brins, moteur au pignon du haut, suspentes de part et d'autre de la chaîne
	var x: Vector3 = _rep.basis.x
	var pa: Vector3 = _rep * Vector3(0, R, 0.10)
	var pb: Vector3 = _rep * Vector3(0, R, _l - 0.10)
	var m: String = "rouge_carmin" if arrivee else "vert_bouteille"
	for s in [-0.055, 0.055]:
		RemonteeKit.poutre(n, pa + x * s, pb + x * s, 0.012, 0.19, m)
	for z in [0.0, _l]:
		RemonteeKit.barre(n, _rep * Vector3(-0.09, R, z), _rep * Vector3(0.09, R, z), 0.022, "acier", 8)
	var dehors: float = signf(x.dot(lg._dehors(lg.s_gare(aval, U1 if arrivee else lg.longueur_zone(aval) - U1))))
	RemonteeKit.boite_en(n, Vector3(0.20, 0.24, 0.40), (_rep * Vector3(dehors * 0.19, R, _l if arrivee else 0.0)) , "vert_bouteille")
	var y: float = lg.terrain(0.0 if aval else lg.longueur_h()) + lg.h_rail_gare() + LigneRemontee.Y_CAPOT + 0.1
	for q in [0.12, 0.5, 0.88]:
		for s in [-0.085, 0.085]:
			var c: Vector3 = pa.lerp(pb, q) + x * s
			RemonteeKit.barre(n, c - Vector3(0, 0.05, 0), Vector3(c.x, y, c.z), 0.014, "jaune_rail_use", 6)


## Une dent, axe à l'origine, pendue vers −y : deux lames plates, leur axe, le talon de la butée.
static func _dent() -> ArrayMesh:
	var deja: ArrayMesh = _piece("dent")
	if deja == null:
		var st: SurfaceTool = SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for sx in [-1.0, 1.0]:
			GareTapis._prisme(st, PackedVector2Array([Vector2(-0.011, -DENT), Vector2(0.007, -DENT), Vector2(0.011, -DENT + 0.012), Vector2(0.011, 0.020), Vector2(-0.011, 0.020)]), sx * ECART_LAMES - 0.004, sx * ECART_LAMES + 0.004)
		GareTapis._prisme(st, PackedVector2Array([Vector2(-0.008, -0.008), Vector2(0.008, -0.008), Vector2(0.008, 0.008), Vector2(-0.008, 0.008)]), -0.040, 0.040)
		GareTapis._prisme(st, PackedVector2Array([Vector2(-0.030, 0.004), Vector2(-0.008, 0.004), Vector2(-0.008, 0.020), Vector2(-0.030, 0.020)]), -0.030, 0.030)
		var m: ArrayMesh = st.commit()
		m.surface_set_material(0, RemonteeKit.mat("acier_noir"))
		deja = _ranger("dent", m)
	return deja


static func _maillons(nb: int, tour: float) -> ArrayMesh:
	var cle: String = "maillons_%d_%.3f" % [nb, tour]
	var deja: ArrayMesh = _piece(cle)
	if deja == null:
		var st: SurfaceTool = SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var p: float = tour / nb
		for k in range(nb):
			var x: float = 0.017 if k % 2 == 0 else 0.011
			st.set_uv(Vector2(k * p, 0))
			GareTapis._prisme(st, PackedVector2Array([Vector2(-p * 0.62, -0.013), Vector2(p * 0.62, -0.013), Vector2(p * 0.62, 0.013), Vector2(-p * 0.62, 0.013)]), -x, x)
		deja = _ranger(cle, st.commit())
	return deja


## Pignon : disque noir denté ; axe le long de x.
static func _pignon() -> ArrayMesh:
	var deja: ArrayMesh = _piece("pignon")
	if deja == null:
		var st: SurfaceTool = SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		st.set_color(Color.WHITE)
		GareTapis._rouleau(st, R - 0.012, -0.010, 0.010, 24, Color.WHITE, Vector2.ZERO)
		GareTapis._rouleau(st, 0.045, -0.030, 0.030, 12, Color.WHITE, Vector2.ZERO)
		for k in range(24):                 # dents du pignon
			var a: Vector3 = Vector3(0, cos(TAU * k / 24.0), sin(TAU * k / 24.0))
			var b: Vector3 = Vector3(0, cos(TAU * (k + 0.5) / 24.0), sin(TAU * (k + 0.5) / 24.0))
			for sx in [-1.0, 1.0]:
				GareTapis._tri(st, Vector3(sx * 0.005, 0, 0) + a * (R - 0.013), Vector3(sx * 0.005, 0, 0) + b * (R - 0.013), (a + b).normalized() * (R + 0.008), Vector3(sx, 0, 0))
		var m: ArrayMesh = st.commit()
		m.surface_set_material(0, RemonteeKit.mat("acier_noir"))
		deja = _ranger("pignon", m)
	return deja
