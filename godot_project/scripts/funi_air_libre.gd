class_name FuniAirLibre
extends Funival
## Funiculaire à l'air libre, à voie unique et évitement central (premier : Bourg-Saint-Maurice – Arc 1600) : la marche,
## le câble élastique, l'exploitation, les pannes et les sons du Funival ; la voie, les galets et le câble du
## Perce-Neige (TrackBuilder) sur un tracé COURBE en plan, posé sur le relief (mur de soutènement, viaducs sur piles),
## des gares à quais en gradins, des arrêts intermédiaires à quai latéral, et une rame vitrée à deux voitures
## (RameFuniVitree). Tout vient des réglages de la ligne (table REGLAGES) : « air_libre », « trace » (tracé en plan,
## mètres est / sud depuis la gare aval), « evitement » ([début, fin] en mètres en plan le long de la voie),
## « arrets » ([[mètres en plan, côté du quai (+1 à droite en montant), nom], …]), « ecartement », « entraxe ».
##
## Abscisses : `d` est celle du Funival, de 0 (gare aval) à longueur_h() (gare amont, à vol d'oiseau : le repère de la
## ligne reste droit) ; ici elle PARAMÈTRE la courbe : u = d × _kd mètres en plan le long de la voie. `s` est la longueur
## le long des rails (TraceFuni, TrackBuilder), celle que la marche intègre.
##
## Sources (lues le 24/12/2026) : 2 885 m développés, 818 m de dénivelé, 39 % au plus, 12 m/s, deux rames de deux
## voitures, voie de 1,435 m, câble supérieur de 73 mm et inférieur de 46 mm, 2 100 kW en gare amont (fiche d'un forum
## de remontées mécaniques, rendue par un moteur de recherche, non relue à la source) ; rame de 26 m, 24 t à vide,
## 276 personnes, 29 % en moyenne (page du constructeur des bogies ; liens dans le complément de la station) ; tracé et évitement :
## OpenStreetMap. ESTIMÉ : entraxe de l'évitement, longueur des raccords, profil en long (enveloppe du relief), quais,
## abris, bâtiments, côté des quais des arrêts, durée des arrêts, rigidités des câbles.

const PAS_ENV: float = 5.0                # pas du calcul du profil en long (m en plan)
const SIGMA_ENV: float = 30.0             # lissage de l'enveloppe du relief (m) : rayons verticaux de l'ordre du km
const L_PALIER_QUAI: float = 1.5          # palier devant chaque baie de porte
const JEU_QUAI: float = 0.08              # entre le flanc de la rame et le nez du quai
const MARCHE_QUAI: float = 0.18
const T_HALTE: float = 25.0               # arrêt intermédiaire (s) — ESTIMÉ
const H_ABRI: float = 2.75                # dessous de l'abri au-dessus des paliers
const H_PILE_MINI: float = 2.6            # au-delà : tablier sur piles ; en deçà : mur plein jusqu'au sol
const PAS_PILES: float = 24.0

var trace_plan: Array = []                # [[est, sud], …] m depuis la gare aval
var evit: Vector2 = Vector2(-1.0, -1.0)   # [début, fin] en u
var entraxe: float = 3.8                  # entraxe des voies dans l'évitement (ESTIMÉ : rame de 3,0 m + 0,8 m)
var l_raccord: float = 45.0               # longueur d'un raccord en S (ESTIMÉ : 0,8 m/s² en travers à 12 m/s)
var arrets: Array = []                    # [[u, côté, nom], …]
var ecart_voie: float = 1.435
var garde_sol: float = 0.9                # dessus des rails au-dessus du relief, au plus bas
var pente_max: float = 0.39
var pente_maxi_voie: float = 0.0
var hauteur_maxi_voie: float = 0.0        # plus grande hauteur des rails au-dessus du relief (m), et où (u)
var u_hauteur_maxi: float = 0.0
var _v_fiche: float = 0.0
var _lc: float = 0.0                      # longueur en plan le long de la voie
var _kd: float = 1.0
var _ux: PackedFloat32Array = PackedFloat32Array()     # tracé lissé, un point par mètre de u
var _uz: PackedFloat32Array = PackedFloat32Array()
var _uy: PackedFloat32Array = PackedFloat32Array()     # dessus des rails
var _usol: PackedFloat32Array = PackedFloat32Array()   # relief sous l'axe
var _cap_u: PackedFloat32Array = PackedFloat32Array()  # cap déroulé (degrés, 0 = −Z, 90 = +X)
## Gares et arrêts : {"nom", "s" (milieu de la rame à l'arrêt), "cotes" ([−1, 1] ou un seul), "genre" ("aval",
## "amont", "halte"), "paliers" ({côté: [{p, b, l, w}, …]}), "sortie" ({côté: [points de l'escalier vers le sol]})}
var gares: Array = []
## Arrêts de la marche, en abscisse s du véhicule 0 : [[s, indice de gare, indice de la rame à quai], …] (croissant)
var _arrets_s: Array = []
var _arret: Array = []                    # arrêt intermédiaire en cours : [indice de gare, indice de la rame]
var _t_arret: float = Telepherique.T_QUAI
var _but_tenu: float = NAN
# Arrêts intermédiaires À LA DEMANDE (réglage « arrets_a_la_demande » ; retour d'utilisateur du 24/12/2026 : en
# vrai, les rames ne marquent ces arrêts que si on le demande). Demandé : par quelqu'un qui attend sur le quai de
# l'arrêt, ou par un voyageur qui se tient contre les portes du côté de ce quai (à moins de 0,9 m de la paroi),
# ou par demander_arret(). Sans demande, les rames passent sans ralentir.
var arrets_a_la_demande: bool = false
var _demandes: Dictionary = {}            # {indice de gare: true}, effacé à l'arrêt


func demander_arret(ig: int) -> void:
	_demandes[ig] = true


## `a` : [abscisse, indice de gare, rame à quai] (_arrets_s).
func _arret_voulu(a: Array) -> bool:
	if not arrets_a_la_demande or _demandes.has(int(a[1])):
		return true
	var cb: CharacterBody3D = _skieur()
	if cb == null:
		return false
	var r: Array = voiture_contenant(cb.global_position)
	if r.is_empty():
		return gare_en(cb.global_position) == int(a[1])
	if int(r[0]) != int(a[2]):
		return false
	var c: int = int((gares[int(a[1])]["cotes"] as Array)[0])
	return (r[2] as Vector3).x * float(c) > r_demi_largeur - 0.9
var _sens_tenu: float = 0.0
var _formes_rame: Array = []              # par rame : [[forme, voiture, transformée dans la voiture, côté de baie], …]
var _rel_prec: Array = []
var _cable_bas: Array = []                # matières des brins inférieurs [rame 0, rame 1]
var _cache_xf: Dictionary = {}

# Gabarit de la rame (défaut : RameFuniVitree) ; une ligne dérivée le remplace dans _lire_reglages() et fournit sa
# rame par _nouvelle_rame() (même interface : voitures, ouvrir_portes, tourner_roues, phares, construire_par_tranches).
var r_nb_voitures: int = 2
var r_l_voiture: float = RameFuniVitree.L_VOITURE
var r_demi_l: float = RameFuniVitree.DEMI_L             # demi-longueur de la rame
var r_demi_largeur: float = RameFuniVitree.DEMI_LARGEUR
var r_n_comp: int = RameFuniVitree.N_COMP
var r_l_comp: float = RameFuniVitree.L_COMP
var r_h_plancher: float = RameFuniVitree.H_PLANCHER
var r_h_toit: float = RameFuniVitree.H_TOIT
var r_y_fond: float = RameFuniVitree.Y_FOND
var r_z_bogie: float = RameFuniVitree.Z_BOGIE


func _nouvelle_rame() -> VehiculeRemontee:
	return RameFuniVitree.new()


func _ds_voiture(j: int) -> float:
	return RameFuniVitree.ds_voiture(j)


func _z_comp(k: int) -> float:
	return RameFuniVitree.z_comp(k)


func _y_plancher(z: float) -> float:
	return RameFuniVitree.y_plancher(z)


func _formes_voiture() -> Array:
	return RameFuniVitree.formes_voiture()


## Abscisse du câble vue par la machinerie : le long des rails (la poulie tourne à la vitesse vraie du câble).
func _s_cable_machinerie() -> float:
	return s_de_d(_s) if not _s_par_m.is_empty() else _s


func vues_air_libre() -> bool:
	return true


func masse_vehicule() -> float:
	return float(reglage("masse_rame", 24000.0))


func places_cabine() -> int:
	return int(reglage("places", 276))


func tension_h() -> float:
	return float(reglage("tension_h", 400000.0))        # ESTIMÉ (deux rames en charge sur 30 %)


func ea_tracteur() -> float:
	return float(reglage("ea_tracteur", 2.4e8))         # câble de 73 mm (ESTIMÉ : 55 % d'acier, 100 GPa)


func ea_retour() -> float:
	return float(reglage("ea_retour", 9.0e7))           # câble inférieur de 46 mm (ESTIMÉ)


func longueur_quai_nez() -> float:
	return (r_demi_l * 2.0 + 2.0) / _kd


func _x_quai(aval: bool) -> float:
	var m: float = (r_demi_l + 2.0) / _kd
	return m if aval else longueur_h() - m


