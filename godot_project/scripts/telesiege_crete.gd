extends RefCounted
## Télésiège à pinces fixes qui passe par-dessus une crête (réglage « crete » : distance du sommet depuis la gare aval,
## outils/cretes_remontees.py). Une seule boucle de câble : une vitesse, un arrêt. On embarque aux deux gares, chacune en
## bas de son versant ; au sommet, deux quais de sens opposés, un par brin, où TOUT LE MONDE descend ; le siège continue
## vide jusqu'à l'autre gare. Personne n'embarque au sommet.
##
##   brin « montée » (gare aval → gare amont) : chargé jusqu'au sommet, vide ensuite ;
##   brin « descente » (gare amont → gare aval) : la même chose depuis l'autre versant.
##
## Sommet d'après photos : un pylône ordinaire à chaque bord d'un replat, le câble à hauteur de quai entre les deux, un
## abri de bois à côté de la ligne. Replat, quais et portiques : cotes ESTIMÉES.
##
## Le joueur se lève au quai comme à toute arrivée ; s'il se retient (commande vers l'arrière), le portique placé après le
## quai arrête la ligne (panne « non_debarquement ») et il descend une fois le câble arrêté.

const RECUL_QUAI: float = 8.0                # m avant le sommet : on se lève
const PORTIQUE: float = 6.0                  # m après le quai : portique de non-débarquement
const DEMI_PLAT: float = 13.0                # m de replat de part et d'autre du sommet
const BORD_MAX: float = 20.0                 # m : pylône du bord du replat, au plus loin
const SURHAUTEUR: float = 0.17               # m : flèche du câble au quai, sous les sièges (31 m entre les deux pylônes)
const ANNONCE: float = 45.0                  # m avant le quai : annonce au joueur
const LEVE_GARDE_CORPS: float = 6.0          # m avant le quai
const SECOURS: float = 17.0                  # m après le quai : descente dans tous les cas (toujours sur le replat)
const RETENUE: float = 0.3                   # commande vers l'arrière au-delà de laquelle on reste assis

var lg: LigneRemontee = null
var _s_quai: Array = []                      # [brin montée, brin descente] : abscisse du quai sur la boucle
var _s_depart: Array = []                    # entrée de la gare de départ de chaque brin
var _annonce: bool = false
var _arrete: bool = false


func _init(ligne: LigneRemontee) -> void:
	lg = ligne


# --- tracé ----------------------------------------------------------------------------------------------------------

## Sommet et ses deux pylônes, avant la construction. `sol` : hauteur du relief sous l'axe à d (repère de la ligne).
static func preparer(l: LigneRemontee, d: float, sol: Callable) -> void:
	l.d_crete = d
	l._reglages_trace()          # (hauteur du câble au quai selon le siège : pas encore réglée à la pose de la ligne)
	var prof: Array = Array(l.profil)
	for dd in [-DEMI_PLAT, -RECUL_QUAI, 0.0, RECUL_QUAI, DEMI_PLAT]:
		if d + dd > 1.0 and d + dd < l.longueur_h() - 1.0:
			prof.append(Vector2(d + dd, sol.call(d + dd)))
	prof.sort_custom(func(a: Vector2, b: Vector2) -> bool: return a.x < b.x)
	l.profil = PackedVector2Array(prof)
	var y: float = l.terrain(d) + l.H_CABLE_GARE + SURHAUTEUR
	for sens in [-1.0, 1.0]:
		var mieux: Dictionary = {}
		for p in l.pylones:
			var e: float = (float(p["d"]) - d) * sens
			if e > RECUL_QUAI and e <= BORD_MAX and (mieux.is_empty() or e < (float(mieux["d"]) - d) * sens):
				mieux = p
		if mieux.is_empty():
			push_warning("[Crete] %s : pas de pylône au bord du sommet" % l.name)
			continue
		var h: float = y - l.terrain(float(mieux["d"]))
		mieux["croisement"] = true            # (tête figée par les bornes, comme à un croisement ; fût droit)
		mieux["h_min"] = h
		mieux["h_max"] = h


## Sommet en (x, z) d'une ligne des données ; sa gare amont pour les autres lignes.
static func point(D: Dictionary, a: Vector2, b: Vector2) -> Vector2:
	var r: Dictionary = (DonneesStation.table("REGLAGES") as Dictionary).get(String(D["cle"]), {})
	return a.lerp(b, clampf(float(r["crete"]) / maxf(float(D["profil"][-1][0]), 1.0), 0.0, 1.0)) if r.has("crete") else b


