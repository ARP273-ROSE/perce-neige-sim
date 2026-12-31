extends RefCounted
## Gare d'une télécabine moderne (cabines CabineModerne), d'après photographies (21/12/2026) : quai de caoutchouc
## alvéolé au niveau du seuil des cabines, bord en cornière galvanisée (pas de nez jaune), fosse de béton dessous où
## passent les caisses, poutre de guidage noire sur potelets galvanisés, et, sous la gare, les deux paires de rampes
## qui manœuvrent le galet du levier des portes : à l'arrivée elles l'ouvrent, au départ elles le referment ; entre les
## deux, le levier tient seul (ressort). Les portes gardent la loi de LigneRemontee._placer.
##
## La fosse est au niveau du sol de la gare : câble et quai sont relevés de RELEVE, et le quai redescend au sol par un
## plan incliné tout le long de son bord extérieur (à pied comme à skis).

const Cab: GDScript = preload("res://scripts/cabine_moderne.gd")

## Quai au-dessus du fond de la fosse (m) : 0,60, cote donnée par l'utilisateur le 24/12/2026 (« un quai à 60 cm de
## haut ») — d'abord 0,45, ESTIMÉ sur photos.
const H_QUAI: float = 0.60
## Dessus de la dalle de la fosse au-dessus du sol de la gare : 6 cm, flanc fermé (à 2 cm du relief nivelé, les deux
## surfaces se disputaient l'affichage sur 30 à 90 m² par gare, vues de loin — banc_sols_gares, 25/12/2026).
const Y_DALLE: float = 0.06
const Y_QUAI_AVANT: float = 0.15             # quai des autres télécabines (LigneRemontee._quais_cabine)
const RELEVE: float = H_QUAI + Y_DALLE - Y_QUAI_AVANT

## Écarts au chemin des cabines, vers le dehors (m).
const E_BORD: float = LigneRemontee.QUAI_DEMI_CABINE + LigneRemontee.QUAI_JEU + 0.03      # (les coins du seuil balaient l'arc)
const E_PLAT: float = E_BORD + 1.70
const H_GARDE: float = 2.7                   # barrière invisible au-dessus du quai : plus haut que SkieurJoueur.HISSER_MAX
const L_PLAN: float = 1.80                   # plan incliné le long des brins ; le double derrière la poulie
## Poutre de guidage, du côté intérieur : face vers la cabine, largeur, hauteur, dessus sous le niveau du quai.
const GUIDE_E: float = 1.22
const GUIDE_L: float = 0.14
const GUIDE_H: float = 0.17
const GUIDE_DY: float = 0.03

## Rampes : jeu total autour du galet, prolongement évasé à chaque bout.
const JEU_GALET: float = 0.006
const L_EVASE: float = 0.35
const EVASE: float = 0.06
const E_RAMPE: float = 0.035


static func ligne(l: LigneRemontee) -> bool:
	return Cab.ligne(l)


## Quai relevé à 0,60 m au-dessus d'une fosse : toutes les télécabines débrayables (demande d'utilisateur du 24/12/2026 :
## « tous les quais des 3S et TCD à 60 cm »), cabine moderne ou non ; les rampes de portes et le modèle de cabine
## restent ceux de `ligne`. Restent au quai bas : petites cabines anciennes (œufs), lignes pulsées ou à pinces fixes.
## Cabines de 6 places et moins laissées sur quai bas : au banc (25/12/2026, Mont Chéry, Plan Maison), le piéton qui longe
## le quai y passe le bord entre deux cabines.
const PLACES_QUAI_BAS: int = 6


static func quai_releve(l: LigneRemontee) -> bool:
	if Cab.ligne(l):
		return true
	return l.famille.begins_with("cabine") and not l.fixe() and not l.pulsee() \
		and l.famille not in ["cabine_3s", "cabine_tph", "cabine_funitel", "cabine_funi", "cabine_ancienne"] \
		and not (String(l.name) in VehiculeRemontee.OEUF_LIGNES) and l.places_vehicule() > PLACES_QUAI_BAS


static func y_quai() -> float:
	return H_QUAI + Y_DALLE


## Écart d'un point (repère de la ligne) au chemin des cabines de la gare, vers le dehors ; part « derrière la poulie »
## (0 le long des brins, 1 dans l'axe).
static func ecart(l: LigneRemontee, aval: bool, p: Vector3) -> Vector2:
	var zc: float = l.l_gare if aval else -l.longueur_h() - l.l_gare
	var dz: float = (p.z - zc) * (1.0 if aval else -1.0)
	if dz <= 0.0:
		return Vector2(absf(p.x) - l.voie * 0.5, 0.0)
	var r: float = Vector2(p.x, dz).length()
	return Vector2(r - l.voie * 0.5, dz / maxf(r, 0.01))


