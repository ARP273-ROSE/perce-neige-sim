extends Node3D
## Banderole « FERMÉ » tendue en travers de l'entrée d'une remontée fermée (retour d'essai du 30/12/2026 : « tu devrais
## mettre une banderole fermée devant l'entrée »). Montage des banderoles de file des photos d'utilisateur (référence
## seulement) : toile bordée de deux ourlets noirs, œillets, liens noirs, piquets rouges minces à poignée noire ; ici toile
## blanche, lettres rouges et disque de sens interdit. Cotes ESTIMÉES.
## Posée par rangement_station.gd (jamais construite tant que la remontée est ouverte), ôtée à la réouverture. Elle arrête
## le joueur qui vient du dehors ; celui qui est dedans ressort au travers : personne n'est enfermé.
## Repère : x en travers, +Z vers celui qui arrive, y = 0 au sol du milieu.

const ToileVent: GDScript = preload("res://scripts/toile_vent.gd")
const H_PIQUET: float = 1.45
const Y_BAS: float = 0.50
const H_TOILE: float = 0.50
const OURLET: float = 0.045
const PAS_PIQUET: float = 2.6            # m au plus entre deux piquets
const PORTEE: float = 160.0
## Gares de téléphérique bâties : devant la porte du bas, [x, z dans le repère de la ligne, largeur, sens du dehors en z]
## (cotes de outils/complements/batisseurs/gares_sancy.py).
const PORTES_BATIES: Dictionary = {"tph56_sancy": [10.3, -5.4, 3.0, -1.0], "tph30_sancy_1": [8.4, -0.3, 2.8, -1.0]}
const R_SUIVI: float = 25.0              # m : au-delà, la barrière ne suit pas le joueur
const T_INSISTE: float = 1.0             # s poussé contre la toile avant la pique — ESTIMÉ

var largeur: float = 3.0
var insiste: Callable = Callable()       # appelé quand le joueur pousse contre la toile
var _forme: CollisionShape3D = null
var _joueur: Node3D = null
var _t_pousse: float = 0.0


static func texte() -> String:
	return "CLOSED" if "--langue=en" in OS.get_cmdline_user_args() else "FERMÉ"


## (les va-et-vient et les funiculaires n'ont pas de zones de gare)
static func construite(lg: LigneRemontee) -> bool:
	return lg.pret and (lg._zones.size() > 1 or lg.vaetvient() or lg is Funival)


## Là où l'on embarque, en z dans le repère de la ligne : de là jusqu'à la banderole, on est « dans la file ».
static func quai(lg: LigneRemontee, aval: bool) -> float:
	if lg is Telepherique:
		return Telepherique.D_QUAI if aval else -lg.longueur_h() - Telepherique.D_QUAI
	return lg.point_embarquement(aval).z


## Entrée de la remontée du côté `aval`, dans son repère : [milieu (y nul), largeur, sens du dehors en z,
## direction du dehors si elle n'est pas dans l'axe] ; [] : pas d'entrée connue.
static func entree(lg: LigneRemontee, aval: bool) -> Array:
	if not construite(lg):
		return []                                # (ligne lointaine, pas encore construite)
	var s: float = 1.0 if aval else -1.0
	var L: float = lg.longueur_h()
	if lg.teleski():
		if not aval:
			return []
		var e: Array = TeleskiGare.entree_file(lg)      # (d'un filet à l'autre ; gare tournée des lignes coudées)
		return [e[0], float(e[1]) + 0.2, 1.0, (lg.vers_ligne_aval(Vector3(0, 0, 1)) - lg.vers_ligne_aval(Vector3.ZERO)) * Vector3(1, 0, 1)]
	var xq: float = lg._x_brin(aval)
	var cote: float = signf(xq) if xq != 0.0 else 1.0
	if lg is Funival:
		return _entree_funiculaire(lg, aval)
	if lg.vaetvient():
		if PORTES_BATIES.has(String(lg.name)):
			var pb: Array = PORTES_BATIES[String(lg.name)]
			return [Vector3(pb[0], 0.0, pb[1]), pb[2], pb[3]] if aval else []
		# (au fond du quai, derrière la cabine : toute la bande où l'on attend)
		var zq: float = float(lg.get("D_QUAI")) + 4.6
		return [Vector3(xq + cote * 2.0, 0.0, zq if aval else -L - zq), 3.0, s]
	if lg.famille.begins_with("cabine"):
		if lg.lien(aval) != null:
			return []                            # (gare intermédiaire : on y entre par les bouts de la chaîne)
		var pied: Vector3 = GareSocle.acces(lg) if aval else Vector3.INF
		if pied != Vector3.INF:
			return [Vector3(pied.x, 0.0, pied.z), 4.0, 1.0]
		var c: Dictionary = GareFunitel.cotes(lg, aval)
		var zf: float = maxf(float(c["zf"]), float(c["zs"])) + 1.0
		var w: float = float(c["W"])
		return [Vector3(cote * w * 0.5, 0.0, zf if aval else -L - zf), w, s]
	if not lg.embarquement_ouvert(aval):
		return []
	# (télésiège : juste devant le portique d'information, 3 m derrière les portillons)
	var p: Vector3 = lg.position_portillons(aval)
	return [Vector3(p.x, 0.0, p.z + s * 4.0), 0.50 * lg.places_vehicule() + 2.4, s]