func demi_interieur() -> Vector2:
	return Vector2(r_demi_largeur - 0.15, r_demi_l - 0.4)


func compartiment(z: float) -> int:
	return RameFuniVitree.compartiment(z)


func _demi_caisse() -> Vector2:
	return Vector2(r_demi_largeur, r_demi_l)


func dans_tunnel(_d: float) -> bool:
	return false


func souterrain(_p: Vector3) -> bool:
	return false


func souterrain_corps(_p: Vector3) -> bool:
	return false


func sous_la_roche(_p: Vector3) -> bool:
	return false


func sol_batiment() -> float:
	return 0.0


func _lire_reglages() -> void:
	trace_plan = reglage("trace", []) as Array
	var ev: Variant = reglage("evitement", [])
	if ev is Array and (ev as Array).size() == 2:
		evit = Vector2(float(ev[0]), float(ev[1]))
	entraxe = float(reglage("entraxe", entraxe))
	arrets = reglage("arrets", []) as Array
	arrets_a_la_demande = bool(reglage("arrets_a_la_demande", false))
	ecart_voie = float(reglage("ecartement", ecart_voie))
	pente_max = float(reglage("pente_max", pente_max))
	l_raccord = float(reglage("raccord", l_raccord))
	garde_sol = float(reglage("garde_sol", garde_sol))


func construire() -> void:
	_lire_reglages()
	_v_fiche = vitesse
	await super.construire()
	if _v_fiche > 0.0:
		vitesse = _v_fiche


# --- tracé ---------------------------------------------------------------------------------------------------------

static func _lisser(a: PackedFloat32Array, passes: int) -> PackedFloat32Array:
	var n: int = a.size()
	var b: PackedFloat32Array = a.duplicate()
	for _p in range(passes):
		var prec: float = b[0]
		for k in range(1, n - 1):
			var c: float = b[k]
			b[k] = 0.25 * prec + 0.5 * c + 0.25 * b[k + 1]
			prec = c
	return b


static func _val(a: PackedFloat32Array, u: float) -> float:
	var uc: float = clampf(u, 0.0, float(a.size()) - 1.001)
	var k: int = int(uc)
	return lerpf(a[k], a[k + 1], uc - float(k))


## Tracé en plan (repère de la ligne) ramené sur les deux gares, rééchantillonné au mètre et lissé (les sommets de la
## carte, tous les 15 m, y font des angles : rayons de 60 m apparents), puis profil en long, table des abscisses, arrêts.
func _preparer_voie() -> void:
	var L: float = longueur_h()
	var inv: Basis = xf_monde.basis.inverse()
	var pts: PackedVector2Array = PackedVector2Array()
	for q in trace_plan:
		var l3: Vector3 = inv * Vector3(float(q[0]), 0.0, float(q[1]))
		pts.append(Vector2(l3.x, l3.z))
	if pts.size() < 2 or pts[0].distance_to(pts[pts.size() - 1]) < 10.0:
		pts = PackedVector2Array([Vector2.ZERO, Vector2(0.0, -L)])
	# similitude : premier point sur la gare aval (origine), dernier sur la gare amont (0, −L)
	var o: Vector2 = pts[0]
	var e: Vector2 = pts[pts.size() - 1] - o
	var k_sim: float = L / e.length()
	var rot: float = Vector2(0.0, -1.0).angle() - e.angle()
	for k in range(pts.size()):
		pts[k] = ((pts[k] - o) * k_sim).rotated(rot)
	for _tour in range(2):
		var cum: PackedFloat32Array = PackedFloat32Array([0.0])
		for k in range(1, pts.size()):
			cum.append(cum[k - 1] + pts[k].distance_to(pts[k - 1]))
		var n: int = int(ceil(cum[cum.size() - 1]))
		var pas: float = cum[cum.size() - 1] / float(n)
		_ux.resize(n + 1)
		_uz.resize(n + 1)
		var j: int = 0
		for k in range(n + 1):
			var c: float = minf(float(k) * pas, cum[cum.size() - 1])
			while j + 2 < cum.size() and cum[j + 1] < c:
				j += 1
			var q2: Vector2 = pts[j].lerp(pts[j + 1], clampf((c - cum[j]) / maxf(cum[j + 1] - cum[j], 1e-4), 0.0, 1.0))
			_ux[k] = q2.x
			_uz[k] = q2.y
		if _tour == 0:
			# σ ≈ 8 m (variance 0,5 m² par passe au pas d'un mètre)
			_ux = _lisser(_ux, 128)
			_uz = _lisser(_uz, 128)
			pts.resize(n + 1)
			for k in range(n + 1):
				pts[k] = Vector2(_ux[k], _uz[k])
		_lc = cum[cum.size() - 1]
	_kd = _lc / L
	var n1: int = _ux.size()
	# cap déroulé
	_cap_u.resize(n1)
	var cap_prec: float = 0.0
	for k in range(n1):
		var t: Vector2 = _tang_k(k)
		var c: float = rad_to_deg(atan2(t.x, -t.y))
		while c - cap_prec > 180.0:
			c -= 360.0
		while c - cap_prec < -180.0:
			c += 360.0
		_cap_u[k] = c
		cap_prec = c
	_profil_en_long()
	_table_s()
	_lister_arrets()
	portail_d = -1.0
	_y_aval = y_voie(0.0)
	_y_amont = y_voie(L)
	_y_portail = _y_aval
	print("FUNI_AIR_LIBRE %s : %.0f m en plan (%.0f à vol d'oiseau), %.0f m le long des rails, rails %.1f → %.1f m, pente maxi %.1f %%, moyenne %.1f %%, au plus %.1f m au-dessus du relief (à %.0f m), évitement %.0f–%.0f m, %d arrêts" % [
		name, _lc, L, s_de_d(L), _uy[0], _uy[n1 - 1], pente_maxi_voie * 100.0, (_uy[n1 - 1] - _uy[0]) / _lc * 100.0,
		hauteur_maxi_voie, u_hauteur_maxi, evit.x, evit.y, arrets.size()])


func _tang_k(k: int) -> Vector2:
	var a: int = maxi(k - 1, 0)
	var b: int = mini(k + 1, _ux.size() - 1)
	return Vector2(_ux[b] - _ux[a], _uz[b] - _uz[a]).normalized()


## Point de l'axe en plan (repère de la ligne : x, z) et tangente unitaire, en u.
func plan(u: float) -> Vector2:
	return Vector2(_val(_ux, u), _val(_uz, u))


func tangente(u: float) -> Vector2:
	var uc: float = clampf(u, 0.5, _lc - 0.5)
	return (plan(uc + 0.5) - plan(uc - 0.5)).normalized()


## Profil en long : enveloppe lisse du relief sous la voie. Le dessus des rails reste à `garde_sol` au moins au-dessus
## du relief (jamais de tranchée : le relief n'est pas creusé), ne dépasse pas `pente_max`, monte toujours (3 % au
## moins : le câble reste tendu) ; les creux sont franchis en remblai puis en viaduc. Calcul au pas de 5 m, lissage
## gaussien répété « vers le haut » jusqu'à ce que la courbe lisse passe partout au-dessus.
func _profil_en_long() -> void:
	var n1: int = _ux.size()
	_usol.resize(n1)
	for k in range(n1):
		var t: Vector2 = _tang_k(k)
		var nrm: Vector2 = Vector2(-t.y, t.x)
		var h: float = -INF
		for x in [-1.5, 0.0, 1.5]:
			h = maxf(h, _sol(_ux[k] + nrm.x * x, _uz[k] + nrm.y * x))
		_usol[k] = h
	if _profil_releve(n1):
		return
	var pas: float = PAS_ENV
	var m: int = int(ceil(_lc / pas)) + 1
	var base: PackedFloat32Array = PackedFloat32Array()
	base.resize(m)
	for i in range(m):
		var h2: float = -INF
		var u0: float = minf(float(i) * pas, _lc)
		for du in [-2.0, -1.0, 0.0, 1.0, 2.0]:
			h2 = maxf(h2, _val(_usol, u0 + du))
		base[i] = h2 + garde_sol
	var y: PackedFloat32Array = base.duplicate()
	var passes: int = int(SIGMA_ENV * SIGMA_ENV / (0.5 * pas * pas))
	for _it in range(60):
		var ys: PackedFloat32Array = _lisser(y, passes)
		var ecart: float = 0.0
		for i in range(m):
			if ys[i] > y[i]:
				y[i] = ys[i]
			else:
				ecart = maxf(ecart, y[i] - ys[i])
		# pente bornée : en descendant depuis le haut, on relève ce qui est trop bas (viaduc avant un talus raide) ;
		# en montant, pente d'au moins 3 %
		for i in range(m - 2, -1, -1):
			y[i] = maxf(y[i], y[i + 1] - pente_max * 0.97 * pas)
		for i in range(1, m):
			y[i] = maxf(y[i], y[i - 1] + 0.03 * pas)
		if ecart < 0.05:
			break
	y = _lisser(y, 6)
	var manque: float = 0.0
	for i in range(m):
		manque = maxf(manque, base[i] - y[i])
	_uy.resize(n1)
	pente_maxi_voie = 0.0
	hauteur_maxi_voie = 0.0
	for k in range(n1):
		var f: float = clampf(float(k) * _lc / float(n1 - 1) / pas, 0.0, float(m) - 1.001)
		var i0: int = int(f)
		_uy[k] = lerpf(y[i0], y[i0 + 1], f - float(i0)) + manque
	_uy = _lisser(_uy, 8)
	for k in range(1, n1):
		pente_maxi_voie = maxf(pente_maxi_voie, (_uy[k] - _uy[k - 1]) * float(n1 - 1) / _lc)
		if _uy[k] - _usol[k] > hauteur_maxi_voie:
			hauteur_maxi_voie = _uy[k] - _usol[k]
			u_hauteur_maxi = float(k)


