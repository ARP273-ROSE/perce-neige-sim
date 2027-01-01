extends RefCounted
## RangementCalcul (chargé par preload) : rangement des véhicules d'une boucle débrayable : cœur de calcul, sans scène ni ligne (tests : banc_rangement_calcul.gd).
## Conception : docs/FERMETURE_STATION.md.
##
## Tout est compté en TEMPS DE PARCOURS à vitesse nominale (s) : une place à `t` passe en `t` au bout de t secondes de
## marche, gares comprises (LigneRemontee._tab_s). Les places du câble (dents) y sont à écart constant, et une ligne qui
## tourne au régime r avance de r·dt : la durée d'un rangement ou d'une sortie sort donc de la vitesse et de
## l'espacement réels, rien n'est minuté.
##
## En gare, un véhicule rangé ou tenu a quitté le câble : il avance en MÈTRES (`geo`), à la vitesse du quai, sur des pneus ou
## une chaîne qui ne dépendent plus du câble, freine, et s'arrête contre celui de devant. Le câble, lui, ne ralentit pas.
## Une dent libre continue de tourner sans véhicule. Un véhicule est sur une dent, dans une FILE de gare (dessiné, à
## quai ou tassé dans le contour) ou au GARAGE (caché). Leur nombre ne change jamais.
## Tronçons enchaînés : une seule boucle, du bas du premier au haut du dernier ; le garage d'une gare intermédiaire a deux
## aiguillages (à la montée et à la descente), rangs 2 et suivants de `t_aig`, `garage` et `au_garage`.

enum {OUVERTE, DERNIERE, SE_VIDE, RANGE, ARRETEE, SORT_UN, REMET}
const NOMS: Array = ["ouverte", "derniere_montee", "se_vide", "range", "arretee", "sort_un", "remet"]
const T_DERNIERE: float = 120.0         # s, annonce de la dernière montée — ESTIMÉ
const T_SEUL: float = 300.0             # s sans joueur avant de rentrer la cabine sortie seule — ESTIMÉ

var T: float = 0.0                      # durée d'un tour (s)
var pas: float = 0.0                    # écart de deux dents (s)
var t_aig: Array = [0.0, 0.0]           # aiguillage du garage, gare aval puis amont
var fente: Array = [[], []]             # places de la file de chaque gare, de la tête vers la queue
var quai: Array = [[0.0, 0.0], [0.0, 0.0]]     # [centre, demi-durée] à quai, portes ouvertes
var garage: Array = [0, 0]              # places au garage de chaque gare
var t_sortie: Array = [-1.0, -1.0]      # aiguillage par où l'on ressort, s'il n'est pas celui de l'entrée (garage en boucle)
var sortie_prete: Array = [true, true]  # le premier de la file du garage est à l'aiguillage (GarageRail ; vrai sans dessin)
var une_sur_deux: Array = [false, false]   # garage qui ne prend qu'un véhicule sur deux, jusqu'à être plein ; l'autre range le reste
var _laisse: Array = [false, false]     # … le dernier est entré, le suivant passe
var _donne: Array = [true, true]        # remise en ligne par deux garages : celui-ci met ses véhicules sur le câble (_partager)
var contour: Array = [0, 0]             # places du contour utilisées pour ranger (0 : pas de rangement au contour)

# Gares en mètres (vides : une place à t secondes est à t mètres, et la vitesse vaut 1 — bancs)
var geo: Array = [[], []]               # par gare, temps de parcours (s, croissant) tous les PAS_GEO m depuis l'entrée
var vq: Array = [1.0, 1.0]              # m/s au quai
var v_cable: float = 0.0                # m/s, vitesse nominale en ligne
var x_libre: Array = [0.0, 0.0]         # fin du freinage normal, m : au-delà, un véhicule est à la vitesse du quai
var x_depart: Array = [INF, INF]        # place d'où la tête de file peut encore atteindre la vitesse du câble
var au_quai: Array = [999, 999]         # premières places de la file où l'on peut descendre
var t_charges: float = 0.0              # s après la fin de l'embarquement avant de ranger en gare
var tout_en_gare: bool = false          # les deux files prennent tous les véhicules : elles vont jusque dans les lanceurs

const PAS_GEO: float = 0.25
const A_QUAI: float = 0.5               # m/s², départ et arrêt sur les pneus du quai — ESTIMÉ
const A_LANCEUR: float = 1.5            # m/s², au plus, dans un lanceur ou un ralentisseur (1 à 1,5 dans les vraies gares)

var garde: Array = [1, 1]               # véhicules laissés en file à chaque bout quand le garage prend le reste

var plus_personne: bool = false         # plus aucun joueur dans la file : l'annonce s'écourte (T_ANNONCE)
const T_ANNONCE: float = 4.0            # s — ESTIMÉ

var etat: int = OUVERTE
var t_etat: float = 0.0
var dents: PackedFloat64Array = PackedFloat64Array()
var sur_dent: PackedInt32Array = PackedInt32Array()       # dent → véhicule, ou −1
var files: Array = [[], []]             # véhicules en file, tête d'abord
var au_garage: Array = [[], []]
var evts: Array = []                    # [nom, véhicule] du dernier pas
var arret_demande: bool = false
var _pos: Dictionary = {}               # véhicule en file → sa place (s)
var _px: Dictionary = {}                # véhicule en file → m depuis l'entrée de la gare
var _vx: Dictionary = {}                # … et sa vitesse (m/s)
var _elan: Dictionary = {}              # véhicule relancé → [gare, place (m), marche écoulée (s), durée (s), accélération]
var _parti: Array = [-1, -1]            # dernier véhicule relancé de chaque gare
var _en_file: bool = false              # le rangement en gare a commencé
var _tenir: Dictionary = {}             # véhicule → gare où il s'arrêtera à quai
var _a_lacher: Array = [0, 0]           # têtes de file à relancer
var _reste: float = -1.0                # marche restante avant l'arrêt choisi (s)