## Le point est-il au droit du quai (dans le sens de la voie) ?
static func au_droit(l: LigneRemontee, aval: bool, p: Vector3) -> bool:
	var z0: float = (l._point_cable(l.s_gare(aval, LigneRemontee.L_FREIN - 1.0))[0] as Vector3).z
	return p.z > z0 if aval else p.z < z0


static func _long_plan(derriere: float) -> float:
	return L_PLAN * (1.0 + derriere * derriere)


## Hauteur du quai au-dessus du sol de la gare en un point (repère de la ligne) ; côté cabines du bord : le plancher.
static func hauteur(l: LigneRemontee, aval: bool, p: Vector3) -> float:
	if l.trainage != null:
		return l.trainage.hauteur_quai(aval, p)
	if not au_droit(l, aval, p):
		return 0.0
	var e: Vector2 = ecart(l, aval, p)
	return y_quai() * clampf(1.0 - (e.x - E_PLAT) / _long_plan(e.y), 0.0, 1.0)


## La même pour un point du monde.
static func haut_monde(l: LigneRemontee, aval: bool, p: Vector3) -> float:
	return hauteur(l, aval, l.global_transform.affine_inverse() * p)


static var _quai: StandardMaterial3D = null
static var _verrou: Mutex = Mutex.new()


## Caoutchouc alvéolé : trous ronds de 2,5 cm au pas de 5 cm, le dessus grisé par l'usure et le givre (sans quoi, à
## l'ombre de la gare, le quai n'était qu'un aplat noir).
static func mat_quai() -> StandardMaterial3D:
	_verrou.lock()
	var deja: StandardMaterial3D = _quai
	_verrou.unlock()
	return deja if deja != null else FilPrincipal.demander(_quai_neuf)


static func _quai_neuf() -> StandardMaterial3D:
	var base: StandardMaterial3D = RemonteeKit.mat("caoutchouc_pastilles")
	_verrou.lock()
	if _quai == null:
		var n: int = 32
		var im: Image = Image.create(n, n, false, Image.FORMAT_RGB8)
		for y in range(n):
			for x in range(n):
				var r: float = Vector2((x + 0.5) / n - 0.5, (y + 0.5) / n - 0.5).length()
				var v: float = 0.06 if r < 0.25 else (0.30 if r < 0.31 else 0.21)
				im.set_pixel(x, y, Color(v, v, v))
		im.generate_mipmaps()
		_quai = base.duplicate()
		_quai.albedo_texture = ImageTexture.create_from_image(im)
	var m: StandardMaterial3D = _quai
	_verrou.unlock()
	return m


# --- quai, fosse, guides ------------------------------------------------------------------------------------------