## Replat du sommet pour ReliefBuilder : [polygone, altitude]. `h` : hauteur du relief en (x, z).
static func replat(D: Dictionary, a: Vector2, b: Vector2, h: Callable) -> Array:
	var r: Dictionary = (DonneesStation.table("REGLAGES") as Dictionary).get(String(D["cle"]), {})
	if not r.has("crete"):
		return []
	var u: Vector2 = (b - a).normalized()
	var lat: Vector2 = Vector2(-u.y, u.x)
	var c: Vector2 = point(D, a, b)
	var hl: float = float(D["voie"]) * 0.5 + 8.0
	var y: float = -INF
	for t in range(-4, 5, 2):
		var q: Vector2 = c + u * float(t)
		y = maxf(y, h.call(q.x, q.y))
	return [PackedVector2Array([c - u * DEMI_PLAT - lat * hl, c - u * DEMI_PLAT + lat * hl, c + u * DEMI_PLAT + lat * hl, c + u * DEMI_PLAT - lat * hl]), y, c]


# --- qui est à bord -------------------------------------------------------------------------------------------------

func _reperes() -> void:
	if not _s_quai.is_empty() or lg._zones.size() < 2:
		return
	var z0: Array = lg._zones[0]
	var z1: Array = lg._zones[1]
	_s_quai = [_s_de(lg.d_crete - RECUL_QUAI, true), _s_de(lg.d_crete + RECUL_QUAI, false)]
	_s_depart = [float(z0[0]), float(z1[0])]


## Abscisse sur la boucle du point du brin à la distance d de la gare aval.
func _s_de(d: float, montee: bool) -> float:
	var a: float = float(lg._zones[0][1]) if montee else float(lg._zones[1][1])
	var b: float = float(lg._zones[1][0]) if montee else lg.longueur_boucle - 0.01
	for _k in range(40):
		var m: float = (a + b) * 0.5
		if (-(lg._point_cable(m)[0] as Vector3).z < d) == montee:
			a = m
		else:
			b = m
	return (a + b) * 0.5


## Distance le long du câble depuis le quai du sommet (m, < 0 : pas encore arrivé).
func avance(i: int, montee: bool) -> float:
	_reperes()
	if _s_quai.is_empty():
		return -INF
	var B: float = lg.longueur_boucle
	return fposmod(float(lg._vehicules[i][1]) - float(_s_quai[0 if montee else 1]) + B * 0.5, B) - B * 0.5


## Le siège i, sur ce brin, est-il entre sa gare de départ et le quai du sommet ?
func charge(i: int, montee: bool) -> bool:
	_reperes()
	if _s_quai.is_empty():
		return false
	var k: int = 0 if montee else 1
	var reste: float = fposmod(float(_s_quai[k]) - float(lg._vehicules[i][1]), lg.longueur_boucle)
	return reste > 0.0 and reste <= float(_s_quai[k]) - float(_s_depart[k])


func chargee_en(d: float, montee: bool) -> bool:
	return d < lg.d_crete - RECUL_QUAI if montee else d > lg.d_crete + RECUL_QUAI


## Part de chaque brin où l'on est assis.
func part(montee: bool) -> float:
	var L: float = maxf(lg.longueur_h(), 1.0)
	return clampf((lg.d_crete - RECUL_QUAI if montee else L - lg.d_crete - RECUL_QUAI) / L, 0.0, 1.0)


## Passagers du siège i : un tirage par départ, à l'une ou l'autre gare, avec l'affluence d'une montée.
func passagers(i: int, montee: bool) -> int:
	if not charge(i, montee):
		return 0
	var e: Array = lg._pax_veh.get(i, [])
	if e.is_empty() or bool(e[0]) != montee:
		var tour: int = _tour(e)
		e = [montee, tour, _tirer(i, tour, montee)]
		lg._pax_veh[i] = e
	return int(e[2])


## Les mêmes, avant leur départ, sans les tirer (file d'attente).
func prevus(i: int, montee: bool) -> int:
	var e: Array = lg._pax_veh.get(i, [])
	if not e.is_empty() and bool(e[0]) == montee:
		return int(e[2])
	return _tirer(i, _tour(e), montee)