## places : temps de parcours de chaque véhicule (dans l'ordre des numéros).
func poser(places: PackedFloat64Array, tour: float) -> void:
	T = tour
	dents = places.duplicate()
	sur_dent = PackedInt32Array(range(places.size()))
	pas = T / maxf(1.0, places.size())
	files = [[], []]
	_vider_garages()
	_vider_files()
	_tenir.clear()
	_a_lacher = [0, 0]
	_reste = -1.0


func _vider_files() -> void:
	files = [[], []]
	for d in [_pos, _px, _vx, _elan]:
		(d as Dictionary).clear()
	_parti = [-1, -1]


# --- mètres et temps de parcours dans une gare --------------------------------------------------------------
func _t(g: int, x: float) -> float:
	var a: Array = geo[g]
	if a.is_empty():
		return fposmod(float(fente[g][0]) + x - 1000.0, T)
	var u: float = clampf(x / PAS_GEO, 0.0, a.size() - 1.001)
	return fposmod(lerpf(a[int(u)], a[int(u) + 1], u - int(u)), T)


## NAN hors de la gare.
func _x(g: int, t: float) -> float:
	var a: Array = geo[g]
	if a.is_empty():
		var d: float = _vers(fente[g][0], t)
		return 1000.0 + d if d > -60.0 and d < 12.0 else NAN
	var u: float = float(a[0]) + fposmod(t - float(a[0]), T)
	if u > float(a[-1]):
		return NAN
	var lo: int = 0
	var hi: int = a.size() - 1
	while hi - lo > 1:
		var m: int = (lo + hi) / 2
		if float(a[m]) <= u:
			lo = m
		else:
			hi = m
	return (lo + (u - float(a[lo])) / maxf(float(a[hi]) - float(a[lo]), 1e-6)) * PAS_GEO


## Vitesse du profil de la gare en x, le câble à sa vitesse nominale.
func _v_profil(g: int, x: float) -> float:
	var a: Array = geo[g]
	if a.is_empty():
		return vq[g]
	var k: int = clampi(int(x / PAS_GEO), 0, a.size() - 2)
	return PAS_GEO / maxf(float(a[k + 1]) - float(a[k]), 1e-6)


## Place r de la file, en mètres ; toute la file recule pour laisser à la tête la longueur de son lancement.
func _place_file(g: int, r: int) -> float:
	var x: float = _x(g, _fente(g, r))
	if etat == REMET or _a_lacher[g] > 0:
		x += minf(0.0, float(x_depart[g]) - _x(g, _fente(g, 0)))
	return x


func _vider_garages() -> void:
	au_garage = []
	for g in garage:
		au_garage.append([])


## Aiguillage par où le véhicule rangé est entré ; −1 s'il n'est pas au garage.
func aiguillage_de(i: int) -> int:
	for g in au_garage.size():
		if i in au_garage[g]:
			return g
	return -1


func places_garage() -> int:
	var n: int = 0
	for g in garage:
		n += int(g)
	return n


func nombre() -> int:
	return dents.size()


func en_ligne() -> int:
	var n: int = 0
	for i in sur_dent:
		n += int(i >= 0)
	return n


func ranges() -> int:
	return nombre() - en_ligne()


## Le véhicule est-il tenu par la gare ou le garage (le câble ne l'emmène pas) ?
func tenu(i: int) -> bool:
	return _pos.has(i) or _elan.has(i) or cache(i)


func cache(i: int) -> bool:
	return aiguillage_de(i) >= 0


## Place d'un véhicule en temps de parcours ; −1 au garage.
func place(i: int) -> float:
	if _pos.has(i):
		return _pos[i]
	if _elan.has(i):
		var e: Array = _elan[i]
		return _t(e[0], float(e[1]) + 0.5 * float(e[4]) * float(e[2]) * float(e[2]))
	var k: int = sur_dent.find(i)
	return dents[k] if k >= 0 else -1.0


func range_au_contour() -> bool:
	return contour[0] + contour[1] > 0


func sait_ranger() -> bool:
	return range_au_contour() or places_garage() > 0


## Le garage prend-il tout, sauf les deux véhicules gardés à quai ?
func tout_rentre() -> bool:
	return not range_au_contour() and places_garage() >= nombre() - int(garde[0]) - int(garde[1])


# --- ordres -----------------------------------------------------------------------------------------------
func aller(e: int) -> void:
	if e == etat:
		return
	etat = e
	t_etat = 0.0
	arret_demande = false
	_reste = -1.0
	_a_lacher = [0, 0]
	if e != RANGE and e != SE_VIDE:
		_tenir.clear()
	if e != RANGE:
		_en_file = false
	_laisse = [false, false]
	_donne = [false, false]
	_partager()
	if e == SORT_UN:
		for g in 2:
			_a_lacher[g] = 1 if not (files[g] as Array).is_empty() else 0
	evts.append([NOMS[e], -1])


func fermer() -> void:
	if etat == OUVERTE:
		aller(DERNIERE)
	elif etat == REMET or etat == SORT_UN:
		aller(SE_VIDE)


func rallumer() -> void:
	if etat != OUVERTE and etat != REMET:
		aller(REMET if ranges() > 0 else OUVERTE)


func sortir_un() -> void:
	if etat == ARRETEE:
		aller(SORT_UN)