## Profil relevé (réglage « profil_rails » : [m en plan depuis l'aval, altitude des rails, altitude du sol], outil
## tranchee_voie.py) : la voie suit le laser, dans sa tranchée, au lieu de l'enveloppe lisse du relief à 25 m — au
## Capucin celle-ci passait jusqu'à 9,6 m au-dessus du sol en sortie de gare (retour d'utilisateur du 01/01/2027).
func _profil_releve(n1: int) -> bool:
	var l: Array = reglage("profil_rails", []) as Array
	if l.size() < 2:
		return false
	var y0: float = y_origine          # (la construction est hors du fil principal : la position du nœud ne s'y lit pas)
	_uy.resize(n1)
	pente_maxi_voie = 0.0
	hauteur_maxi_voie = 0.0
	var ech: float = float(l[l.size() - 1][0]) / maxf(_lc, 1.0)
	var j: int = 0
	for k in range(n1):
		var d: float = float(k) * _lc / float(n1 - 1) * ech
		while j < l.size() - 2 and float(l[j + 1][0]) < d:
			j += 1
		var t: float = clampf((d - float(l[j][0])) / maxf(float(l[j + 1][0]) - float(l[j][0]), 0.01), 0.0, 1.0)
		_uy[k] = lerpf(float(l[j][1]), float(l[j + 1][1]), t) - y0
		_usol[k] = lerpf(float(l[j][2]), float(l[j + 1][2]), t) - y0
	_uy = _lisser(_uy, 8)
	for k in range(1, n1):
		pente_maxi_voie = maxf(pente_maxi_voie, (_uy[k] - _uy[k - 1]) * float(n1 - 1) / _lc)
		if _uy[k] - _usol[k] > hauteur_maxi_voie:
			hauteur_maxi_voie = _uy[k] - _usol[k]
			u_hauteur_maxi = float(k)
	return true


func y_u(u: float) -> float:
	return _val(_uy, u)


func pente_u(u: float) -> float:
	var uc: float = clampf(u, 2.5, _lc - 2.5)
	return (_val(_uy, uc + 2.5) - _val(_uy, uc - 2.5)) / 5.0


func sol_u(u: float) -> float:
	return _val(_usol, u)


func y_voie(d: float) -> float:
	if _uy.is_empty():
		return terrain(clampf(d, 0.0, longueur_h()))
	return _val(_uy, d * _kd)


func pente_voie(d: float) -> float:
	if _uy.is_empty():
		return 0.3
	return pente_u(d * _kd)


## Point de l'axe du « tube » de TunnelBuilder (RAIL_SUR_CENTRE au-dessus des rails, sur la normale à la voie) en u.
func _axe3(u: float) -> Vector3:
	var p: Vector2 = plan(u)
	var t: Vector2 = tangente(u)
	var a: float = atan(pente_u(u))
	var h: float = RAIL_SUR_CENTRE
	return Vector3(p.x - t.x * sin(a) * h, y_u(u) + cos(a) * h, p.y - t.y * sin(a) * h)


func _table_s() -> void:
	var n: int = int(ceil(longueur_h())) + 3
	_s_par_m.resize(n)
	_s_par_m[0] = 0.0
	var prec: Vector3 = _axe3(0.0)
	for k in range(1, n):
		var q: Vector3 = _axe3(minf(float(k) * _kd, _lc))
		_s_par_m[k] = _s_par_m[k - 1] + maxf(q.distance_to(prec), 1e-4)
		prec = q


func s_de_u(u: float) -> float:
	return s_de_d(u / _kd)


func u_de_s(s: float) -> float:
	return d_de_s(s) * _kd


func centre_evitement() -> float:
	return (evit.x + evit.y) * 0.5 / _kd


## 0 hors évitement, 1 sur les voies parallèles, raccord en S (u).
func _t_evit_u(u: float) -> float:
	if evit.y <= evit.x:
		return 0.0
	var lr: float = minf(l_raccord, (evit.y - evit.x) * 0.4)
	return smoothstep(evit.x, evit.x + lr, u) * (1.0 - smoothstep(evit.y - lr, evit.y, u))


func _t_evit(d: float) -> float:
	return _t_evit_u(d * _kd)


func x_voie(d: float, i: int) -> float:
	return (-1.0 if i == 0 else 1.0) * entraxe * 0.5 * _t_evit(d)


func trace_voie() -> TraceFuni:
	var t: TraceFuni = TraceFuni.new()
	var L: float = longueur_h()
	t.perce_neige = false
	t.deux_tubes = false
	t.longueur = s_de_d(L)
	t.tube_debut = t.longueur + 100.0          # (aucun tube : tout est dehors)
	t.tube_fin = t.longueur + 100.0
	t.evit_debut = s_de_u(evit.x)
	t.evit_fin = s_de_u(evit.y)
	t.decal_evitement = entraxe * 0.5
	t.elargissement_chambre = 1.0
	t.carre_bas_fin = t.tube_debut
	t.carre_haut_debut = t.tube_debut
	t.miroir_s = s_de_d(_x_quai(true)) + s_de_d(_x_quai(false))
	t.attache_ds = r_demi_l
	t.caisse_y = -RAIL_SUR_CENTRE + r_y_fond
	t.tension_dan = tension_h() / 10.0
	t.galets_reperes = []
	t.galets_debut = s_de_u(3.0)
	t.galets_fin = s_de_u(_lc - 2.0)
	t.pas_galets = float(reglage("pas_galets", 14.6))
	t._decal = func(s: float) -> float: return entraxe * 0.5 * _t_evit_u(u_de_s(s))
	t._pente = func(s: float) -> float: return atan(pente_u(u_de_s(s)))
	t._cap = func(s: float) -> float: return _val(_cap_u, u_de_s(s) * float(_cap_u.size() - 1) / _lc)
	var lg_t: float = t.longueur
	t._points = func(pas: float) -> Array:
		var pts: Array = []
		var n: int = int(lg_t / pas)
		for k in range(n + 1):
			pts.append(_axe3(u_de_s(float(k) * pas)))
		if lg_t - float(n) * pas > 0.01:
			pts.append(_axe3(u_de_s(lg_t)))
		return pts
	return t


## Repère de la voie `i` (0, 1 ; −1 : l'axe) en s, repère de la ligne : origine sur le dessus des rails, −Z vers
## l'amont le long de l'axe, X à droite à l'horizontale. C'est le chemin que TrackBuilder dessine.
func xf_rail(s: float, i: int = -1) -> Transform3D:
	var t: Transform3D = tunnel_pn.transform_at(s)
	var x: float = 0.0 if i < 0 else x_voie(d_de_s(s), i)
	t.origin += -t.basis.y * RAIL_SUR_CENTRE + t.basis.x * x
	return t


static func _repere(a: Vector3, b: Vector3) -> Transform3D:
	var av: Vector3 = (b - a).normalized()
	var dr: Vector3 = av.cross(Vector3.UP).normalized()
	return Transform3D(Basis(dr, dr.cross(av), -av), (a + b) * 0.5)


## Voiture j de la rame de la voie i dont le milieu est en s : posée sur ses deux pivots de bogie.
func xf_voiture(s: float, i: int, j: int) -> Transform3D:
	var sc: float = s + _ds_voiture(j)
	return _repere(xf_rail(sc - r_z_bogie, i).origin, xf_rail(sc + r_z_bogie, i).origin)


## Abscisse u du point de la voie le plus proche de p (repère de la ligne).
func u_de_point(p: Vector3) -> float:
	var q: Vector2 = Vector2(p.x, p.z)
	var best: int = 0
	var dm: float = INF
	var n: int = _ux.size()
	var k: int = 0
	while k < n:
		var d2: float = Vector2(_ux[k], _uz[k]).distance_squared_to(q)
		if d2 < dm:
			dm = d2
			best = k
		k += 16
	for k2 in range(maxi(best - 16, 0), mini(best + 17, n)):
		var d3: float = Vector2(_ux[k2], _uz[k2]).distance_squared_to(q)
		if d3 < dm:
			dm = d3
			best = k2
	return float(best) * _lc / float(n - 1)


# --- marche : arrêts intermédiaires ---------------------------------------------------------------------------------