static func quais(l: LigneRemontee, g: Node3D, aval: bool) -> void:
	var s0: float = l.s_gare(aval, 0.0)
	var lz: float = l.longueur_zone(aval)
	var x0: float = LigneRemontee.L_FREIN - 1.0
	var n: int = maxi(int(ceil((lz - 2.0 * x0) / 0.3)), 2)
	var pl: Cab.Pile = Cab.Pile.new()
	var faces: Array = []
	var mur: Array = []
	var mur_pied: Array = []
	var bouts: Array = []
	var yq: float = y_quai()
	var enterree: bool = not LigneRemontee.GareEnterree.fiche(l, aval).is_empty()      # (fosse à l'abri, au béton sombre : photos)
	var prec: Array = []
	var prec_g: Array = []
	var cumul: float = 0.0
	var dernier: float = -10.0
	for i in range(n + 1):
		var x: float = lerpf(x0, lz - x0, float(i) / n)
		var c: Vector3 = l._point_cable(s0 + x)[0]
		var o: Vector3 = l._dehors(s0 + x)
		var pt: Callable = func(e: float, y: float) -> Vector3: return Vector3(c.x + o.x * e, y, c.z + o.z * e)
		var e_sol: float = E_PLAT + _long_plan(ecart(l, aval, Vector3(c.x + o.x, 0, c.z + o.z)).y)
		# section : bord de béton, cornière galvanisée, caoutchouc, plan incliné ; dalle de la fosse vers le dedans
		var sec: Array = [pt.call(E_BORD, 0.0), pt.call(E_BORD, yq - 0.05), pt.call(E_BORD, yq), pt.call(E_BORD + 0.04, yq), pt.call(E_PLAT, yq), pt.call(e_sol, 0.0),
			pt.call(E_BORD, Y_DALLE), pt.call(-l.voie * 0.5, Y_DALLE)]
		# (pied dessiné du plan incliné : prolongé de 12 cm sous le sol, à sa pente ; arrêté au sol, il rasait la neige)
		sec.append(pt.call(e_sol + (e_sol - E_PLAT) * 0.12 / yq, -0.12))
		# guide : évasé vers le dedans à l'entrée et à la sortie
		var ev: float = 0.25 * pow(clampf(1.0 - minf(x - x0, lz - x0 - x) / 1.5, 0.0, 1.0), 2.0)
		var yg: float = yq - GUIDE_DY
		var gd: Array = [pt.call(-GUIDE_E - ev, yg), pt.call(-GUIDE_E - ev - GUIDE_L, yg), pt.call(-GUIDE_E - ev - GUIDE_L, yg - GUIDE_H), pt.call(-GUIDE_E - ev, yg - GUIDE_H)]
		mur.append(pt.call(E_BORD, 0.0))
		mur_pied.append(pt.call(e_sol, 0.0))
		if not prec.is_empty():
			var bandes: Array = [[0, "beton", -o], [1, "galva_pylone", -o], [2, "galva_pylone", Vector3.UP], [3, "caoutchouc_pastilles", Vector3.UP],
				[4, "caoutchouc_pastilles", Vector3.UP], [6, "beton_use" if enterree else "beton", Vector3.UP]]
			for b in bandes:
				var k: int = b[0]
				var k3: int = 8 if k == 4 else k + 1
				pl.quad(b[1], prec[k], prec[k3], sec[k3], sec[k], b[2])
				if k != 1 and k != 2:
					faces.append_array([prec[k], prec[k + 1], sec[k + 1], prec[k], sec[k + 1], sec[k]])
			faces.append_array([prec[1], prec[2], sec[2], prec[1], sec[2], sec[1], prec[2], prec[3], sec[3], prec[2], sec[3], sec[2]])
			pl.profile("noir_mat", [prec_g, gd])
			for k in range(4):
				var k2: int = (k + 1) % 4
				faces.append_array([prec_g[k], prec_g[k2], gd[k2], prec_g[k], gd[k2], gd[k]])
			cumul += (gd[0] as Vector3).distance_to(prec_g[0])
		if i == 0 or i == n:
			# bouts du quai et de la poutre
			var tg: Vector3 = Vector3(o.z, 0, -o.x)
			var q: Vector3 = l._point_cable(s0 + x + (0.5 if i == 0 else -0.5))[0]
			tg *= -1.0 if tg.dot(q - c) > 0.0 else 1.0
			pl.quad("beton", sec[0], sec[2], sec[4], pt.call(E_PLAT, 0.0), tg)
			# (flanc de la dalle de la fosse, du bord du quai à l'axe de la boucle, jusque sous le sol)
			pl.quad("beton", sec[6], sec[7], (sec[7] as Vector3) - Vector3(0, Y_DALLE + 0.25, 0), (sec[6] as Vector3) - Vector3(0, Y_DALLE + 0.25, 0), tg)
			pl.tri("beton", [pt.call(E_PLAT, 0.0), sec[4], sec[5]], [tg, tg, tg])
			faces.append_array([sec[0], sec[2], sec[4], sec[0], sec[4], pt.call(E_PLAT, 0.0), pt.call(E_PLAT, 0.0), sec[4], sec[5]])
			pl.quad("noir_mat", gd[0], gd[1], gd[2], gd[3], tg)
			# garde-corps en bout de quai : on ne contourne pas le bord pour descendre dans la fosse
			var ens: Array = [E_BORD + 0.04, E_PLAT, e_sol - 0.25]
			var haut: Array = ens.map(func(e: float) -> Vector3: return pt.call(e, yq * clampf((e_sol - e) / (e_sol - E_PLAT), 0.0, 1.0)))
			for k in range(3):
				pl.barre("galva_pylone", haut[k], (haut[k] as Vector3) + Vector3(0, 1.1, 0), 0.05, 0.05, tg)
				for h in ([0.55, 1.1] if k < 2 else []):
					pl.barre("galva_pylone", (haut[k] as Vector3) + Vector3(0, h, 0), (haut[k + 1] as Vector3) + Vector3(0, h, 0), 0.04, 0.04)
			bouts.append([pt.call(E_BORD, 0.0), pt.call(e_sol - 0.25, 0.0)])
		# potelets galvanisés sur platine boulonnée, tous les 1,6 m
		if cumul - dernier >= 1.6 or i == n:
			dernier = cumul
			var pd: Vector3 = pt.call(-GUIDE_E - ev - GUIDE_L * 0.5, 0.0)
			var bs: Basis = Basis(Vector3.UP, atan2(o.x, o.z))
			pl.boite("galva_pylone", Vector3(0.06, yg - GUIDE_H - Y_DALLE, 0.08), Vector3(pd.x, (yg - GUIDE_H + Y_DALLE) * 0.5, pd.z), bs)
			pl.boite("galva_pylone", Vector3(0.16, 0.012, 0.16), Vector3(pd.x, Y_DALLE + 0.006, pd.z), bs)
		prec = sec
		prec_g = gd
	if not LigneRemontee.GareEnterree.fiche(l, aval).is_empty():
		# (les véhicules rangés traversent le quai : coupé au passage de leur rail, refermé par des trappes)
		var fentes: Array = LigneRemontee.GareEnterree.fentes(l, aval)
		var couv: Cab.Pile = Cab.Pile.new()               # (ce qui est coupé, rendu tel quel quand les trappes sont fermées)
		var bouchon: Array = [[]]
		LigneRemontee.GareEnterree.retrancher(faces, fentes, Y_DALLE + 0.02, [], bouchon)
		for m in pl.s:
			var ote: Array = [[], [], []]
			LigneRemontee.GareEnterree.retrancher(pl.s[m][0], fentes, Y_DALLE + 0.02, [pl.s[m][1], pl.s[m][2]], ote)
			if not (ote[0] as Array).is_empty():
				couv.s[m] = ote
		var mc: MeshInstance3D = MeshInstance3D.new()
		mc.name = "QuaiFerme"
		mc.mesh = couv.maillage(func(m: String) -> Material: return mat_quai() if m == "caoutchouc_pastilles" else Cab.matiere(m))
		mc.set_meta(MeshMerge.SANS_FUSION, true)
		g.add_child(mc)
		var cc: StaticBody3D = _corps("CollisionsQuaiFerme", PackedVector3Array(bouchon[0]))
		g.add_child(cc)
		l.set_meta("quai_ferme_%s" % aval, [mc, cc])
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.name = "QuaiModerne"
	mi.mesh = pl.maillage(func(m: String) -> Material: return mat_quai() if m == "caoutchouc_pastilles" else Cab.matiere(m))
	g.add_child(mi)
	var corps: StaticBody3D = _corps("CollisionsQuai", PackedVector3Array(faces))
	g.add_child(corps)
	# garde du bord : on ne passe du quai à la fosse que par une cabine aux portes ouvertes
	# (boîtes : une nappe de triangles vue de dos n'arrêtait pas le joueur à ski, SkieurJoueur._mur_devant)
	var segs: Array = []
	for i in range(0, n, 4):
		segs.append([mur[i], mur[mini(i + 4, n)], l._dehors(s0 + lerpf(x0, lz - x0, (i + mini(i + 4, n)) * 0.5 / n))])
	for bt in bouts:
		_mur(corps, bt[0], bt[1], 0.0, yq + H_GARDE)
	var garde: Garde = Garde.new()
	garde.name = "GardeFosse"
	garde.lg = l
	garde.aval = aval
	garde.corps = StaticBody3D.new()
	garde.corps.name = "Mur"
	garde.corps.collision_layer = CollisionsJeu.COUCHE_DECOR
	garde.corps.collision_mask = 0
	for sg in segs:
		_mur(garde.corps, sg[0], sg[1], yq - 0.02, yq + H_GARDE, 0.6, sg[2] * -0.26)
	garde.add_child(garde.corps)
	garde.pied = StaticBody3D.new()
	garde.pied.name = "Pied"
	garde.pied.collision_layer = 0
	garde.pied.collision_mask = 0
	for i in range(0, n, 4):
		_mur(garde.pied, mur_pied[i], mur_pied[mini(i + 4, n)], -0.3, 1.5)
	garde.add_child(garde.pied)
	g.add_child(garde)