# --- pas de calcul ----------------------------------------------------------------------------------------
## avance : marche du câble (s de parcours) ; dt : temps réel ; frein : marche pendant un arrêt normal demandé
## maintenant ; personne : quelqu'un en ligne ; occupes : véhicules où se trouve un joueur ; joueur : un joueur à bord
## ou sur un quai ; pleins : véhicules qui portent quelqu'un {numéro: vrai}. Rend vrai quand il faut demander l'arrêt du
## câble. L'embarquement fermé, chaque véhicule vide est rangé dès qu'il arrive : rien n'attend que la ligne soit vide.
func avancer(avance: float, dt: float, frein: float, personne: bool, occupes: Array = [], joueur: bool = false, pleins: Dictionary = {}) -> bool:
	evts.clear()
	t_etat += dt
	_pleins = pleins
	_occupes = occupes
	var calme: bool = _avancer_files(dt)
	_avancer_elans(avance)
	var immobile: bool = avance <= 0.0 and calme
	if avance > 0.0 and etat != ARRETEE or avance > 0.0 and ranges() > 0:
		_tourner(avance, occupes)
	match etat:
		DERNIERE:
			if t_etat >= (T_ANNONCE if plus_personne else T_DERNIERE):
				aller(SE_VIDE)
				_retenir(occupes)
		SE_VIDE:
			if not personne:
				var suite: bool = _en_file
				aller(RANGE)
				_en_file = suite
		RANGE:
			if arret_demande:
				if immobile:
					aller(ARRETEE)
			elif _finir(avance, frein, personne):
				arret_demande = true
				return true
		SORT_UN:
			if joueur or personne:
				t_etat = 0.0
			elif t_etat >= T_SEUL:
				aller(SE_VIDE)
		REMET:
			if ranges() == 0 and _elan.is_empty():
				aller(OUVERTE)
	return false


var _pleins: Dictionary = {}
var _occupes: Array = []                # véhicules où se trouve un joueur : une cabine s'arrête là où ses portes sont ouvertes
var cabines: bool = false


## La file avance sur les pneus ou la chaîne de la gare, chacun jusqu'à sa place, sans toucher celui de devant. Vrai si rien
## ne bouge plus.
func _avancer_files(dt: float) -> bool:
	var calme: bool = true
	for g in 2:
		var f: Array = files[g]
		var devant: float = INF
		if _parti[g] >= 0:                    # (celui qui vient de partir : pas plus vite que lui derrière)
			var xp: float = _x(g, place(_parti[g])) if not _pos.has(_parti[g]) and place(_parti[g]) >= 0.0 else NAN
			if is_nan(xp) or f.is_empty() or xp < float(_px[f[0]]):
				_parti[g] = -1
			else:
				devant = xp
		for r in f.size():
			var i: int = f[r]
			var x: float = _px[i]
			var but: float = _place_file(g, r)
			if cabines and i in _occupes:
				but = maxf(minf(but, _x(g, fposmod(float(quai[g][0]) + 0.5 * float(quai[g][1]), T))), minf(x, but))   # (portes ouvertes)
			var reste: float = but - x
			var a: float = A_QUAI if x > float(x_libre[g]) - 0.6 and but > float(x_libre[g]) else A_LANCEUR
			var vmax: float = minf(_v_profil(g, x), sqrt(2.0 * a * absf(reste))) if x < float(x_libre[g]) and reste > 0.0 else minf(vq[g], sqrt(2.0 * a * absf(reste)))
			var v: float = _vx[i]
			v = move_toward(v, signf(reste) * vmax, a * dt) if absf(v) < vmax else signf(reste) * vmax
			var x1: float = x + v * dt
			if absf(reste) < 0.004 or (but - x1) * reste < 0.0:
				x1 = but
				v = 0.0
			# (à la relance, celui de devant part d'abord : jamais plus près que le contact)
			if x1 > devant - _ecart_file(g, r) and x1 > x:
				x1 = maxf(x, minf(x1, devant - _ecart_file(g, r)))
			calme = calme and absf(x1 - x) < 1e-5
			_px[i] = x1
			_vx[i] = v
			_pos[i] = _t(g, x1)
			devant = x1
	return calme


## Mètres entre les places r − 1 et r de la file (plus dans le demi-tour qu'en ligne droite).
func _ecart_file(g: int, r: int) -> float:
	var f: Array = fente[g]
	var k: int = clampi(r, 1, maxi(f.size() - 1, 1))
	return _x(g, f[k - 1]) - _x(g, f[k]) if f.size() > 1 else 0.0


func _avancer_elans(avance: float) -> void:
	for i in _elan.keys():
		_elan[i][2] = float(_elan[i][2]) + avance
		if float(_elan[i][2]) >= float(_elan[i][3]):
			_elan.erase(i)
			evts.append(["lance", i])


## Un joueur resté dans sa cabine entre l'aiguillage et le quai quand le rangement commence : elle s'arrête à quai, et
## celles qui la suivent de près derrière elle, au lieu de le remmener pour un tour.
func _retenir(occupes: Array) -> void:
	if dents.is_empty() or not tout_rentre():
		return
	var inter: bool = garage.size() > 2
	for g in 2:
		var d_quai: float = fposmod(_fente(g, 0) - float(t_aig[g]), T)
		var loin: float = -1.0
		for i in occupes:
			var k: int = sur_dent.find(i)
			var d: float = fposmod(dents[k] - float(t_aig[g]), T) if k >= 0 else INF
			if (garage[g] > 0 or inter) and d < d_quai:
				loin = maxf(loin, d)
		var l: Array = []
		for k in dents.size():
			if sur_dent[k] >= 0 and fposmod(dents[k] - float(t_aig[g]), T) <= loin:
				l.append(sur_dent[k])
		if l.size() <= (fente[g] as Array).size():
			for i in l:
				_tenir[i] = g