func _lister_arrets() -> void:
	gares.clear()
	_arrets_s.clear()
	var s_a: float = s_de_d(_x_quai(true))
	var s_b: float = s_de_d(_x_quai(false))
	gares.append({"nom": "aval", "s": s_a, "cotes": [-1, 1], "genre": "aval"})
	for a in arrets:
		if not (a is Array) or (a as Array).size() < 2:
			continue
		var u: float = float(a[0])
		if u < 80.0 or u > _lc - 80.0 or _t_evit_u(u) > 0.0:
			continue
		var s_h: float = s_de_u(u)
		var ig: int = gares.size()
		gares.append({"nom": String(a[2]) if (a as Array).size() > 2 else "", "s": s_h, "cotes": [1 if float(a[1]) >= 0.0 else -1], "genre": "halte"})
		_arrets_s.append([s_h, ig, 0])                 # la rame 0 à quai
		_arrets_s.append([s_a + s_b - s_h, ig, 1])     # la rame 1 à quai (la rame 0 arrêtée en ligne)
	gares.append({"nom": "amont", "s": s_b, "cotes": [-1, 1], "genre": "amont"})
	_arrets_s.sort_custom(func(x: Array, y: Array) -> bool: return float(x[0]) < float(y[0]))


## Prochain arrêt dans le sens de la marche. Choisi à quai et TENU jusqu'à l'arrivée (recalculé en route, il sautait
## au suivant à un mètre du quai : la rame ralentissait puis repartait sans s'arrêter — banc du 24/12/2026).
func _but_marche() -> float:
	var sr: float = s_de_d(_s)
	var tenu: bool = _phase != "quai" and not is_nan(_but_tenu) and _sens == _sens_tenu
	# (en route, une demande nouvelle n'est prise que si l'arrêt est encore au-delà de la distance de freinage)
	var marge: float = 1.0 if not tenu else _v * _v / (2.0 * A_ACCOSTAGE) + 40.0
	var but: float = _but_tenu if tenu else (_x_quai(false) if _sens > 0.0 else _x_quai(true))
	if _sens > 0.0:
		for a in _arrets_s:
			if float(a[0]) > sr + marge and _arret_voulu(a):
				but = minf(but, d_de_s(float(a[0]))) if tenu else d_de_s(float(a[0]))
				break
	else:
		for k in range(_arrets_s.size() - 1, -1, -1):
			if float(_arrets_s[k][0]) < sr - marge and _arret_voulu(_arrets_s[k]):
				but = maxf(but, d_de_s(float(_arrets_s[k][0]))) if tenu else d_de_s(float(_arrets_s[k][0]))
				break
	_but_tenu = but
	_sens_tenu = _sens
	return but


func _arrivee_au_but(but: float) -> void:
	if absf(but - _x_quai(true)) < 0.01 or absf(but - _x_quai(false)) < 0.01:
		_arret = []
		_t_arret = T_QUAI
		super._arrivee_au_but(but)
		return
	# arrêt intermédiaire : la marche garde son sens, les rames leurs passagers ; arrêt plus court
	var s_but: float = s_de_d(but)
	_arret = []
	for a in _arrets_s:
		if absf(float(a[0]) - s_but) < 0.5:
			_arret = [int(a[1]), int(a[2])]
			_demandes.erase(int(a[1]))
	_t_arret = T_HALTE
	_t_quai = T_HALTE


func ouverture_portes() -> float:
	if _phase != "quai":
		return 0.0
	if portes_manu:
		return _porte_anim
	return clampf(minf(_t_arret - _t_quai - T_OUVERTURE, _t_quai - T_FERMETURE) / T_PORTES, 0.0, 1.0)


func passagers_vus(i: int) -> int:
	if _phase == "quai" and not _arret.is_empty():
		return passagers_cabine(i)
	return super.passagers_vus(i)


## Ouverture des portes de la rame i : [côté gauche, côté droit]. En gare de bout, des deux côtés ; à un arrêt
## intermédiaire, la rame à quai seulement, du côté du quai (l'autre, arrêtée en ligne, reste fermée).
func portes_rame(i: int) -> Vector2:
	var f: float = ouverture_portes()
	if f <= 0.0:
		return Vector2.ZERO
	if _arret.is_empty():
		return Vector2(f, f) if zone_vehicule(i) != "ligne" else Vector2.ZERO
	if int(_arret[1]) != i:
		return Vector2.ZERO
	var c: int = int((gares[int(_arret[0])]["cotes"] as Array)[0])
	return Vector2(f, 0.0) if c < 0 else Vector2(0.0, f)


func _v_permise(sr: float, but: float) -> float:
	var v_max: float = vitesse * CRANS[cran] * cap_exploitation()
	var v_ev: float = float(reglage("vitesse_evitement", 0.0))       # (0 : pas de ralentissement au croisement)
	if v_ev > 0.0:
		var s_c: float = s_de_d(centre_evitement())
		var h_r: float = (s_de_u(evit.y) - s_de_u(evit.x)) * 0.5 + r_demi_l
		var hors: float = maxf(absf(sr - s_c) - h_r, 0.0)
		if (sr < s_c) == (_sens > 0.0) or hors <= 0.0:
			v_max = minf(v_max, _v_freinage(v_ev, hors))
	var s_but: float = s_de_d(but)
	var reste: float = maxf((s_but - sr) * _sens, 0.0)
	var l_quai: float = r_demi_l * 2.0 + 2.0
	v_max = minf(v_max, _v_freinage(V_QUAI, maxf(reste - l_quai, 0.0)))
	v_max = minf(v_max, sqrt(V_APPROCHE * V_APPROCHE + 2.0 * A_ACCOSTAGE * K_COURBE * maxf(reste - _r_arret() - L_APPROCHE, 0.0)))
	return v_max


func _decaler(d: float, u: float) -> float:
	return d_de_s(s_de_d(d) + u) if not _s_par_m.is_empty() else d + u


func _longueur_brin(i: int) -> float:
	var d: float = _s if i == 0 else _s_cab1
	return maxf(s_de_d(longueur_h()) - s_de_d(d), 50.0) + 60.0


func _longueur_retour(i: int) -> float:
	var d: float = _s if i == 0 else _s_cab1
	return maxf(s_de_d(d), 50.0) + 30.0


func phares_allumes() -> bool:
	var pf: int = exploitation().phares_force
	return pf == 1 or (pf < 0 and absf(_v) > 0.05)


# --- construction --------------------------------------------------------------------------------------------------

func _construire_corps() -> void:
	if _v_fiche > 0.0:
		vitesse = _v_fiche
	_preparer_voie()
	voie = 0.0
	H_CABLE_GARE = 0.0
	await _pause("funiculaire à l'air libre : tracé")
	await cuire_textures(_pause.bind("funiculaire à l'air libre : matières"))
	await _voie()
	await _pause("funiculaire à l'air libre : voie")
	_ouvrages()
	await _pause("funiculaire à l'air libre : ouvrages")
	for g in gares:
		_calculer_gare(g)
		_dessiner_gare(g)
		await _pause("funiculaire à l'air libre : gares")
	await _batiments()
	_amenager_relief.call_deferred()
	_cables_inferieurs()
	await _pause("funiculaire à l'air libre : bâtiments")
	for k in range(2):
		var v: VehiculeRemontee = _nouvelle_rame()
		v.construit_par_la_ligne = true
		v.famille = famille
		v.numero = k + 1
		v.set("demi_ecart", ecart_voie * 0.5)
		v.name = "Rame%d" % k
		_enfant(v)
		await v.call("construire_par_tranches", _pause.bind("funiculaire à l'air libre : rame"))
		_vehicules.append([v, 0.0])
		await _pause("funiculaire à l'air libre : rame")
	_s = _x_quai(true)
	_maj_positions()
	if avec_collisions:
		_collisions_funi()
		await _pause("funiculaire à l'air libre : collisions")
		for i in range(2):
			_corps_vehicule(i)


## Voie, blochets, dalle, longrine, galets et câble du Perce-Neige (TrackBuilder) sur le tracé ; aucun tube (le
## TunnelBuilder ne sert que de chemin : il n'est pas construit).
func _voie() -> void:
	var t: TraceFuni = trace_voie()
	tunnel_pn = TunnelBuilder.new()
	tunnel_pn.name = "TunnelPN"
	tunnel_pn.trace = t
	tunnel_pn.ring_spacing = 3.0
	tunnel_pn.tunnel_radius = 2.4
	tunnel_pn.passing_offset_max = entraxe * 0.5
	tunnel_pn._taches()                    # (chemin et repères seulement ; les tronçons de tube ne sont pas lancés)
	voie_pn = TrackBuilder.new()
	voie_pn.name = "VoiePN"
	voie_pn.trace = t
	voie_pn.gauge_m = ecart_voie
	voie_pn.cable_radius = float(reglage("diametre_cable", 73.0)) * 0.0005
	voie_pn.pit_low_end = 0.0
	voie_pn.pit_high_start = t.longueur
	voie_pn.walkway_s0 = t.longueur + 10.0     # (ni passerelle ni escalier de tunnel)
	voie_pn.walkway_s1 = t.longueur + 10.0
	voie_pn.sleepers_s0 = 0.0
	_regler_voie(voie_pn)
	await voie_pn.build_par_etapes(tunnel_pn, _pause.bind("funiculaire à l'air libre : voie"))
	for n in [tunnel_pn, voie_pn]:
		_marquer_voie(n)
		_enfant(n)


## Réglages de la voie propres à une ligne dérivée (pas des traverses, galets…), avant sa construction.
func _regler_voie(_vp: TrackBuilder) -> void:
	pass


func _matiere_ouvrages() -> Material:
	return mat_funi("beton_clair")