## Funiculaires : au pied de l'escalier du quai (air libre) ou devant la galerie (souterrain), en bas. Ailleurs, la gare est un
## bâtiment où l'on marche librement : pas de banderole.
static func _entree_funiculaire(lg: LigneRemontee, aval: bool) -> Array:
	if not aval:
		return []
	var p: Vector3
	var d: Vector3
	if lg is FuniSouterrain and not (lg as FuniSouterrain)._gal.is_empty():
		var gl: Array = (lg as FuniSouterrain)._gal[0]
		d = gl[1]
		p = (gl[0] as Vector3) + d * (float(gl[2]) + 1.5)
	elif lg is FuniAirLibre and not (lg as FuniAirLibre).gares.is_empty() and ((lg as FuniAirLibre).gares[0] as Dictionary).has("sortie"):
		var pts: Array = (lg as FuniAirLibre).gares[0]["sortie"][1]
		if pts.size() < 2:
			return []
		if lg is FuniHistorique:
			# (perron : une seule volée de marches sur toute la largeur du porche, entre les deux escaliers des quais)
			var g: Array = (lg as FuniAirLibre).gares[0]["sortie"].get(-1, [])
			if g.size() > 1:
				var a: Vector3 = g[-1]
				var b: Vector3 = pts[-1]
				var dir: Vector3 = b - (pts[-2] as Vector3)
				dir.y = 0.0
				var m: Vector3 = (a + b) * 0.5 + dir.normalized() * 0.8
				return [Vector3(m.x, 0.0, m.z), Vector2(a.x - b.x, a.z - b.z).length() + FuniHistorique.L_QUAI, 1.0, dir.normalized()]
		p = pts[-1]
		d = p - (pts[-2] as Vector3)
		p += Vector3(d.x, 0.0, d.z).normalized() * 0.8
	else:
		return []
	d.y = 0.0
	return [] if d.length() < 0.01 else [Vector3(p.x, 0.0, p.z), 3.0, 1.0, d.normalized()]


## La pose devant l'entrée de `lg` ; `sol` : hauteur du sol en (x, z), repère de la ligne.
func poser(lg: LigneRemontee, e: Array, sol: Callable) -> void:
	largeur = e[1]
	var m: Vector3 = e[0]
	m.y = float(sol.call(m.x, m.z))
	var dehors: Vector3 = e[3] if e.size() > 3 else Vector3(0.0, 0.0, e[2])
	global_transform = lg.global_transform * Transform3D(Basis(Vector3.UP, atan2(dehors.x, dehors.z)), m)
	var inv: Transform3D = lg.global_transform.affine_inverse() * global_transform
	var y := func(x: float) -> float:
		var q: Vector3 = inv * Vector3(x, 0.0, 0.0)
		return float(sol.call(q.x, q.z)) - m.y
	_dessiner(y)
	var corps: StaticBody3D = StaticBody3D.new()
	corps.collision_layer = CollisionsJeu.COUCHE_DECOR
	corps.collision_mask = 0
	_forme = CollisionShape3D.new()
	var b: BoxShape3D = BoxShape3D.new()
	b.size = Vector3(largeur, 1.6, 0.10)
	_forme.shape = b
	_forme.position.y = 0.8
	_forme.disabled = true
	corps.add_child(_forme)
	add_child(corps)
	set_physics_process(false)


func _dessiner(y: Callable) -> void:
	var g: Node3D = Node3D.new()
	add_child(g)
	var pieces: RefCounted = ToileVent.Pieces.new()      # (la toile suit le vent, piquets et liens non)
	var n: int = maxi(1, int(ceil(largeur / PAS_PIQUET - 0.01)))
	var pas: float = largeur / n
	for i in range(n + 1):
		var x: float = -largeur * 0.5 + pas * i
		var o: Vector3 = Vector3(x, y.call(x), 0.0)
		RemonteeKit.barre(g, o + Vector3(0, -0.35, 0), o + Vector3(0, H_PIQUET, 0), 0.012, "rouge_val", 6)
		RemonteeKit.barre(g, o + Vector3(0, H_PIQUET - 0.16, 0), o + Vector3(0, H_PIQUET + 0.02, 0), 0.021, "noir_mat", 8)
		for h in [Y_BAS + 0.03, Y_BAS + H_TOILE - 0.03]:
			RemonteeKit.barre(g, o + Vector3(-0.05, h, 0.0), o + Vector3(0.05, h, 0.0), 0.017, "noir_mat", 5)
		if i == n:
			break
		var t: Node3D = Node3D.new()
		_toile(t, x, x + pas, y)
		pieces.prendre(t, x, x + pas)
		t.free()
	for mi in g.find_children("*", "GeometryInstance3D", true, false):
		(mi as GeometryInstance3D).visibility_range_end = PORTEE
	MeshMerge.merge(g)
	g.add_child(pieces.noeud("Toile", ToileVent.matiere_pieces()))
	for mi in g.find_children("*", "GeometryInstance3D", true, false):
		(mi as GeometryInstance3D).visibility_range_end = PORTEE
		(mi as GeometryInstance3D).visibility_range_end_margin = 10.0