## Faut-il demander l'arrêt maintenant ?
func _finir(avance: float, frein: float, personne: bool) -> bool:
	if personne:
		return false                    # (jamais d'arrêt avec quelqu'un en ligne)
	if en_ligne() == 0:
		return true
	if tout_en_gare:
		return false
	if range_au_contour():
		for g in 2:
			if contour[g] > 0 and _arrivees(g, frein + avance) >= contour[g] - (files[g] as Array).size():
				return true
		return false
	if tout_rentre():
		return false
	for g in garage.size():
		if (au_garage[g] as Array).size() < garage[g]:
			return false
	# le reste demeure sur le câble : on s'arrête quand chaque gare a un véhicule à quai
	if _reste >= 0.0:
		_reste -= avance
	if _reste < 0.0:
		_reste = choisir_arret(frein)
	return _reste <= frein + avance * 0.5


## Véhicules qui auront rejoint la file de la gare g après `marche` s.
func _arrivees(g: int, marche: float) -> int:
	var d: Array = []
	for k in dents.size():
		if sur_dent[k] >= 0:
			d.append(fposmod(float(fente[g][0]) - dents[k], T))
	d.sort()
	var n: int = 0
	var p: float = pas_file(g)
	for x in d:
		if x - ((files[g] as Array).size() + n) * p <= marche:
			n += 1
		else:
			break
	return n


func pas_file(g: int) -> float:
	var f: Array = fente[g]
	return float(f[0]) - float(f[1]) if f.size() > 1 else pas


func _fente(g: int, k: int) -> float:
	var f: Array = fente[g]
	# (un véhicule de plus que de places : derrière le dernier, pas dessus)
	return float(f[mini(k, f.size() - 1)]) - maxi(k - f.size() + 1, 0) * pas_file(g)


## Écart signé de a vers b (s), le plus court sur la boucle.
func _vers(a: float, b: float) -> float:
	return wrapf(b - a, -T * 0.5, T * 0.5)


func _passe(t0: float, avance: float, x: float) -> bool:
	var d: float = fposmod(x - t0, T)
	return d > 0.0 and d <= avance


## Véhicules sur le câble entre l'aiguillage de g et celui de l'autre gare, hors ceux qui vont s'arrêter.
func _troncon(g: int, sauf: int) -> int:
	var n: int = 0
	var l: float = fposmod(float(t_aig[1 - g]) - float(t_aig[g]), T)
	for k in dents.size():
		var i: int = sur_dent[k]
		if i >= 0 and i != sauf and not _tenir.has(i) and fposmod(dents[k] - float(t_aig[g]), T) < l:
			n += 1
	return n


## Véhicules qui manquent encore en file à la gare g.
func _manque(g: int) -> int:
	return int(garde[g]) - (files[g] as Array).size() - _tenir.values().count(g)


func _garde(g: int) -> bool:
	return not (files[g] as Array).is_empty() or g in _tenir.values()


func _tourner(avance: float, occupes: Array) -> void:
	var range_: bool = etat == RANGE or etat == SE_VIDE
	if tout_en_gare and range_ and not _en_file:
		_en_file = _peut_commencer()
	_partager()
	var arrivants: Array = []
	for k in dents.size():
		var t0: float = dents[k]
		var t1: float = fposmod(t0 + avance, T)
		dents[k] = t1
		for g in 2:
			if sur_dent[k] >= 0 and range_ and _passe(t0, avance, float(t_aig[g])):
				_aiguiller(k, g, occupes)
			elif sur_dent[k] < 0 and etat == REMET and not (au_garage[g] as Array).is_empty() \
					and _passe(t0, avance, _t_sort(g)) and _sortie_libre(g):
				# (garage en boucle : le premier rentré ressort le premier, comme sur un rail continu où l'on roule toujours en
				# marche avant — notre choix, aucun reportage ne donne l'ordre ; garage non dessiné : le dernier rentré)
				sur_dent[k] = (au_garage[g] as Array).pop_front() if dessine(g) else (au_garage[g] as Array).pop_back()
				evts.append(["ressort", sur_dent[k]])
			if sur_dent[k] >= 0 and not _elan.has(sur_dent[k]):
				var x: float = _x(g, t1)
				if not is_nan(x):
					arrivants.append([x, k, g])
			if sur_dent[k] < 0:
				_lacher(k, g, t0, avance)
		for g in range(2, garage.size()):
			if not _passe(t0, avance, float(t_aig[g])):
				continue
			if sur_dent[k] >= 0 and range_ and not _pleins.has(sur_dent[k]):
				_aiguiller_inter(k, g, occupes)
			elif sur_dent[k] < 0 and etat == REMET:
				# (même garage des deux côtés de la gare : il se vide par les deux)
				var d: Array = au_garage[g] if not (au_garage[g] as Array).is_empty() else au_garage[g ^ 1]
				if not d.is_empty():
					sur_dent[k] = d.pop_back()
					evts.append(["ressort", sur_dent[k]])
	# (le plus avancé d'abord : il se met devant dans la file)
	arrivants.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
	for e in arrivants:
		_joindre(e[1], e[2], e[0], avance)


## Garage dessiné, à rail continu : un véhicule occupé y va comme les autres, on en sort à pied.
func dessine(g: int) -> bool:
	return g < t_sortie.size() and float(t_sortie[g]) >= 0.0


func _t_sort(g: int) -> float:
	return float(t_sortie[g]) if float(t_sortie[g]) >= 0.0 else float(t_aig[g])


## Le séparateur de l'aiguillage : tant que des véhicules sont rangés au contour (gares où il en reste plusieurs), ils partent
## d'abord, et le premier du garage attend derrière l'aiguillage, hors de leur passage.
func _contour_vide(g: int) -> bool:
	return int(garde[g]) <= 1 or (files[g] as Array).is_empty()