## Maillage d'une suite d'anneaux fermés de même taille (extrusion le long de la voie).
static func _anneaux(st: SurfaceTool, an: Array) -> void:
	for k in range(1, an.size()):
		var a: PackedVector3Array = an[k - 1]
		var b: PackedVector3Array = an[k]
		var m: int = a.size()
		for q in range(m):
			var q2: int = (q + 1) % m
			st.add_vertex(a[q]); st.add_vertex(b[q]); st.add_vertex(b[q2])
			st.add_vertex(a[q]); st.add_vertex(b[q2]); st.add_vertex(a[q2])


func _poser_maillage(st: SurfaceTool, mat: Material, nom: String, parent: Node = null) -> MeshInstance3D:
	st.generate_normals()
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.name = nom
	mi.mesh = st.commit()
	if mi.mesh.get_surface_count() > 0:
		mi.mesh.surface_set_material(0, mat)
	mi.set_meta("portee_loin", true)
	mi.set_meta("sans_collision", true)
	mi.set_meta(MeshMerge.SANS_FUSION, true)
	if parent != null:
		parent.add_child(mi)
	else:
		_enfant(mi)
	return mi


## Demi-largeur de la plateforme en s (voie unique, élargie dans l'évitement).
func _demi_plateforme(s: float) -> float:
	return 1.75 + entraxe * 0.5 * _t_evit_u(u_de_s(s))


## Sous la voie : là où les rails sont à moins de H_PILE_MINI du relief, un mur de soutènement plein jusqu'au sol ;
## au-delà, un tablier (caisson) sur piles. Par tronçons de 60 m.
func _ouvrages() -> void:
	var ouv: Node3D = Node3D.new()
	ouv.name = "Ouvrages"
	ouv.set_meta("portee_loin", true)
	_enfant(ouv)
	var s_fin: float = s_de_d(longueur_h())
	var mat: Material = _matiere_ouvrages()
	var s0: float = 0.0
	while s0 < s_fin - 0.01:
		var s1: float = minf(s0 + 60.0, s_fin)
		var st: SurfaceTool = SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var an: Array = []
		var s: float = s0
		while true:
			var xf: Transform3D = xf_rail(s)
			var hp: float = _demi_plateforme(s)
			var u: float = u_de_s(s)
			var h: float = y_u(u) - sol_u(u)
			var bas: float = -2.3 if h > H_PILE_MINI else -(h + 1.2)
			var dr: Vector3 = xf.basis.x
			var o: Vector3 = xf.origin
			an.append(PackedVector3Array([o + dr * -hp + Vector3.UP * -0.55, o + dr * hp + Vector3.UP * -0.55,
				o + dr * (hp - 0.25) + Vector3.UP * bas, o + dr * -(hp - 0.25) + Vector3.UP * bas]))
			if s >= s1 - 0.001:
				break
			s = minf(s + 3.0, s1)
		_anneaux(st, an)
		_poser_maillage(st, mat, "Soutenement", ouv)
		s0 = s1
	# piles : fût rectangulaire et chevêtre, tous les PAS_PILES m où le tablier est haut
	var piles: Node3D = Node3D.new()
	piles.name = "Piles"
	ouv.add_child(piles)
	var sp: float = PAS_PILES * 0.5
	while sp < s_fin - 4.0:
		var u2: float = u_de_s(sp)
		var h3: float = y_u(u2) - sol_u(u2)
		if h3 > H_PILE_MINI:
			var xf2: Transform3D = xf_rail(sp)
			var b: Basis = Basis(Vector3.UP, atan2(-xf2.basis.z.x, -xf2.basis.z.z))
			var haut: float = xf2.origin.y - 2.3
			var pied: float = sol_u(u2) - 1.5
			var hp2: float = _demi_plateforme(sp)
			RemonteeKit.boite(piles, Vector3(2.0 * hp2 - 1.0, haut - pied, 1.3), Transform3D(b, Vector3(xf2.origin.x, (haut + pied) * 0.5, xf2.origin.z)), "beton")
			RemonteeKit.boite(piles, Vector3(2.0 * hp2 + 0.2, 0.5, 1.7), Transform3D(b, Vector3(xf2.origin.x, haut - 0.1, xf2.origin.z)), "beton")
		sp += PAS_PILES
	MeshMerge.merge(piles, [], "Piles")


# --- gares ---------------------------------------------------------------------------------------------------------

func _largeur_quai(g: Dictionary) -> float:
	return 2.4 if String(g["genre"]) == "halte" else 3.2


func _sol_l(p: Vector3) -> float:
	return _sol(p.x, p.z)


## Paliers d'une gare (un par baie de porte, de niveau, au plancher du compartiment de la rame à l'arrêt) et escalier
## de sortie vers le sol, de chaque côté à quai. Repère de la ligne.
func _calculer_gare(g: Dictionary) -> void:
	var w: float = _largeur_quai(g)
	var pal: Dictionary = {}
	var sorties: Dictionary = {}
	for c in g["cotes"]:
		var l: Array = []
		for j in range(r_nb_voitures):
			var xv: Transform3D = xf_voiture(float(g["s"]), -1, j)
			var av: Vector3 = Vector3(-xv.basis.z.x, 0.0, -xv.basis.z.z).normalized()
			var b: Basis = Basis(av.cross(Vector3.UP), Vector3.UP, -av)
			for k in range(r_n_comp):
				var zc: float = _z_comp(k)
				var bord: Vector3 = xv * Vector3(float(c) * (r_demi_largeur + JEU_QUAI), r_h_plancher, zc)
				l.append({"p": bord + b.x * (float(c) * w * 0.5) + Vector3(0, -0.02, 0), "b": b, "l": L_PALIER_QUAI, "w": w})
		pal[c] = l
		# sortie : de bout, vers l'aval (gare aval, arrêts) ou vers l'amont (gare amont), dans l'axe du quai
		var haut: bool = String(g["genre"]) == "amont"
		var e: Dictionary = l[l.size() - 1] if haut else l[0]
		var dirn: Vector3 = -(e["b"] as Basis).z * (1.0 if haut else -1.0)
		var p: Vector3 = (e["p"] as Vector3) + dirn * (L_PALIER_QUAI * 0.5)
		var pts: Array = [p]
		for _k in range(120):
			var q: Vector3 = p + dirn * 0.28
			var cible: float = _sol_l(q) + 0.02
			q.y = move_toward(p.y, cible, MARCHE_QUAI - 0.01)
			pts.append(q)
			p = q
			if absf(q.y - cible) < 0.01 and pts.size() > 3:
				break
		pts.append(p + dirn * 1.5 + Vector3(0, _sol_l(p + dirn * 1.5) + 0.02 - p.y, 0))
		sorties[c] = pts
	g["paliers"] = pal
	g["sortie"] = sorties


## Rampes de collision d'une gare : [taille, transformée] (paliers, volées entre paliers, escaliers de sortie,
## garde-corps du bord extérieur).
func _formes_gare(g: Dictionary) -> Array:
	var r: Array = []
	for c in g["cotes"]:
		var l: Array = g["paliers"][c]
		var w: float = _largeur_quai(g)
		for k in range(l.size()):
			var e: Dictionary = l[k]
			var b: Basis = e["b"]
			var p: Vector3 = e["p"]
			r.append([Vector3(w, 0.5, L_PALIER_QUAI), Transform3D(b, p + Vector3(0, -0.25, 0))])
			r.append([Vector3(0.08, 1.1, L_PALIER_QUAI), Transform3D(b, p + b.x * (float(c) * (w * 0.5 - 0.04)) + Vector3(0, 0.55, 0))])
			if k + 1 < l.size():
				var e2: Dictionary = l[k + 1]
				var a1: Vector3 = p - b.z * (L_PALIER_QUAI * 0.5)
				var a2: Vector3 = (e2["p"] as Vector3) + (e2["b"] as Basis).z * (L_PALIER_QUAI * 0.5)
				var xr: Transform3D = _repere(a1, a2)
				var lg: float = a1.distance_to(a2)
				r.append([Vector3(w, 0.5, lg + 0.1), Transform3D(xr.basis, xr.origin - xr.basis.y * 0.25)])
				r.append([Vector3(0.08, 1.1, lg), Transform3D(xr.basis, xr.origin + xr.basis.x * (float(c) * (w * 0.5 - 0.04)) + xr.basis.y * 0.55)])
		var pts: Array = g["sortie"][c]
		for k2 in range(1, pts.size()):
			var xs: Transform3D = _repere(pts[k2 - 1], pts[k2])
			r.append([Vector3(w, 0.4, (pts[k2 - 1] as Vector3).distance_to(pts[k2]) + 0.06), Transform3D(xs.basis, xs.origin - xs.basis.y * 0.2)])
	return r