## Boîte dressée de `a` à `b` entre les hauteurs y0 et y1, de 8 cm d'épaisseur, ou de `ep` décalée de `dec`. (Bord du
## quai : 60 cm vers la fosse, même face côté quai ; pris entre une cabine qui avance et une paroi de 8 cm, le joueur
## pouvait être repoussé du mauvais côté.)
static func _mur(corps: StaticBody3D, a: Vector3, b: Vector3, y0: float, y1: float, ep: float = 0.08, dec: Vector3 = Vector3.ZERO) -> void:
	var cs: CollisionShape3D = CollisionShape3D.new()
	var bx: BoxShape3D = BoxShape3D.new()
	bx.size = Vector3(ep, y1 - y0, a.distance_to(b) + 0.05)
	cs.shape = bx
	cs.transform = Transform3D(Basis(Vector3.UP, atan2(b.x - a.x, b.z - a.z)), (a + b) * 0.5 + dec + Vector3(0, (y0 + y1) * 0.5, 0))
	corps.add_child(cs)


static func _corps(nom: String, f: PackedVector3Array) -> StaticBody3D:
	var corps: StaticBody3D = StaticBody3D.new()
	corps.name = nom
	corps.collision_layer = CollisionsJeu.COUCHE_DECOR
	corps.collision_mask = 0
	var cs: CollisionShape3D = CollisionShape3D.new()
	var cc: ConcavePolygonShape3D = ConcavePolygonShape3D.new()
	cc.set_faces(f)
	cc.backface_collision = true
	cs.shape = cc
	corps.add_child(cs)
	return corps