## Rien d'arrêté sur le rail de la gare devant l'aiguillage de sortie (le contour se vide d'abord), et un véhicule prêt.
func _sortie_libre(g: int) -> bool:
	if float(t_sortie[g]) < 0.0:
		return true
	if not bool(_donne[g]) or not _contour_vide(g):
		return false
	var x: float = _x(g, _t_sort(g))
	for i in files[g]:
		if not is_nan(x) and float(_px[i]) > x - 3.0:
			return false
	return bool(sortie_prete[g])


## Deux garages à vider : chaque place vide du câble sert une fois, et celle qu'un garage remplit manque à l'autre quand elle
## y arrive. Un garage attend donc, pour commencer, que les places vides déjà en route vers l'autre lui suffisent : celui qui a
## le plus de véhicules n'est jamais arrêté, l'autre finit avant lui, et la remise en ligne dure le moins possible.
func _partager() -> void:
	if etat != REMET:
		return
	for g in 2:
		var h: int = 1 - g
		if bool(_donne[g]):
			continue
		_donne[g] = true
		if garage.size() > 2 or not dessine(g) or not dessine(h):
			continue
		var l: float = fposmod(_t_sort(h) - _t_sort(g), T)
		var vides: int = 0
		for k in dents.size():
			vides += int(sur_dent[k] < 0 and fposmod(dents[k] - _t_sort(g), T) < l)
		# (deux de marge : le temps que son premier véhicule vienne à l'aiguillage)
		_donne[g] = vides + 2 >= (au_garage[h] as Array).size() + (files[h] as Array).size()


## Temps de marche (s) avant que la prochaine place vide du câble passe à l'aiguillage de sortie.
func attente_sortie(g: int) -> float:
	var m: float = INF
	if not bool(_donne[g]) or not _contour_vide(g):
		return m
	for k in dents.size():
		if sur_dent[k] < 0:
			m = minf(m, fposmod(_t_sort(g) - dents[k], T))
	return m


## Rangement en gare : il commence quand tous ceux qui sont encore à bord trouveront une place où descendre. Les deux
## gares commencent ensemble, donc finissent ensemble ; avant, les véhicules passent.
func _peut_commencer() -> bool:
	if etat == SE_VIDE and t_etat < t_charges:
		return false                    # (les derniers embarqués sont encore en gare)
	for g in 2:
		if contour[g] == 0:
			continue
		var brin: float = fposmod(_fente(g, 0) - _fente(1 - g, 0), T)
		var n: int = 0
		var loin: float = 0.0
		for k in dents.size():
			var d: float = fposmod(_fente(g, 0) - dents[k], T)
			if sur_dent[k] >= 0 and _pleins.has(sur_dent[k]) and d < brin:
				loin = maxf(loin, d)
		for k in dents.size():
			n += int(sur_dent[k] >= 0 and fposmod(_fente(g, 0) - dents[k], T) <= loin)
		if n > int(au_quai[g]):
			return false
	return true


## Véhicules attendus à la gare g : sur le câble entre `t` et son quai, hors ceux qui s'arrêteront ailleurs.
func _viennent(t: float, g: int, sauf: int) -> bool:
	var l: float = fposmod(_fente(g, 0) - t, T)
	for k in dents.size():
		var i: int = sur_dent[k]
		if i >= 0 and i != sauf and not _tenir.has(i) and fposmod(dents[k] - t, T) < l:
			return true
	return false


## Véhicules entre le dernier aiguillage intermédiaire et celui de la gare g, sans compter `sauf`.
func _apres_inter(g: int, sauf: int) -> int:
	var l: float = T
	for j in range(2, garage.size()):
		l = minf(l, fposmod(float(t_aig[g]) - float(t_aig[j]), T))
	var n: int = 0
	for k in dents.size():
		var i: int = sur_dent[k]
		if i >= 0 and i != sauf and not _tenir.has(i) and fposmod(float(t_aig[g]) - dents[k], T) < l:
			n += 1
	return n


## Garage d'une gare intermédiaire : le véhicule y entre, sauf s'il est le seul à pouvoir garder la gare où il va.
func _aiguiller_inter(k: int, g: int, occupes: Array) -> void:
	var t: float = float(t_aig[g])
	var h: int = 0 if fposmod(_fente(0, 0) - t, T) < fposmod(_fente(1, 0) - t, T) else 1
	if sur_dent[k] in occupes or (au_garage[g] as Array).size() >= garage[g]:
		return
	if tout_rentre() and not _garde(h) and not _viennent(t, h, sur_dent[k]):
		return
	_rentrer(k, g)