func _dessiner_gare(g: Dictionary) -> void:
	var n: Node3D = Node3D.new()
	n.name = "Gare_%s" % String(g["genre"])
	n.set_meta("portee_loin", true)
	_enfant(n)
	var w: float = _largeur_quai(g)
	var halte: bool = String(g["genre"]) == "halte"
	for c in g["cotes"]:
		var l: Array = g["paliers"][c]
		var fc: float = float(c)
		for k in range(l.size()):
			var e: Dictionary = l[k]
			var b: Basis = e["b"]
			var p: Vector3 = e["p"]
			# palier, nez de quai jaune, massif jusqu'au sol
			RemonteeKit.boite(n, Vector3(w, 0.22, L_PALIER_QUAI), Transform3D(b, p + Vector3(0, -0.11, 0)), "beton")
			RemonteeKit.boite(n, Vector3(0.12, 0.03, L_PALIER_QUAI), Transform3D(b, p - b.x * (fc * (w * 0.5 - 0.07)) + Vector3(0, 0.012, 0)), "jaune_securite")
			var bas: float = minf(_sol_l(p - b.x * (w * 0.5)), _sol_l(p + b.x * (w * 0.5))) - 0.6
			if p.y - 0.22 > bas:
				RemonteeKit.boite(n, Vector3(w - 0.5, p.y - 0.22 - bas, L_PALIER_QUAI - 0.3), Transform3D(b, Vector3(p.x, (p.y - 0.22 + bas) * 0.5, p.z)), "beton")
			# garde-corps du bord extérieur
			var ext: Vector3 = p + b.x * (fc * (w * 0.5 - 0.05))
			for dz in [-L_PALIER_QUAI * 0.5 + 0.05, L_PALIER_QUAI * 0.5 - 0.05]:
				RemonteeKit.boite(n, Vector3(0.05, 1.05, 0.05), Transform3D(b, ext + b.z * dz + Vector3(0, 0.525, 0)), "galva")
			RemonteeKit.boite(n, Vector3(0.05, 0.05, L_PALIER_QUAI), Transform3D(b, ext + Vector3(0, 1.05, 0)), "galva")
			if k + 1 < l.size():
				var e2: Dictionary = l[k + 1]
				var a1: Vector3 = p - b.z * (L_PALIER_QUAI * 0.5)
				var a2: Vector3 = (e2["p"] as Vector3) + (e2["b"] as Basis).z * (L_PALIER_QUAI * 0.5)
				_marches(n, a1, a2, w, b)
				RemonteeKit.poutre(n, a1 + b.x * (fc * (w * 0.5 - 0.05)) + Vector3(0, 1.05, 0), a2 + b.x * (fc * (w * 0.5 - 0.05)) + Vector3(0, 1.05, 0), 0.05, 0.05, "galva")
		var pts: Array = g["sortie"][c]
		var bs: Basis = (l[0]["b"] as Basis)
		for k2 in range(1, pts.size()):
			var q0: Vector3 = pts[k2 - 1]
			var q1: Vector3 = pts[k2]
			var mi: Vector3 = (q0 + q1) * 0.5
			var hm: float = maxf(q0.y, q1.y)
			var basm: float = _sol_l(mi) - 0.4
			RemonteeKit.boite(n, Vector3(w, maxf(hm - basm, 0.2), q0.distance_to(Vector3(q1.x, q0.y, q1.z)) + 0.01),
				Transform3D(bs, Vector3(mi.x, (hm + basm) * 0.5 if hm - basm > 0.2 else hm - 0.1, mi.z)), "beton")
		# abri : toit qui suit la pente au-dessus des paliers, poteaux au bord extérieur, fond vitré aux arrêts
		var p0: Vector3 = l[0]["p"]
		var p1: Vector3 = l[l.size() - 1]["p"]
		var b0: Basis = l[0]["b"]
		var b1: Basis = l[l.size() - 1]["b"]
		var t0: Vector3 = p0 + b0.z * 1.6 + Vector3(0, H_ABRI + 0.3, 0) + b0.x * (fc * 0.25)
		var t1: Vector3 = p1 - b1.z * 1.6 + Vector3(0, H_ABRI + 0.3, 0) + b1.x * (fc * 0.25)
		RemonteeKit.poutre(n, t0, t1, w - 0.3, 0.14, "toit_noir")
		for k3 in range(0, l.size(), 2):
			var e3: Dictionary = l[k3]
			var pe: Vector3 = (e3["p"] as Vector3) + (e3["b"] as Basis).x * (fc * (w * 0.5 - 0.12))
			var y_t: float = lerpf(t0.y, t1.y, clampf((pe - t0).dot(t1 - t0) / (t1 - t0).length_squared(), 0.0, 1.0)) - 0.07
			RemonteeKit.boite(n, Vector3(0.14, y_t - pe.y, 0.14), Transform3D(e3["b"] as Basis, Vector3(pe.x, (y_t + pe.y) * 0.5, pe.z)), "peinture_anthracite")
			if halte:
				var v: MeshInstance3D = RemonteeKit.boite(n, Vector3(0.03, 1.5, L_PALIER_QUAI + 1.2), Transform3D(e3["b"] as Basis, pe + Vector3(0, 1.9, 0)), "cabine_noire")
				v.material_override = VehiculeFunival.vitre_funi()
				v.set_meta(MeshMerge.SANS_FUSION, true)
	if not halte:
		# halle : toit d'un seul tenant au-dessus de la voie et des deux quais, sur portiques
		var xa: Transform3D = xf_voiture(float(g["s"]), -1, 0)
		var xb: Transform3D = xf_voiture(float(g["s"]), -1, r_nb_voitures - 1)
		var h_t: float = r_h_toit + 1.5
		var c0: Vector3 = xa * Vector3(0, h_t, r_l_voiture * 0.5 + 2.0)
		var c1: Vector3 = xb * Vector3(0, h_t, -r_l_voiture * 0.5 - 2.0)
		RemonteeKit.poutre(n, c0, c1, 2.0 * (r_demi_largeur + JEU_QUAI) + 1.2, 0.16, "toit_noir")
	var garder: Array = []
	for ch in n.get_children():
		if ch.has_meta(MeshMerge.SANS_FUSION):
			garder.append(ch)
	MeshMerge.merge(n, garder, "Gare")


## Marches d'une volée entre deux paliers (a1 en bas, a2 en haut), largeur w, orientées par b.
func _marches(n: Node3D, a1: Vector3, a2: Vector3, w: float, b: Basis, m: String = "beton") -> void:
	var dy: float = a2.y - a1.y
	var nm: int = maxi(1, int(ceil(absf(dy) / MARCHE_QUAI)))
	var h: Vector3 = Vector3(a2.x - a1.x, 0.0, a2.z - a1.z)
	for k in range(nm):
		var f0: float = float(k) / float(nm)
		var f1: float = float(k + 1) / float(nm)
		var c: Vector3 = a1 + h * ((f0 + f1) * 0.5)
		var y: float = a1.y + dy * f1
		RemonteeKit.boite(n, Vector3(w, 0.3, h.length() / float(nm) + 0.01), Transform3D(b, Vector3(c.x, y - 0.15, c.z)), m)


## Bâtiments sobres aux deux bouts : halle d'accueil à l'aval (derrière le butoir), bâtiment des machines à l'amont
## (au-delà du bout de la voie : poulie motrice derrière une façade vitrée). Butoirs.
var _volumes_halle: Array = []


## (pas celui du Funival : ni portail, ni salle souterraine ; seulement l'intérieur des deux halles)
func _amenager_relief() -> void:
	if relief_trous == null or not is_instance_valid(relief_trous) or not is_inside_tree() or _volumes_halle.is_empty():
		return
	var l: Array = []
	for v in _volumes_halle:
		l.append(global_transform * (v as Transform3D))
	relief_trous.percer_volume("%s_halles" % name, l)


func _reboucher_fosses() -> void:
	super._reboucher_fosses()
	if relief_trous != null and is_instance_valid(relief_trous):
		relief_trous.reboucher_volume("%s_halles" % name)