func _tour(e: Array) -> int:
	return (int(e[1]) + 1) if not e.is_empty() else int(OccupationRemontees.heure() * 6.0)


func _tirer(i: int, tour: int, montee: bool) -> int:
	var n: int = lg.places_vehicule()
	return OccupationRemontees.pour_groupe(lg, n, OccupationRemontees._tirage(lg, n, i, tour, true, -1.0), montee)


## Dénivelé monté par les sièges chargés, les deux versants ajoutés (m) : puissance de la motrice, freinage.
func denivele() -> float:
	return 2.0 * lg.terrain(lg.d_crete) - lg.terrain(0.0) - lg.terrain(lg.longueur_h())


# --- dessin du sommet -----------------------------------------------------------------------------------------------

func _demi_siege() -> float:
	return 0.25 * lg.places_vehicule() + 0.10


## Abri du perchman : du côté du brin montée, passé son portique, hors de la trace de ceux qui descendent.
func place_abri() -> Vector3:
	return Vector3(signf(lg._x_brin(true)) * (lg.voie * 0.5 + 3.4), 0.0, -9.6)


func construire() -> void:
	var g: Node3D = Node3D.new()
	g.name = "GareSommet"
	g.position = Vector3(0, lg.terrain(lg.d_crete), -lg.d_crete)
	lg._enfant(g)
	for montee in [true, false]:
		_quai(g, montee)
		await lg._pause("sommet : quai")
	lg._chalet(g, place_abri(), signf(lg._x_brin(true)), 1.0)
	await lg._pause("sommet : abri")
	# séparation des deux quais : ruban à chevrons sur piquets, dans l'axe
	for k in range(9):
		var z: float = lerpf(-11.0, 11.0, k / 8.0)
		RemonteeKit.barre(g, Vector3(0, -0.3, z), Vector3(0, 1.15, z), 0.022, "mousse_rouge" if k % 2 == 0 else "jaune_securite", 6)
		if k < 8:
			for j in range(6):
				RemonteeKit.boite_en(g, Vector3(0.012, 0.22, 22.0 / 48.0), Vector3(0, 0.85, z + 22.0 / 8.0 * (j + 0.5) / 6.0), "blanc_plaque" if j % 2 == 0 else "mousse_rouge")
	MeshMerge.merge(g, [], "Gare")
	await lg._pause("sommet")


## Quai d'un brin (repère du sommet) : bande bleue où l'on se lève, plaque avant, portique de non-débarquement après.
func _quai(g: Node3D, montee: bool) -> void:
	var sens: float = -1.0 if montee else 1.0          # sens de marche en z
	var x: float = lg._x_brin(montee)
	var dx: float = signf(x)
	var w: float = 2.0 * _demi_siege()
	var zq: float = -sens * RECUL_QUAI
	RemonteeKit.boite_en(g, Vector3(w + 0.3, 0.03, 2.4), Vector3(x, 0.012, zq + sens * 0.4), "plaque_bleue")
	RemonteeKit.boite_en(g, Vector3(w + 0.3, 0.035, 0.14), Vector3(x, 0.014, zq - sens * 0.9), "rouge_val")
	# plaque neutre, face à ceux qui arrivent
	var xp: float = x + dx * (_demi_siege() + 1.05)
	for e in [[zq - sens * 3.4, 1.9], [zq + sens * (PORTIQUE - 0.6), 1.7]]:
		var zp: float = e[0]
		var yp: float = e[1]
		RemonteeKit.barre(g, Vector3(xp, -0.4, zp), Vector3(xp, yp + 0.35, zp), 0.04, "galva", 8)
		RemonteeKit.boite_en(g, Vector3(1.30, 0.66, 0.03), Vector3(xp, yp, zp - sens * 0.05), "blanc_plaque")
		for l in [["DÉBARQUEMENT", 0.17, 60, Color(0.62, 0.02, 0.03)], ["OBLIGATOIRE", -0.01, 60, Color(0.62, 0.02, 0.03)], ["Everyone must get off here", -0.20, 32, Color(0.12, 0.12, 0.14)]]:
			var t: MeshInstance3D = RemonteeKit.texte_fige(g, String(l[0]), int(l[2]), 0.0021 if int(l[2]) == 60 else 0.0019, l[3], HORIZONTAL_ALIGNMENT_CENTER, true)
			t.position = Vector3(xp, yp + float(l[1]), zp - sens * 0.068)
			t.rotation.y = 0.0 if sens < 0.0 else PI
	# portique : deux poteaux hors du siège, barrette basse que l'assise vide franchit et que des skis poussent
	var zt: float = zq + sens * PORTIQUE
	for s in [-1.0, 1.0]:
		var xt: float = x + s * (_demi_siege() + 0.55)
		RemonteeKit.barre(g, Vector3(xt, -0.4, zt), Vector3(xt, 1.05, zt), 0.05, "jaune_securite", 8)
		RemonteeKit.boite_en(g, Vector3(0.16, 0.24, 0.12), Vector3(xt, 0.95, zt), "alu_boitier")
		RemonteeKit.barre(g, Vector3(xt, 0.20, zt), Vector3(x + s * 0.06, 0.20, zt), 0.016, "mousse_rouge", 6)