## Le véhicule de la dent k est à l'aiguillage de la gare g : garage, quai, ou il passe.
func _aiguiller(k: int, g: int, occupes: Array) -> void:
	if range_au_contour():
		return
	var i: int = sur_dent[k]
	var h: int = 1 - g
	if not tout_rentre():
		if (i not in occupes or dessine(g)) and (au_garage[g] as Array).size() < garage[g]:
			_rentrer(k, g)
		return
	if garage.size() > 2:
		# (l'aiguillage d'avant n'envoie ici un véhicule que s'il manque : le dernier de ceux qui l'ont passé garde la gare)
		if i in occupes and not dessine(g) or _apres_inter(g, i) < _manque(g):
			_tenir[i] = g
		elif garage[g] > 0 and (_garde(h) or _viennent(float(t_aig[g]), h, i)):
			_rentrer(k, g)
		return
	var autres: int = 0
	for j in sur_dent:
		autres += int(j >= 0 and j != i and not _tenir.has(j))
	var viennent: int = _troncon(h, i) if garage[h] > 0 else autres - int(not _garde(h))
	if garage[g] == 0:
		if viennent < _manque(g):
			_tenir[i] = g
		return
	# personne n'ira garder l'autre gare après lui : il y va
	if not _garde(h) and _troncon(g, i) == 0 and (autres > 0 or _garde(g)) and i not in occupes:
		return
	# (joueur à bord et garage pas dessiné : la cabine l'attend à quai, portes ouvertes)
	if i in occupes and not dessine(g) or viennent < _manque(g):
		_tenir[i] = g
		return
	if (au_garage[g] as Array).size() < garage[g]:
		if bool(une_sur_deux[g]):
			# (quand il n'en vient plus que de quoi finir de remplir, tous)
			_laisse[g] = not bool(_laisse[g])
			if not bool(_laisse[g]) and viennent >= garage[g] - (au_garage[g] as Array).size() + _manque(g):
				return
		_rentrer(k, g)


func _rentrer(k: int, g: int) -> void:
	(au_garage[g] as Array).append(sur_dent[k])
	evts.append(["rentre", sur_dent[k]])
	sur_dent[k] = -1


## Le véhicule de la dent k, à x mètres de l'entrée de la gare g : lâché par le câble s'il doit s'arrêter là, ou s'il arrive
## derrière une file.
func _joindre(k: int, g: int, x: float, avance: float) -> void:
	var i: int = sur_dent[k]
	var f: Array = files[g]
	var au_rail: bool = _en_file and contour[g] > 0
	var arrete: bool = _tenir.get(i, -1) == g or au_rail or etat == RANGE and contour[g] > 0 and not tout_en_gare
	# (places de la file en amont de l'aiguillage du garage : la cabine y arrive avant qu'il ait décidé. Garage plein et file
	# incomplète, elle reste ; prise pour une cabine de passage, elle chassait la première et les dernières tournaient sans fin)
	if etat == RANGE and garage[g] > 0 and tout_rentre() and (au_garage[g] as Array).size() >= garage[g] and _manque(g) > 0:
		arrete = true
	if f.is_empty() and not arrete:
		return
	var but: float = _place_file(g, f.size())
	if not f.is_empty():
		but = minf(but, float(_px[f[-1]]) - _ecart_file(g, f.size()))
	var a: float = A_QUAI
	var lache: float = but - float(vq[g]) * float(vq[g]) / (2.0 * a)
	if lache < float(x_libre[g]) and not (geo[g] as Array).is_empty():
		lache = 0.0                         # (sa place est dans le ralentisseur : il y freine de lui-même)
	elif au_rail:
		lache = x_libre[g]
	if not (geo[g] as Array).is_empty():
		# (lâché au plus tard à l'entrée du lanceur : plus loin, sa place sur le câble serait passée trop tard pour emmener la
		# tête de la file, et la file ne se viderait jamais)
		lache = minf(lache, ((geo[g] as Array).size() - 1) * PAS_GEO - float(x_libre[g]) - 0.5)
	# (peu d'images par seconde : sa place peut tomber entre deux images)
	if arrete and x > but and x <= but + avance * _v_profil(g, x):
		x = but
	if x < lache or x > but + 0.02 or (f.is_empty() and x > lache + maxf(avance * _v_profil(g, x), 0.05) * 2.0 and not au_rail):
		return
	# (elle ne garde que sa part : la tête repart quand la file est pleine, ou quand il ne fait que passer)
	if not arrete or contour[g] > 0 and f.size() >= int(contour[g]):
		_a_lacher[g] += 1
	f.append(i)
	_px[i] = x
	_vx[i] = _v_profil(g, x)
	_pos[i] = _t(g, x)
	_tenir.erase(i)
	sur_dent[k] = -1
	evts.append(["a_quai", i])


## Une dent libre arrive sur la tête de la file : elle l'emmène s'il le faut. La tête part de l'arrêt un peu avant elle, et la
## rejoint à la vitesse du quai, ou au bout du lanceur à celle du câble.
func _lacher(k: int, g: int, t0: float, avance: float) -> void:
	var f: Array = files[g]
	if f.is_empty() or etat != REMET and _a_lacher[g] <= 0:
		return
	var i: int = f[0]
	var x: float = _px[i]
	if absf(x - _place_file(g, 0)) > 0.02:
		return
	var a: float = A_QUAI
	var v: float = vq[g]
	var bout: float = x + v * v / (2.0 * a)
	if not (geo[g] as Array).is_empty():
		var l: float = ((geo[g] as Array).size() - 1) * PAS_GEO
		if bout > l - float(x_libre[g]):
			v = v_cable
			bout = l
			a = v * v / (2.0 * maxf(l - x, 0.5))
	var duree: float = v / a
	if not _passe(t0, avance, fposmod(_t(g, bout) - duree, T)):
		return
	_a_lacher[g] = maxi(int(_a_lacher[g]) - 1, 0)
	f.pop_front()
	for d in [_pos, _px, _vx]:
		(d as Dictionary).erase(i)
	sur_dent[k] = i
	_parti[g] = i
	_elan[i] = [g, x, fposmod(dents[k] - (_t(g, bout) - duree), T), duree, a]
	evts.append(["part", i])