func _batiments() -> void:
	_volumes_halle.clear()
	var g: Node3D = Node3D.new()
	g.name = "Batiments"
	g.set_meta("portee_loin", true)
	_enfant(g)
	var s_fin: float = s_de_d(longueur_h())
	for amont in [false, true]:
		var xf: Transform3D = xf_rail(s_fin if amont else 0.0)
		var av: Vector3 = Vector3(-xf.basis.z.x, 0.0, -xf.basis.z.z).normalized() * (1.0 if amont else -1.0)   # vers l'extérieur de la ligne
		var b: Basis = Basis(av.cross(Vector3.UP), Vector3.UP, -av)
		# butoir
		RemonteeKit.boite(g, Vector3(2.2, 1.1, 0.8), Transform3D(b, xf.origin + av * 0.6 + Vector3(0, 0.55, 0)), "jaune_securite")
		var c: Vector3 = xf.origin + av * 9.0
		# (amont : la dalle descend sous la poulie motrice, dont la moitié basse tourne dans sa fosse)
		var sol: float = minf(_sol_l(c), xf.origin.y - (2.3 if amont else 1.0))
		var ht: float = (xf.origin.y + 7.0 if amont else xf.origin.y + 5.5) - sol
		var lx: float = 13.0
		var lz: float = 11.0
		# le relief est percé dans la halle (adossée à la pente, il la remplissait : poulie à demi enterrée, vue du
		# 24/12/2026) ; les murs et la dalle le retiennent
		_volumes_halle.append(Transform3D(Basis(b.x * (lx * 0.5 - 0.1), Vector3(0.0, ht * 0.5, 0.0), b.z * (lz * 0.5 - 0.1)), Vector3(c.x, sol + ht * 0.5, c.z)))
		# murs latéraux et de fond, toit, dalle
		for sx in [-1.0, 1.0]:
			RemonteeKit.boite(g, Vector3(0.35, ht, lz), Transform3D(b, Vector3(c.x, sol + ht * 0.5, c.z) + b.x * (sx * lx * 0.5)), "crepi")
		RemonteeKit.boite(g, Vector3(lx, ht, 0.35), Transform3D(b, Vector3(c.x, sol + ht * 0.5, c.z) + av * (lz * 0.5)), "crepi")
		RemonteeKit.boite(g, Vector3(lx + 1.2, 0.3, lz + 1.6), Transform3D(b, Vector3(c.x, sol + ht + 0.15, c.z)), "toit_noir")
		RemonteeKit.boite(g, Vector3(lx, 0.4, lz), Transform3D(b, Vector3(c.x, sol - 0.2 + 0.05, c.z)), "beton")
		# plancher de la halle au niveau des rails, fendu dans l'axe (les câbles et le haut de la poulie y passent)
		for sx3 in [-1.0, 1.0]:
			RemonteeKit.boite(g, Vector3((lx - 0.8) * 0.5, 0.25, lz + 2.0), Transform3D(b, xf.origin + av * 8.0 + b.x * (sx3 * (lx + 0.8) * 0.25) + Vector3(0, -0.175, 0)), "beton")
		# bandeau de bois sous le toit, côté voie
		RemonteeKit.boite(g, Vector3(lx, 1.2, 0.2), Transform3D(b, Vector3(c.x, sol + ht - 0.6, c.z) - av * (lz * 0.5)), "bois_meleze")
		if amont:
			# poulie motrice (Ø 4 m, axe horizontal en travers) : les deux brins y montent, vus par la façade ouverte
			var piv: Node3D = Node3D.new()
			piv.name = "PoulieMotrice"
			piv.transform = Transform3D(b * Basis(Vector3.BACK, PI * 0.5), xf.origin + av * 6.0 + Vector3(0, 0.2, 0))
			g.add_child(piv)
			RemonteeKit.cylindre(piv, 2.0, 2.0, 0.30, Transform3D.IDENTITY, "bleu_poulie_funi", 28)
			for k in range(5):
				RemonteeKit.boite(piv, Vector3(3.6, 0.34, 0.16), Transform3D(Basis(Vector3.UP, PI * float(k) / 5.0), Vector3.ZERO), "bleu_poulie_funi")
			MeshMerge.merge(piv, [], "Poulie")
			_roues_mach.append([piv, 1.0 / 2.0, 0.0])        # (rad par mètre de câble : rayon de 2 m)
			for sx2 in [-1.0, 1.0]:
				RemonteeKit.boite(g, Vector3(0.5, 2.6, 0.9), Transform3D(b, xf.origin + av * 6.0 + b.x * (sx2 * 0.7) + Vector3(0, -1.1, 0)), "bleu_reducteur")
	var garder: Array = []
	for e in _roues_mach:
		garder.append(e[0])
	MeshMerge.merge(g, garder, "Batiments")


# --- câble inférieur -----------------------------------------------------------------------------------------------

const NUANCEUR_BRIN: String = """
shader_type spatial;
render_mode cull_disabled;
uniform float s_max = 0.0;
varying float vs;
void vertex() { vs = UV.x; }
void fragment() {
	if (vs > s_max) { discard; }
	ALBEDO = vec3(0.20, 0.20, 0.21);
	METALLIC = 0.8;
	ROUGHNESS = 0.5;
}
"""


## Câble inférieur (du bout aval de chaque rame à la poulie de tension de la gare aval) : un maillage par brin, dans la
## gorge des galets de son côté (là où court le tracteur au-dessus de la rame), coupé au droit de l'attache par le
## nuanceur (s_max).
func _cables_inferieurs() -> void:
	_cable_bas.clear()
	var r: float = float(reglage("diametre_inferieur", 46.0)) * 0.0005
	var dy: float = r - voie_pn.cable_radius
	var sh: Shader = Shader.new()
	sh.code = NUANCEUR_BRIN
	var s_fin: float = s_de_d(longueur_h())
	for i in range(2):
		var cote: int = -1 if i == 0 else 1
		var st: SurfaceTool = SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var prec: Array = []
		var s: float = 0.5
		while s < s_fin:
			var xf: Transform3D = tunnel_pn.transform_at(s)
			var c: Vector3 = voie_pn.strand_point(cote, s) + xf.basis.y * dy
			var an: Array = [c + xf.basis.x * r, c + xf.basis.y * r, c - xf.basis.x * r, c - xf.basis.y * r]
			if not prec.is_empty():
				for q in range(4):
					var q2: int = (q + 1) % 4
					st.set_uv(Vector2(s - 4.0, 0.0)); st.add_vertex(prec[q])
					st.set_uv(Vector2(s, 0.0)); st.add_vertex(an[q])
					st.set_uv(Vector2(s, 0.0)); st.add_vertex(an[q2])
					st.set_uv(Vector2(s - 4.0, 0.0)); st.add_vertex(prec[q])
					st.set_uv(Vector2(s, 0.0)); st.add_vertex(an[q2])
					st.set_uv(Vector2(s - 4.0, 0.0)); st.add_vertex(prec[q2])
			prec = an
			s += 4.0
		var m: ShaderMaterial = ShaderMaterial.new()
		m.shader = sh
		var mi: MeshInstance3D = _poser_maillage(st, m, "CableInferieur%d" % i)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_cable_bas.append(m)


func _refaire_cables() -> void:
	pass


func _maj_voie_pn(delta: float) -> void:
	if voie_pn == null or _s_par_m.is_empty() or _vehicules.size() < 2:
		return
	var s0: float = s_de_d(_vehicules[0][1])
	var s1: float = s_de_d(_vehicules[1][1])
	voie_pn.update_cable_visibility(s0, s1)
	voie_pn.update_cable_phase(s0, s1, -1.0)
	if _cable_bas.size() == 2:
		voie_pn.retour_jusqua[-1] = s0 - r_demi_l
		voie_pn.retour_jusqua[1] = s1 - r_demi_l
	# (sans câble inférieur — Capucin : sous la voiture, rien ne porte sur les galets ; ils tournaient quand même, retour
	# d'utilisateur du 01/01/2027)
	if _cable_bas.size() == 2:
		(_cable_bas[0] as ShaderMaterial).set_shader_parameter("s_max", s0 - r_demi_l)
		(_cable_bas[1] as ShaderMaterial).set_shader_parameter("s_max", s1 - r_demi_l)
	var s_cam: float = s0
	if _chantier != null or OS.get_thread_caller_id() != OS.get_main_thread_id():
		return
	var vp: Viewport = get_viewport()
	var cam: Camera3D = vp.get_camera_3d() if vp != null else null
	if cam != null and is_inside_tree():
		s_cam = s_de_u(u_de_point(to_local(cam.global_position)))
	voie_pn.update_galets_rames(s0, s1, s_cam, delta)


# --- rames ---------------------------------------------------------------------------------------------------------

func _placer(i: int) -> void:
	var v: Variant = _vehicules[i][0]
	var s: float = s_de_d(float(_vehicules[i][1]))
	var xs: Array = []
	for j in range(r_nb_voitures):
		xs.append(xf_voiture(s, i, j))
	var xr: Transform3D = xs[0] if r_nb_voitures == 1 else _repere((xs[0] as Transform3D).origin, (xs[r_nb_voitures - 1] as Transform3D).origin)
	v.transform = xr
	var inv: Transform3D = xr.affine_inverse()
	var rel: Array = []
	for j in range(r_nb_voitures):
		rel.append(inv * (xs[j] as Transform3D))
	if v.voitures.size() == r_nb_voitures:
		for j in range(r_nb_voitures):
			(v.voitures[j] as Node3D).transform = rel[j]
	var po: Vector2 = portes_rame(i)
	v.ouvrir_portes(po.x, po.y)
	v.tourner_roues(s)
	var monte: bool = (_v * (1.0 if i == 0 else -1.0)) > 0.05 or (absf(_v) <= 0.05 and float(_vehicules[i][1]) < longueur_h() * 0.5)
	var pf: int = exploitation().phares_force
	v.phares(monte, absf(_v) > 0.05 if pf < 0 else pf == 1)
	if collisions_actives and i < _corps.size() and _corps[i] != null and i < _formes_rame.size():
		(_corps[i][0] as Node3D).transform = xr
		var bouge: bool = _rel_prec.size() <= i
		if not bouge:
			for j in range(r_nb_voitures):
				if not (_rel_prec[i][j] as Transform3D).is_equal_approx(rel[j]):
					bouge = true
		for f in _formes_rame[i]:
			var cs: CollisionShape3D = f[0]
			if bouge:
				cs.transform = (rel[int(f[1])] as Transform3D) * (f[2] as Transform3D)
			if int(f[3]) != 0:
				cs.disabled = (po.x if int(f[3]) < 0 else po.y) > 0.5
		while _rel_prec.size() <= i:
			_rel_prec.append(rel)
		_rel_prec[i] = rel