## Toile entre deux piquets : elle pend un peu au milieu ; lettres des deux côtés, disque de sens interdit à chaque bout.
func _toile(g: Node3D, xa: float, xb: float, y: Callable) -> void:
	var l: float = xb - xa
	var fleche: float = 0.02 * l
	var n: int = 10
	var bas := func(u: float) -> Vector3:
		return Vector3(lerpf(xa, xb, u), lerpf(y.call(xa), y.call(xb), u) + Y_BAS - fleche * 4.0 * u * (1.0 - u), 0.0)
	for i in range(n):
		var a: Vector3 = bas.call(float(i) / n)
		var b: Vector3 = bas.call(float(i + 1) / n)
		var d: Vector3 = b - a
		var t: Transform3D = Transform3D(Basis(Vector3.BACK, atan2(d.y, d.x)), (a + b) * 0.5)
		RemonteeKit.boite(g, Vector3(d.length() + 0.004, H_TOILE, 0.006), t.translated_local(Vector3(0, H_TOILE * 0.5, 0)), "blanc_plaque")
		for h in [OURLET * 0.5, H_TOILE - OURLET * 0.5]:
			RemonteeKit.boite(g, Vector3(d.length() + 0.004, OURLET, 0.010), t.translated_local(Vector3(0, h, 0)), "noir_mat")
	var mil: Vector3 = bas.call(0.5) + Vector3(0, H_TOILE * 0.5, 0)
	var penche: float = atan2(y.call(xb) - y.call(xa), l)
	var disque: float = 0.155
	for face in [1.0, -1.0]:
		var bs: Basis = Basis(Vector3.BACK, penche) * (Basis.IDENTITY if face > 0.0 else Basis(Vector3.UP, PI))
		var tx: MeshInstance3D = RemonteeKit.texte_fige(g, texte(), 96, 0.0040, Color(0.74, 0.07, 0.09), HORIZONTAL_ALIGNMENT_CENTER, true)
		var bb: AABB = tx.mesh.get_aabb()
		var k: float = minf(0.27 / maxf(bb.size.y, 0.01), (l - 1.0) / maxf(bb.size.x, 0.01))
		tx.transform = Transform3D(bs * Basis.from_scale(Vector3(k, k, 1.0)), mil + Vector3(0, 0, face * 0.009)).translated_local(-bb.get_center() * Vector3(1, 1, 0))
		for s in [-1.0, 1.0]:
			var c: Vector3 = bas.call(0.5 + s * (0.5 - 0.27 / l)) + Vector3(0, H_TOILE * 0.5, face * 0.006)
			RemonteeKit.cylindre(g, disque, disque, 0.004, Transform3D(Basis(Vector3.RIGHT, PI * 0.5), c), "rouge_val", 24)
			RemonteeKit.boite(g, Vector3(disque * 1.35, disque * 0.36, 0.004), Transform3D(Basis.IDENTITY, c + Vector3(0, 0, face * 0.003)), "blanc_plaque")


## Sens de la barrière, relevé quatre fois par seconde : elle ne vit que près du joueur.
func suivre(joueur: Node3D) -> void:
	_joueur = joueur
	var pres: bool = joueur != null and joueur.global_position.distance_squared_to(global_position) < R_SUIVI * R_SUIVI
	if pres != is_physics_processing():
		set_physics_process(pres)
		_forme.disabled = true
		_t_pousse = 0.0


## Du côté de la gare (en deçà de la toile, dans le prolongement de l'entrée) ?
func dedans(p: Vector3) -> bool:
	var q: Vector3 = to_local(p)
	return q.z < 0.0 and absf(q.x) < largeur * 0.5 + 1.5 and absf(q.y) < 4.0


func barre_depuis(dehors: bool) -> bool:
	return _barre(0.6 if dehors else -0.6)


static func _barre(z: float) -> bool:
	return z > 0.05


func _physics_process(delta: float) -> void:
	if _joueur == null or not is_instance_valid(_joueur):
		return
	var q: Vector3 = to_local(_joueur.global_position)
	var ferme: bool = _barre(q.z)
	if _forme.disabled == ferme:
		_forme.disabled = not ferme
	# (il pousse contre la toile : arrêté dessus depuis un moment)
	if ferme and q.z < 0.75 and absf(q.x) < largeur * 0.5 + 0.3 and absf(q.y) < 2.0:
		_t_pousse += delta
		if _t_pousse > T_INSISTE:
			_t_pousse = -20.0
			if insiste.is_valid():
				insiste.call()
	elif _t_pousse > 0.0:
		_t_pousse = 0.0