## Marche (s, au moins `mini_`) jusqu'à la première position où chaque gare a un véhicule à quai ; à défaut, la
## meilleure pour l'embarquement du bas. −1 : aucun véhicule sur le câble.
func choisir_arret(mini_: float) -> float:
	var best: float = -1.0
	var cout: float = INF
	var ds: Array = []
	for k in dents.size():
		if sur_dent[k] >= 0:
			ds.append(dents[k])
	for a in ds:
		for u in [0.0, 0.3, -0.3, 0.6, -0.6, 0.85, -0.85]:
			var x: float = mini_ + fposmod(float(quai[0][0]) + u * float(quai[0][1]) - a - mini_, T)
			var e: float = INF
			for b in ds:
				e = minf(e, absf(_vers(b + x, quai[1][0])))
			var c: float = absf(u) * 0.01 + maxf(e / maxf(float(quai[1][1]), 0.01) - 0.85, 0.0)
			# (à qualité égale, le plus tôt)
			c += x / T * 0.1
			if c < cout:
				cout = c
				best = x
	return best


## Véhicules à quai, portes ouvertes, dans la gare g.
func a_quai(g: int) -> int:
	var n: int = (files[g] as Array).size()
	for k in dents.size():
		if sur_dent[k] >= 0 and absf(_vers(dents[k], quai[g][0])) <= float(quai[g][1]):
			n += 1
	return n


## Temps restant (s, à vitesse nominale) avant que tout soit rangé (RANGE) ou ressorti (REMET), sans compter l'arrêt.
func duree_restante() -> float:
	if etat != RANGE and etat != REMET:
		return 0.0
	var c: RefCounted = copie()
	var t: float = 0.0
	while t < 3.0 * T:
		var fini: bool = c.avancer(0.25, 0.25, 0.0, false)
		t += 0.25
		if fini or c.etat != etat:
			return t
	return -1.0


func copie() -> RefCounted:
	var c: RefCounted = get_script().new()
	for p in ["T", "pas", "etat", "t_etat", "arret_demande", "_reste", "v_cable", "t_charges", "cabines", "tout_en_gare", "_en_file"]:
		c.set(p, get(p))
	for p in ["t_aig", "t_sortie", "fente", "quai", "garage", "contour", "dents", "sur_dent", "files", "au_garage", "garde", "_pos", "_tenir", "_a_lacher",
			"geo", "vq", "x_libre", "x_depart", "au_quai", "_px", "_vx", "_elan", "_parti", "_pleins", "une_sur_deux", "_laisse", "_donne"]:
		c.set(p, get(p).duplicate(true) if not get(p) is PackedFloat64Array and not get(p) is PackedInt32Array else get(p).duplicate())
	return c


# --- d'un coup (loin de tout joueur), et réseau -----------------------------------------------------------
## Pose directement l'état final : tout sur le câble (OUVERTE) ou rangé, un véhicule à quai à chaque bout (ARRETEE).
func poser_final(ferme: bool) -> void:
	var n: int = nombre()
	var t0: float = dents[0] if n > 0 else 0.0
	files = [[], []]
	_vider_garages()
	_vider_files()
	_tenir.clear()
	for k in n:
		dents[k] = fposmod(t0 + k * pas, T)
		sur_dent[k] = k
	aller(ARRETEE if ferme else OUVERTE)
	if not ferme:
		return
	if tout_rentre():
		var libres: Array = range(n)
		for g in 2:
			for _r in int(garde[g]):
				if not libres.is_empty():
					_mettre_en_file(libres.pop_front(), g)
		var g2: int = 0
		for i in libres:
			for _r in garage.size():
				g2 = (g2 + 1) % garage.size()
				if (au_garage[g2] as Array).size() < garage[g2]:
					break
			(au_garage[g2] as Array).append(i)
			sur_dent[sur_dent.find(i)] = -1
		return
	if range_au_contour():
		# (les plus proches de l'entrée d'abord, comme en vrai ; ceux qui restent en ligne sont hors des gares)
		for tour_ in maxi(contour[0], contour[1]):
			for g in 2:
				if tour_ < contour[g]:
					var k: int = _prochaine(g)
					if k >= 0:
						_mettre_en_file(sur_dent[k], g)
		return
	for g in garage.size():
		for _r in garage[g]:
			var k: int = _prochaine(g)
			if k >= 0:
				(au_garage[g] as Array).append(sur_dent[k])
				sur_dent[k] = -1
	var x: float = choisir_arret(0.0)
	for k in n:
		dents[k] = fposmod(dents[k] + maxf(x, 0.0), T)


func _prochaine(g: int) -> int:
	var best: int = -1
	var dm: float = INF
	for k in dents.size():
		if sur_dent[k] >= 0:
			var d: float = fposmod((float(fente[g][0]) if range_au_contour() else float(t_aig[g])) - dents[k], T)
			if d < dm:
				dm = d
				best = k
	return best


## Mêmes véhicules rangés aux mêmes places après un changement de marche (les temps de parcours ont changé, pas les mètres).
func garder_places(garages: Array, en_file: Array, px: Dictionary) -> void:
	var reste: Array = range(nombre())
	var t0: float = dents[0] if not dents.is_empty() else 0.0
	_vider_files()
	_tenir.clear()
	for k in nombre():
		dents[k] = fposmod(t0 + k * pas, T)
		sur_dent[k] = -1
	au_garage = garages
	files = en_file
	for l in garages:
		for i in l:
			reste.erase(i)
	for g in files.size():
		for i in files[g]:
			reste.erase(i)
			_px[i] = float(px.get(i, _x(g, _fente(g, (files[g] as Array).find(i)))))
			_pos[i] = _t(g, _px[i])
			_vx[i] = 0.0
	for i in reste:
		sur_dent[i] = i


func _mettre_en_file(i: int, g: int) -> void:
	_poser_en_file(i, g)
	sur_dent[sur_dent.find(i)] = -1


func _poser_en_file(i: int, g: int) -> void:
	_pos[i] = _fente(g, (files[g] as Array).size())
	_px[i] = _x(g, _pos[i])
	_vx[i] = 0.0
	(files[g] as Array).append(i)