func _corps_vehicule(i: int) -> void:
	var corps: StaticBody3D = StaticBody3D.new()
	corps.name = "Corps_%d" % i
	corps.collision_layer = 0 if construction_cachee else CollisionsJeu.COUCHE_VEHICULE
	corps.collision_mask = 0
	corps.set_meta("vehicule", corps)
	corps.set_meta("funival", true)
	corps.set_meta("rame_de_train", true)
	_enfant(corps)
	var portes: Array = []
	var formes: Array = []
	for j in range(r_nb_voitures):
		for f in _formes_voiture():
			var cs: CollisionShape3D = CollisionShape3D.new()
			var b: BoxShape3D = BoxShape3D.new()
			b.size = f[0]
			cs.shape = b
			corps.add_child(cs)
			formes.append([cs, j, f[1], int(f[2])])
			if int(f[2]) != 0:
				portes.append(cs)
	while _corps.size() < i:
		_corps.append(null)
	_corps.append([corps, portes])
	while _formes_rame.size() <= i:
		_formes_rame.append([])
	_formes_rame[i] = formes
	_rel_prec.clear()
	_placer(i)


## Voiture [rame, voiture, position dans la voiture] qui contient le point p (monde), [] sinon.
func voiture_contenant(p: Vector3, marge: float = 0.1) -> Array:
	if not pret:
		return []
	for k in range(_vehicules.size()):
		var v: Variant = _vehicules[k][0]
		for j in range(v.voitures.size()):
			var loc: Vector3 = (v.voitures[j] as Node3D).global_transform.affine_inverse() * p
			if absf(loc.x) < r_demi_largeur + marge and absf(loc.z) < r_l_voiture * 0.5 \
					and loc.y > 0.0 and loc.y < r_h_toit:
				return [k, j, loc]
	return []


func vehicule_contenant(p: Vector3) -> int:
	var r: Array = voiture_contenant(p)
	return -1 if r.is_empty() else int(r[0])


func skieur_dedans(p: Vector3) -> bool:
	return not voiture_contenant(p).is_empty()


func _skieur() -> CharacterBody3D:
	if not is_inside_tree():
		return null
	var mn: Node = get_tree().current_scene if get_tree().current_scene != null else get_tree().root.get_node_or_null("Main")
	var sk: Variant = mn.get("skieur") if mn != null else null
	return sk as CharacterBody3D if sk is CharacterBody3D else null


func _maj_corps_skieur() -> void:
	var cb: CharacterBody3D = _skieur()
	if cb != null:
		_garde_plancher(cb)


## Gare ou arrêt (indice) dont les quais contiennent p (monde), −1 sinon.
func gare_en(p: Vector3) -> int:
	if not pret or not is_inside_tree() or tunnel_pn == null:
		return -1
	var loc: Vector3 = global_transform.affine_inverse() * p
	var s: float = s_de_u(u_de_point(loc))
	for k in range(gares.size()):
		if absf(s - float(gares[k]["s"])) < r_demi_l + 10.0:
			var xf: Transform3D = xf_rail(s)
			var l2: Vector3 = xf.affine_inverse() * loc
			if absf(l2.x) < 9.0 and l2.y > -6.0 and l2.y < 8.0:
				return k
	return -1


func zone_gare(p: Vector3) -> bool:
	return gare_en(p) >= 0


func _skieur_marche_en_gare() -> bool:
	var cb: CharacterBody3D = _skieur()
	if cb == null or Vector2(cb.velocity.x, cb.velocity.z).length() < 0.3:
		return false
	return gare_en(cb.global_position) >= 0


func _skieur_dans_porte() -> bool:
	var cb: CharacterBody3D = _skieur()
	if cb == null or not cb.get("actif"):
		return false
	for e in _vehicules:
		for vt in e[0].voitures:
			var loc: Vector3 = (vt as Node3D).global_transform.affine_inverse() * cb.global_position
			if absf(loc.z) < r_l_voiture * 0.5 and absf(loc.x) > r_demi_largeur - 0.02 \
					and absf(loc.x) < r_demi_largeur + 0.75 and loc.y > -10.0 and loc.y < 4.0:
				return true
	return false


## À bord : le piéton a la rame pour support dès qu'elle roule, ne traverse jamais le plancher de son compartiment et
## reste entre ses cloisons et ses flancs (voir Funival._garde_plancher).
func _garde_plancher(cb: CharacterBody3D) -> void:
	if not collisions_actives or not cb.get("actif"):
		return
	var r: Array = voiture_contenant(cb.global_position, -0.02)
	if r.is_empty():
		return
	var i: int = int(r[0])
	if i >= _corps.size() or _corps[i] == null:
		return
	var v: Variant = _vehicules[i][0]
	var vt: Node3D = v.voitures[int(r[1])]
	var loc: Vector3 = r[2]
	var kc: int = compartiment(loc.z)
	var zc: float = _z_comp(kc)
	var y_pl: float = _y_plancher(loc.z)
	if loc.y < y_pl - 1.2 or loc.y > y_pl + 3.0:
		return
	var roule: bool = absf(_v) > 0.01
	var borne: bool = false
	var z_lim: float = r_l_comp * 0.5 - 0.22
	var x_lim: float = r_demi_largeur - 0.22
	if roule and absf(loc.z - zc) > z_lim:
		loc.z = zc + signf(loc.z - zc) * z_lim
		borne = true
	if ((roule and _phase == "route") or _portes_se_ferment()) and absf(loc.x) > x_lim:
		loc.x = signf(loc.x) * x_lim
		borne = true
	y_pl = _y_plancher(loc.z)
	if loc.y < y_pl - 0.25:
		loc.y = y_pl + 0.03
		borne = true
	if borne:
		loc.y = maxf(loc.y, y_pl + 0.03)
		cb.global_position = vt.global_transform * loc
		cb.velocity = Vector3.ZERO
	var corps: Node3D = _corps[i][0]
	if roule and cb.get("support") != corps:
		cb.set("support", corps)
		cb.set("_support_xf", corps.global_transform)


func _portes_se_ferment() -> bool:
	if _phase != "quai":
		return false
	if portes_manu:
		return _porte_cible <= 0.0 and _porte_anim < 1.0
	return _t_quai < T_FERMETURE + T_PORTES


func _collisions_funi() -> void:
	var corps: StaticBody3D = StaticBody3D.new()
	corps.name = "CollisionsLigne"
	corps.collision_layer = CollisionsJeu.COUCHE_DECOR
	corps.collision_mask = 0
	_enfant(corps)
	var boite := func(taille: Vector3, xf: Transform3D) -> void:
		var cs: CollisionShape3D = CollisionShape3D.new()
		var bx: BoxShape3D = BoxShape3D.new()
		bx.size = taille
		cs.shape = bx
		cs.transform = xf
		corps.add_child(cs)
	for g in gares:
		for f in _formes_gare(g):
			boite.call(f[0], f[1])
	# plateforme de la voie (on peut y marcher : dalle au niveau des rails), par tronçons de 12 m
	var s_fin: float = s_de_d(longueur_h())
	var s: float = 0.0
	while s < s_fin - 0.01:
		var s2: float = minf(s + 12.0, s_fin)
		var a: Transform3D = xf_rail(s)
		var b: Transform3D = xf_rail(s2)
		var xr: Transform3D = _repere(a.origin, b.origin)
		boite.call(Vector3(2.0 * maxf(_demi_plateforme(s), _demi_plateforme(s2)), 0.6, a.origin.distance_to(b.origin) + 0.2),
			Transform3D(xr.basis, xr.origin - xr.basis.y * 0.5))
		s = s2
	# butoirs et murs des bâtiments : le bout de la voie est fermé
	for amont in [false, true]:
		var xf: Transform3D = xf_rail(s_fin if amont else 0.0)
		var av: Vector3 = Vector3(-xf.basis.z.x, 0.0, -xf.basis.z.z).normalized() * (1.0 if amont else -1.0)
		var bb: Basis = Basis(av.cross(Vector3.UP), Vector3.UP, -av)
		boite.call(Vector3(2.2, 1.1, 0.8), Transform3D(bb, xf.origin + av * 0.6 + Vector3(0, 0.55, 0)))


# --- quais (appels communs des remontées : jeu, PNJ, bancs) -----------------------------------------------------------

## Point d'attente sur le quai (premier palier de la gare aval, dernier de la gare amont, côté droit), repère de la ligne.
func point_embarquement(aval: bool) -> Vector3:
	if gares.is_empty() or not (gares[0] as Dictionary).has("paliers"):
		return Vector3(2.5, y_voie(0.0 if aval else longueur_h()) + 1.2, 0.0 if aval else -longueur_h())
	var g: Dictionary = gares[0] if aval else gares[gares.size() - 1]
	var l: Array = g["paliers"][1]
	return (l[0] if aval else l[l.size() - 1])["p"] + Vector3(0, 0.05, 0)


func s_gare(aval: bool, x: float) -> float:
	return x if aval else longueur_h() - 30.0 + x


func longueur_zone(_aval: bool) -> float:
	return 30.0


func _point_cable(s: float) -> Array:
	if not _boucle.is_empty():
		return super._point_cable(s)
	var d: float = clampf(s, 0.0, longueur_h())
	return [Vector3(0.0, y_voie(d), -d), Vector3(0.0, pente_voie(d), -1.0)]


## Où déposer le piéton qui va prendre ce funiculaire : au pied de l'escalier du quai de droite de la gare aval (monde).
func depose_a_pied() -> Vector3:
	if gares.is_empty() or not (gares[0] as Dictionary).has("sortie"):
		return global_transform * Vector3(4.0, 0.0, 6.0)
	var pts: Array = gares[0]["sortie"][1]
	return global_transform * ((pts[pts.size() - 1] as Vector3) + Vector3(0, 0.1, 0))