## Bord du quai : barrière invisible pour le joueur, à pied comme à ski. Elle ne se lève que devant une porte ouverte,
## s'il est tourné vers elle et ne file pas le long du quai, et retombe dès que la cabine est passée. En dernier recours,
## tombé dans la fosse, il est reposé sur le quai.
## On n'est pas à skis sur ce quai : qui arrive lentement au pied du plan incliné est déchaussé et garde ses skis à la
## main pour la cabine (méta « skis_main », lue par RemonteesDomaine._asseoir_cabine) ; qui arrive vite est arrêté là.
class Garde extends Node3D:
	const PORTEE: float = 45.0
	const DEVANT: float = 0.7                # devant le pied du plan incliné (m)
	const V_DECHAUSSE: float = 2.0           # m/s
	const DEMI_PORTE: float = 0.55
	const V_LONG: float = 0.9                # vitesse le long du quai, par rapport à la cabine (m/s)
	const FACE: float = 0.6                  # cosinus de l'angle entre son regard et la porte
	var lg: LigneRemontee = null
	var aval: bool = true
	var corps: StaticBody3D = null
	var pied: StaticBody3D = null            # au pied du plan incliné, pour qui est à skis
	var ferme: bool = true
	var reposes: int = 0                     # (banc : fois où il a fallu le reposer sur le quai)
	var retenus: int = 0                     # (banc : fois où il a franchi le bord fermé et y a été ramené)
	var _sur: Vector3 = Vector3.INF          # dernière place sur le quai, bord fermé (repère de la ligne)
	var _t: float = 0.0
	var _t_fosse: float = 0.0

	func _ready() -> void:
		process_priority = 110                 # après SkieurJoueur (100)

	func _process(d: float) -> void:
		_t -= d
		if _t < 0.0:
			_t = 2.0
			Cab.maj_temps(Meteo.flocons(), Meteo.temperature_a(lg.global_position.y) if is_instance_valid(lg) else 0.0)
		var rd: RemonteesDomaine = lg.get_parent() as RemonteesDomaine if is_instance_valid(lg) else null
		if rd == null or rd.skieur == null or not is_instance_valid(rd.skieur) or not lg.pret:
			return
		var sk: SkieurJoueur = rd.skieur
		var p: Vector3 = lg.global_transform.affine_inverse() * sk.global_position
		p.y -= lg.terrain(0.0 if aval else lg.longueur_h())
		var zc: float = lg.l_gare if aval else -lg.longueur_h() - lg.l_gare
		if absf(p.z - zc) > PORTEE or absf(p.x) > PORTEE:
			return
		var gare: GDScript = LigneRemontee.GareTcdModerne
		var e: float = gare.ecart(lg, aval, p).x
		# (bord fermé une image plus tôt et le voilà de l'autre côté, d'un pas : ramené où il était)
		if ferme and _sur != Vector3.INF and sk.actif and not sk.embarque and e < E_BORD and gare.au_droit(lg, aval, p) \
				and Vector2(p.x - _sur.x, p.z - _sur.z).length() < 1.0:
			sk.global_position = lg.global_transform * _sur
			sk.velocity = Vector3.ZERO
			retenus += 1
			return
		_sur = lg.global_transform.affine_inverse() * sk.global_position if e >= E_BORD and p.y > H_QUAI - 0.25 and p.y < H_QUAI + 0.2 and not sk.embarque else Vector3.INF
		if not sk.embarque and p.y > -0.6 and p.y < 3.0 and gare.au_droit(lg, aval, p) and e < gare.e_pied(lg, aval, p):
			sk.quai_garde = Engine.get_process_frames()
		var a_skis: bool = sk.chausse and not sk.embarque and p.y > -0.6 and gare.au_droit(lg, aval, p)
		if sk.chausse and sk.has_meta("skis_main"):
			sk.remove_meta("skis_main")
		if a_skis and e >= E_BORD and e < gare.e_pied(lg, aval, p) + DEVANT:
			var vers: Vector3 = lg.global_transform.basis * (gare.sur_quai(lg, aval, p) - Vector3(p.x, 0.0, p.z))
			vers.y = 0.0
			var face: bool = Vector3(-sin(sk._cap), 0.0, -cos(sk._cap)).dot(vers.normalized()) > 0.4
			if e < gare.e_pied(lg, aval, p) or (face and Vector2(sk.velocity.x, sk.velocity.z).length() < V_DECHAUSSE):
				sk.basculer_ski()
				sk.set_meta("skis_main", true)
				a_skis = false
				rd.message.emit("Skis à la main : le quai se fait à pied")
		pied.collision_layer = CollisionsJeu.COUCHE_DECOR if a_skis else 0
		var voulu: bool = e >= E_BORD and p.y > H_QUAI - 0.25 and (sk.chausse or not va_a_la_porte(p, sk))
		if voulu != ferme:
			ferme = voulu
			corps.collision_layer = CollisionsJeu.COUCHE_DECOR if ferme else 0
		# dans la fosse
		if sk.actif and not sk.embarque and e < E_BORD and gare.au_droit(lg, aval, p) and p.y > -0.5 and p.y < H_QUAI - 0.2:
			_t_fosse += d
			if _t_fosse > 0.4:
				_t_fosse = 0.0
				reposes += 1
				var q: Vector3 = lg.global_transform * gare.sur_quai(lg, aval, p)
				sk.activer(q, sk.cam_yaw)
				sk.dernier_sol = q
		else:
			_t_fosse = 0.0

	## Une cabine aux portes ouvertes se trouve au droit de `p` (repère de la ligne).
	func devant_une_porte(p: Vector3) -> bool:
		for i in range(lg.nombre_vehicules()):
			var s: float = float(lg._vehicules[i][1])
			if String(lg.zone(s)[0]) != ("gare_aval" if aval else "gare_amont"):
				continue
			var v: VehiculeRemontee = lg.vehicule(i)
			if v == null or v._etat_anim[3] < 0.7:
				continue
			var loc: Vector3 = v.transform.affine_inverse() * Vector3(p.x, v.position.y, p.z)
			if absf(loc.z) <= DEMI_PORTE + 0.15 and absf(loc.x) < 2.6:
				return true
		return false

	func va_a_la_porte(p: Vector3, sk: SkieurJoueur) -> bool:
		for i in range(lg.nombre_vehicules()):
			var s: float = float(lg._vehicules[i][1])
			if String(lg.zone(s)[0]) != ("gare_aval" if aval else "gare_amont"):
				continue
			var v: VehiculeRemontee = lg.vehicule(i)
			var q: Vector3 = lg._point_cable(s)[0]
			if v._etat_anim[3] < 0.7 or Vector2(q.x - p.x, q.z - p.z).length() > 2.6:
				continue
			var loc: Vector3 = v.transform.affine_inverse() * Vector3(p.x, v.position.y, p.z)
			if absf(loc.z) > DEMI_PORTE:
				continue
			var inv: Basis = v.global_transform.basis.inverse()
			var regard: Vector3 = inv * Vector3(-sin(sk._cap), 0.0, -cos(sk._cap))
			var vit: Vector3 = inv * Vector3(sk.velocity.x, 0.0, sk.velocity.z)
			if regard.x * -signf(loc.x) > FACE and absf(vit.z) < V_LONG:
				return true
		return false