## Dents libres et prises, en suites, depuis la première dent après l'origine : [sa place, longueurs alternées en
## commençant par des dents prises]. Les numéros des véhicules ne sont pas les mêmes d'un joueur à l'autre.
func suites() -> Array:
	var ordre: Array = range(dents.size())
	ordre.sort_custom(func(a: int, b: int) -> bool: return dents[a] < dents[b])
	var out: Array = [dents[ordre[0]] if not ordre.is_empty() else 0.0]
	var pris: bool = true
	var n: int = 0
	for k in ordre:
		if (sur_dent[k] >= 0) != pris:
			out.append(n)
			n = 0
			pris = not pris
		n += 1
	out.append(n)
	return out


const PAR_NOMBRE: int = 26               # places par nombre de places() : le relais garde trois décimales et 100 000 au plus


## Les mêmes dents une par une, 26 par nombre, tous négatifs : pour les rangements qui laissent trop de suites (une cabine sur deux).
func places() -> Array:
	var out: Array = []
	var ordre: Array = range(dents.size())
	ordre.sort_custom(func(a: int, b: int) -> bool: return dents[a] < dents[b])
	for d in range(0, ordre.size(), PAR_NOMBRE):
		var n: int = 0
		for j in mini(PAR_NOMBRE, ordre.size() - d):
			n |= int(sur_dent[ordre[d + j]] >= 0) << j
		out.append(-float(n + 1) / 1000.0)
	return out


## Suites (sans leur première place) lues dans ces nombres.
func suites_de_places(l: Array) -> Array:
	var out: Array = []
	var pris: bool = true
	var n: int = 0
	for k in mini(nombre(), l.size() * PAR_NOMBRE):
		if (((roundi(-float(l[k / PAR_NOMBRE]) * 1000.0) - 1) >> (k % PAR_NOMBRE)) & 1 == 1) != pris:
			out.append(n)
			n = 0
			pris = not pris
		n += 1
	out.append(n)
	return out


## Reprend la répartition d'un autre joueur (haut : véhicules au garage du haut × 2, + 1 si le dernier venu y est entré ; -1 : inconnu) ; faux si elle ne va pas avec cette ligne (rien n'est changé).
func reprendre(e: int, s: Array, n_files: Array, haut: int = -1) -> bool:
	var total: int = 0
	var pris: int = 0
	for j in range(1, s.size()):
		total += int(s[j])
		pris += int(s[j]) if j % 2 == 1 else 0
	if total != nombre() or total == 0 or pris + int(n_files[0]) + int(n_files[1]) > total:
		return false
	if pris + int(n_files[0]) + int(n_files[1]) < total and places_garage() == 0:
		return false
	files = [[], []]
	_vider_garages()
	_vider_files()
	_tenir.clear()
	var i: int = 0
	var k: int = 0
	for j in range(1, s.size()):
		for _r in int(s[j]):
			dents[k] = fposmod(float(s[0]) + k * pas, T)
			sur_dent[k] = -1
			if j % 2 == 1:
				sur_dent[k] = i
				i += 1
			k += 1
	for g in 2:
		for _r in int(n_files[g]):
			_poser_en_file(i, g)
			i += 1
	# (les garages dont le nombre de places est connu d'abord)
	var ordre: Array = range(garage.size()).filter(func(g: int) -> bool: return garage[g] > 0)
	ordre.sort_custom(func(a: int, b: int) -> bool: return garage[a] < garage[b])
	var r1: int = 0
	if haut >= 0 and garage.size() == 2:
		for _r in mini(haut / 2, mini(total - i, int(garage[1]))):
			(au_garage[1] as Array).append(i)
			i += 1
		if int(garage[0]) > 0:
			ordre = [0]
	while i < total:
		while r1 < ordre.size() - 1 and (au_garage[ordre[r1]] as Array).size() >= garage[ordre[r1]]:
			r1 += 1
		var g1: int = ordre[r1]
		(au_garage[g1] as Array).append(i)
		i += 1
	if e != etat:
		aller(e)
	if haut >= 0:
		_laisse[1] = haut % 2 == 1
	return true


## Contrôle (bancs) : "" si chaque véhicule est à une seule place et si aucun n'en touche un autre en gare.
func controle() -> String:
	var vus: Dictionary = {}
	for l in [Array(sur_dent).filter(func(i: int) -> bool: return i >= 0), files[0], files[1]] + au_garage:
		for i in l:
			if vus.has(i):
				return "véhicule %d en double" % i
			vus[i] = true
	if vus.size() != nombre():
		return "%d véhicules sur %d" % [vus.size(), nombre()]
	for g in 2:
		var l: Array = []                   # (tous ceux de la gare, à leur place réelle : en file, relancés, sur le câble)
		for i in nombre():
			if not cache(i):
				var x: float = _x(g, place(i))
				if not is_nan(x) and (not _pos.has(i) or i in files[g]):
					l.append([x, i])
		l.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
		# (jamais plus serrés que contact contre contact, ni que l'intervalle d'exploitation au quai)
		var mini_: float = pas * float(vq[g]) if (fente[g] as Array).size() > 1 else INF
		for r in range(1, (fente[g] as Array).size()):
			mini_ = minf(mini_, _ecart_file(g, r))
		for r in range(1, l.size()):
			if (files[g] as Array).size() > 0 and float(l[r][0]) - float(l[r - 1][0]) < mini_ * 0.9 and mini_ < INF:
				return "véhicules %d et %d l'un dans l'autre, gare %d (%.2f m)" % [l[r - 1][1], l[r][1], g, float(l[r][0]) - float(l[r - 1][0])]
	return ""