## Boîtes de collision [taille, centre] du sommet, repère de la ligne.
func collisions() -> Array:
	var o: Vector3 = Vector3(0, lg.terrain(lg.d_crete), -lg.d_crete)
	var out: Array = [[Vector3(3.0, 2.5, 3.6), o + place_abri() + Vector3(0, 1.25, 0)]]
	for montee in [true, false]:
		var x: float = lg._x_brin(montee)
		var zt: float = (1.0 if montee else -1.0) * (RECUL_QUAI - PORTIQUE)
		for s in [-1.0, 1.0]:
			out.append([Vector3(0.14, 1.1, 0.14), o + Vector3(x + s * (_demi_siege() + 0.55), 0.55, zt)])
	return out


# --- le joueur assis ------------------------------------------------------------------------------------------------

static func se_retient(sk: SkieurJoueur) -> bool:
	return sk._clavier().y < -RETENUE or (sk.entree.length() > RETENUE and sk.entree.y < -RETENUE)


## Joueur assis sur le siège i, monté sur ce brin (RemonteesDomaine._suivre_siege). Vrai s'il vient de descendre.
func suivre(rd: RemonteesDomaine, i: int, montee: bool) -> bool:
	var x: float = avance(i, montee)
	if x < -ANNONCE:
		_annonce = false
		_arrete = false
		return false
	if not _annonce:
		_annonce = true
		rd.message.emit("Sommet : débarquement obligatoire")
	if x < 0.0:
		return false
	if not _arrete:
		if x < PORTIQUE:
			if se_retient(rd.skieur):
				return false
			_debarquer(rd, i, montee, 2.2)
			return true
		# le portique est franchi, quelqu'un est resté assis
		_arrete = true
		lg.exploitation().commande("urgence", "non_debarquement")
	if RemonteesDomaine.vitesse_ligne(lg) < 0.05 or x > SECOURS:
		_debarquer(rd, i, montee, 1.0)
		return true
	return false


## Debout devant le siège, sur le replat, en glissant vers l'avant et l'extérieur.
func _debarquer(rd: RemonteesDomaine, i: int, montee: bool, v_avant: float) -> void:
	var sk: SkieurJoueur = rd.skieur
	var v: VehiculeRemontee = lg.vehicule(i)
	var loc: Vector3 = lg.global_transform.affine_inverse() * v.vers_monde(v.place_assise(rd.a_bord[2], rd.a_bord[4]))
	loc.y = lg.terrain(-loc.z) + 0.02
	var pos: Vector3 = lg.global_transform * loc
	sk.embarque = false
	sk.lever()
	sk.global_position = pos
	sk.dernier_sol = pos
	sk.support = null
	var bg: Basis = lg.global_transform.basis
	var vit: Vector3 = bg * Vector3(signf(lg._x_brin(montee)) * 1.6, 0.0, (-1.0 if montee else 1.0) * v_avant)
	sk._v_ski = vit
	sk._cap_ski = atan2(-vit.x, -vit.z)
	sk._cap = sk._cap_ski
	sk.cam_yaw = sk._cap_ski
	rd.message.emit("Arrivé au sommet — %s" % lg.nom_ligne)
	rd.descendu_au_sommet(lg, not _arrete)
	_annonce = false
	_arrete = false