## Écart du pied du plan incliné au chemin des cabines, au droit de `p`.
static func e_pied(l: LigneRemontee, aval: bool, p: Vector3) -> float:
	return E_PLAT + _long_plan(ecart(l, aval, p).y)


## Point du quai (repère de la ligne) au droit de `p`, à 0,7 m du bord ; `p.y` ignoré.
static func sur_quai(l: LigneRemontee, aval: bool, p: Vector3) -> Vector3:
	var zc: float = l.l_gare if aval else -l.longueur_h() - l.l_gare
	var dz: float = (p.z - zc) * (1.0 if aval else -1.0)
	var r: float = l.voie * 0.5 + E_BORD + 0.7
	var q: Vector3 = Vector3(r * (signf(p.x) if absf(p.x) > 0.01 else 1.0), 0.0, p.z)
	if dz > 0.0:
		var u: Vector2 = Vector2(p.x, dz).normalized() * r
		q = Vector3(u.x, 0.0, zc + u.y * (1.0 if aval else -1.0))
	q.y = l.terrain(0.0 if aval else l.longueur_h()) + y_quai() + 0.05
	return q


# --- rampes du levier des portes ----------------------------------------------------------------------------------

## Ouverture des portes à l'abscisse x de la zone (mêmes formules que LigneRemontee._placer).
static func ouverture(l: LigneRemontee, aval: bool, x: float) -> float:
	var nz: String = "gare_aval" if aval else "gare_amont"
	if l.arret_inter(nz):
		return clampf(minf(x - LigneRemontee.L_FREIN, l.fin_quai_arret() - x) / LigneRemontee.PORTES_ARRET, 0.0, 1.0)
	return clampf((minf(x, l.longueur_zone(aval) - x) - LigneRemontee.L_FREIN) / 2.0, 0.0, 1.0)


## Les deux passages de rampes d'une gare : [x où le galet entre, x où il sort].
static func passages(l: LigneRemontee, aval: bool) -> Array:
	var lf: float = LigneRemontee.L_FREIN
	if l.arret_inter("gare_aval" if aval else "gare_amont"):
		return [[lf, lf + LigneRemontee.PORTES_ARRET], [l.fin_quai_arret() - LigneRemontee.PORTES_ARRET, l.fin_quai_arret()]]
	var lz: float = l.longueur_zone(aval)
	return [[lf, lf + 2.0], [lz - lf - 2.0, lz - lf]]


## Centres du galet le long d'un passage (repère de la ligne) et courbes des deux rampes, au contact du galet à
## JEU_GALET près : {"galet", "bas" (dessus de la rampe basse), "haut" (dessous de la rampe haute), "dehors"}. Aux
## bouts, chacune s'écarte de EVASE pour cueillir le galet.
static func courbes(l: LigneRemontee, aval: bool, x0: float, x1: float, n: int = 28) -> Dictionary:
	var s0: float = l.s_gare(aval, 0.0)
	var ga: Array = []
	var xs: Array = []
	for i in range(n + 1):
		var x: float = lerpf(x0 - L_EVASE, x1 + L_EVASE, float(i) / n)
		xs.append(x)
		ga.append(CommandesGare._monde(l, s0, x, Cab.galet(ouverture(l, aval, x))))
	var bas: Array = []
	var haut: Array = []
	for i in range(n + 1):
		var t: Vector3 = ((ga[mini(i + 1, n)] as Vector3) - ga[maxi(i - 1, 0)]).normalized()
		var h: Vector3 = Vector3(-t.x * t.y, t.x * t.x + t.z * t.z, -t.z * t.y).normalized()       # normale, dans le plan vertical
		var ev: float = EVASE * pow(clampf(maxf(x0 - float(xs[i]), float(xs[i]) - x1) / L_EVASE, 0.0, 1.0), 2.0)
		var r: float = Cab.R_GALET + JEU_GALET * 0.5 + ev
		bas.append((ga[i] as Vector3) - h * r)
		haut.append((ga[i] as Vector3) + h * r)
	return {"galet": ga, "bas": bas, "haut": haut, "dehors": l._dehors(s0 + (x0 + x1) * 0.5)}


static func rampes(l: LigneRemontee) -> void:
	for aval in [true, false]:
		var y0: float = l.terrain(0.0 if aval else l.longueur_h())
		var y_toit: float = y0 + l.H_CABLE_GARE + LigneRemontee.Y_CAPOT
		var pl: Cab.Pile = Cab.Pile.new()
		for ps in passages(l, aval):
			_paire_de_rampes(pl, courbes(l, aval, ps[0], ps[1], 12 if (OS.has_feature("web") or PerfManager.allege) else 28), y_toit)
		var nd: Node3D = Node3D.new()
		nd.name = "Commandes" + ("Aval" if aval else "Amont")
		var mi: MeshInstance3D = MeshInstance3D.new()
		mi.name = "Rampes"
		mi.mesh = pl.maillage(func(m: String) -> Material: return Cab.matiere(m))
		nd.add_child(mi)
		l._enfant(nd)


static func _paire_de_rampes(pl: Cab.Pile, c: Dictionary, y_toit: float) -> void:
	var bas: Array = c["bas"]
	var haut: Array = c["haut"]
	var o: Vector3 = c["dehors"]
	var n: int = bas.size() - 1
	var e: Vector3 = o * E_RAMPE * 0.5
	var y_lisse: float = -INF
	for p in haut:
		y_lisse = maxf(y_lisse, (p as Vector3).y)
	y_lisse += 0.17
	# rampe haute, fixe et ajourée : semelle au contact, lisse droite, montants et diagonales
	var an_h: Array = []
	var an_b: Array = []
	for i in range(n + 1):
		var u: float = float(i) / n
		var h: Vector3 = haut[i]
		var b: Vector3 = bas[i]
		an_h.append([h - e, h + e, h + e + Vector3(0, 0.035, 0), h - e + Vector3(0, 0.035, 0)])
		var ep: float = 0.03 + 0.07 * sin(PI * u)                # rampe basse : poutre ventrue
		an_b.append([b - e, b + e, b + e - Vector3(0, ep, 0), b - e - Vector3(0, ep, 0)])
	pl.profile("galva_pylone", an_h, true)
	pl.profile("galva_patine", an_b, true)
	var a: Vector3 = haut[0]
	var z: Vector3 = haut[n]
	var la: Vector3 = Vector3(a.x, y_lisse, a.z)
	var lz: Vector3 = Vector3(z.x, y_lisse, z.z)
	pl.barre("galva_pylone", la, lz, E_RAMPE, 0.045)
	for k in range(5):
		var i: int = k * n / 4
		var p: Vector3 = haut[i]
		pl.barre("galva_pylone", p + Vector3(0, 0.03, 0), Vector3(p.x, y_lisse, p.z), 0.02, 0.05, (z - a).normalized())
		if k < 4:
			var q: Vector3 = haut[(k + 1) * n / 4]
			var d0: Vector3 = p + Vector3(0, 0.03, 0) if k % 2 == 0 else Vector3(p.x, y_lisse, p.z)
			var d1: Vector3 = Vector3(q.x, y_lisse, q.z) if k % 2 == 0 else q + Vector3(0, 0.03, 0)
			pl.barre("galva_pylone", d0, d1, 0.012, 0.035)
	# suspension à la gare : trois consoles vers le dehors, puis des montants jusqu'au carénage
	var dv: Vector3 = o * 0.24
	for u in [0.06, 0.5, 0.94]:
		var p: Vector3 = la.lerp(lz, u)
		pl.barre("galva_pylone", p, p + dv, 0.05, 0.03)
		pl.barre("galva_pylone", p + dv, Vector3(p.x + dv.x, y_toit, p.z + dv.z), 0.05, 0.05, o)
	# rampe basse, articulée à son bout de départ sur un bras descendu de la lisse, tenue en charge par un vérin
	var dp: Vector3 = o * 0.055
	var art: Vector3 = (bas[0] as Vector3) - Vector3(0, 0.03, 0) + dp
	pl.barre("galva_pylone", Vector3(art.x, y_lisse, art.z), art, 0.02, 0.06, (z - a).normalized())
	pl.boite("acier", Vector3(0.05, 0.05, 0.05), art - dp * 0.5)
	var m: Vector3 = (bas[int(n * 0.68)] as Vector3) - Vector3(0, 0.07, 0) + dp
	var fx: Vector3 = la.lerp(lz, 0.96) + dp
	fx.y = m.y - 0.10
	pl.barre("galva_pylone", Vector3(fx.x, y_lisse, fx.z), fx, 0.02, 0.06, (z - a).normalized())
	pl.barre("peinture_gris", fx, fx.lerp(m, 0.58), 0.05, 0.05)
	pl.barre("acier", fx.lerp(m, 0.55), m, 0.022, 0.022)
