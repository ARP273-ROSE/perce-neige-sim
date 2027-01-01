class_name LigneRemonteeTrace
extends Node3D
## Tracé d'une ligne de remontée, base de LigneRemontee (qui en hérite) : profil du terrain sous l'axe,
## chaînette du câble, têtes et hauteurs des pylônes (garde au sol, mesures, estimation, galets, balanciers,
## compressions du nez), courbe du câble entre les appuis (sabots 3S, raccords, retour libre, retour de
## téléski) et découpe de la construction en tranches. Les gares, les véhicules, la marche et l'affichage
## restent dans ligne_remontee.gd.
##
## Sorti de ligne_remontee.gd tel quel (aucune ligne de calcul changée) : le fichier approchait le plafond
## de taille d'un script du moteur. Les appels restent des appels de méthodes de la même instance.

var profil: PackedVector2Array = PackedVector2Array([Vector2(0, 0), Vector2(1500, 560)]):
	set(v):
		profil = v
		_profil_x = PackedFloat32Array()
		_ligne_moy = Vector2.ZERO
## Abscisses du profil (recherche par dichotomie dans terrain()).
var _profil_x: PackedFloat32Array = PackedFloat32Array()
var pylones: Array = []          # [{d, montee:[[n,"S"],…], descente:[…]}]
var voie: float = 6.1
var famille: String = "siege_doppelmayr_e98_6"
var espacement: float = 47.25
var sens_droite: bool = true
var H_CABLE_GARE: float = 3.9        # câble au-dessus du quai (selon le véhicule)
# câble ≥ terrain + GARDE en ligne : 5,0 m (6,5 jusqu'au 28/10/2026). Les
# hauteurs de pylônes mesurées dans les vidéos de la ligne (≤ 21 m partout)
# font passer les sièges bas : un siège 4 places pend à ~3,1 m sous le câble,
# skis ~0,9 m plus bas, et il reste ~1 m au-dessus du sol nu (IGN, sans neige)
const GARDE: float = 5.0
const L_GARE: float = 24.0            # du nez de gare à l'axe de la poulie (débrayable)
var l_gare: float = L_GARE


func teleski() -> bool:
	return famille.begins_with("perche")
## Chaînette : y = a·cosh((x − x0)/a) + c entre deux appuis, a = H / w
## (tension horizontale / poids linéique). Câble Ø 47 mm ≈ 8,6 kg/m ;
## véhicules (et passagers sur le brin montée) répartis à l'espacement.
var diametre_cable: float = 47.0      # mm
var _a_montee: float = 800.0          # paramètre de chaînette (m), brin chargé
var _a_descente: float = 1200.0       # brin à vide

var _tetes: Array = []          # hauteur (absolue locale) de la tête de chaque pylône
var _h_nez: Array = [0.0, 0.0]  # demi-longueur de la batterie de galets au nez [aval, amont]
## (Par dichotomie : le calcul des têtes des pylônes l'appelle des dizaines
## de milliers de fois — Leissières figeait l'image 0,1 s, banc du 27/10/2026.)
func terrain(d: float) -> float:
	var n: int = profil.size()
	if n == 0:
		return 0.0
	if d <= profil[0].x:
		return profil[0].y
	if _profil_x.size() != n:
		_profil_x.resize(n)
		for k in range(n):
			_profil_x[k] = profil[k].x
	var i: int = _premier_au_dela(_profil_x, profil, d)
	if i >= n:
		return profil[n - 1].y
	var a: Vector2 = profil[i - 1]
	var b: Vector2 = profil[i]
	return lerpf(a.y, b.y, (d - a.x) / maxf(b.x - a.x, 0.001))


## Premier indice i ≥ 1 tel que d ≤ pts[i].x (pts.size() s'il n'y en a pas),
## avec d > pts[0].x ; `xs` = abscisses de pts. La comparaison finale se fait
## en double, comme la recherche linéaire qu'elle remplace.
static func _premier_au_dela(xs: PackedFloat32Array, pts: PackedVector2Array, d: float) -> int:
	var n: int = pts.size()
	var i: int = clampi(xs.bsearch(d, true), 1, n)
	while i < n and d > pts[i].x:
		i += 1
	while i > 1 and d <= pts[i - 1].x:
		i -= 1
	return i


func longueur_h() -> float:
	return profil[profil.size() - 1].x


## Construction progressive (jeu, surtout la PWA) : on rend la main au
## moteur dès que l'image a consommé `budget_ms` — avant, les deux lignes se
## construisaient d'un bloc (2 s ici, beaucoup plus sur iPad) au premier
## passage en vue skieur, et l'écran restait figé (retour d'utilisateur, 23/10/2026).
## Hors progressif (bancs, captures) : tout d'un bloc, comme avant.
var progressif: bool = false
var budget_ms: float = 6.0
var _t_tranche: int = 0
## Banc de fluidité : durée de la plus longue tranche d'un seul tenant, par
## étape (la tranche finit à la pause qui porte le nom de l'étape).
static var mesurer_tranches: bool = false
static var tranches: Dictionary = {}       # étape → [pire durée (ms), famille]
var _t_mesure: int = 0


## Dernière étape passée (PerfManager : à quoi imputer une image longue). Écrite par les fils de construction et lue du fil
## principal : sous verrou — une chaîne écrite de deux fils à la fois est libérée deux fois (« double free or corruption
## (fasttop) » au chargement des 3 Vallées, 5 chargements sur 30, quand les câbles des croisements se calculaient sur
## les autres cœurs, 13/12/2026).
static var _derniere_etape: String = ""
static var _etape_verrou: Mutex = Mutex.new()
## Calcul de câble seul (cable_calcule, sur plusieurs fils à la fois) : ni étape notée, ni mesure, ni pause.
var _calcul_seul: bool = false


static func derniere_etape() -> String:
	_etape_verrou.lock()
	var e: String = _derniere_etape
	_etape_verrou.unlock()
	return e


func _pause(etape: String = "") -> void:
	if _calcul_seul:
		return
	_etape_verrou.lock()
	_derniere_etape = etape
	_etape_verrou.unlock()
	if _chantier != null:
		_pause_fil()
		return
	if mesurer_tranches:
		var now: int = Time.get_ticks_usec()
		var ms: float = (now - maxi(_t_mesure, _t_tranche)) / 1000.0
		var tr: Array = tranches.get(etape, [0.0, "", 0, 0.0])
		if ms > float(tr[0]):
			tr[0] = ms
			tr[1] = String(name)
		tr[2] = int(tr[2]) + 1
		tr[3] = float(tr[3]) + ms
		tranches[etape] = tr
		_t_mesure = now
	if not progressif:
		return
	if Time.get_ticks_usec() - _t_tranche > int(budget_ms * 1000.0):
		await _image_suivante()
		_t_tranche = Time.get_ticks_usec()
		_t_mesure = _t_tranche


## Construction par tranches sur le fil principal (sans écran, PWA) : on attend l'image suivante par un signal de
## la ligne, relayé de process_frame, et non process_frame lui-même — à la fermeture, _exit_tree le déclenche pour
## finir la chaîne d'un trait. Godot 4.6 laisse fuir les états d'une chaîne de coroutines imbriquées (2 niveaux et
## plus) suspendue quand son nœud est libéré ; ils gardent ligne_remontee.gd en vie après le nettoyage du moteur,
## et sa destruction à la sortie du processus plantait sous Windows (0xC0000005, bancs souterrain, pupitre… ;
## quitter pendant la construction d'une remontée, 3 fois sur 3 — 17/11/2026).
signal _tranche
func _image_suivante() -> void:
	var t: SceneTree = get_tree()
	if t == null:
		return
	if not t.process_frame.is_connected(_emettre_tranche):
		t.process_frame.connect(_emettre_tranche, CONNECT_ONE_SHOT)
	await _tranche


func _emettre_tranche() -> void:
	# (en différé : émis pendant l'émission du signal relayé, la reprise attendait de nouveau avant que la connexion
	# à un coup soit retirée — « already connected », et la coroutine restait en plan)
	_tranche.emit.call_deferred()


var _chantier: Node3D = null
## Sur l'autre fil : après FIL_US de travail dans une image, on attend la
## suivante. Les maillages et objets créés ici ne partent pas tout de suite au
## rendu : le fil principal exécute leurs ordres, tous d'un coup, au début de
## l'image suivante — sans ce frein, des images de 80 ms sur le PC (relevés
## du 28/10/2026 : ni scripts, ni physique, ni nœuds rattachés).
const FIL_US: int = 4000
var _abandon: bool = false
## Fermeture du jeu demandée : les fils de construction cessent d'attendre les images
## (le fil principal, lui, n'en produira plus) et finissent d'un trait.
static var fermeture: bool = false


func _pause_fil() -> void:
	if Time.get_ticks_usec() - _t_tranche < FIL_US:
		return
	var f0: int = Engine.get_process_frames()
	while Engine.get_process_frames() == f0 and not _abandon and not fermeture:
		OS.delay_msec(1)
	_t_tranche = Time.get_ticks_usec()


# --- géométrie du câble ---------------------------------------------------------

func _points_appui() -> Array:
	# [d, y] des points d'appui du câble : gare aval, têtes, gare amont
	# (la gare est prolongée jusqu'au milieu de la batterie du nez : c'est
	# là que se croisent l'horizontale de la gare et la pente de la ligne)
	var pts: Array = [[_h_nez[0], terrain(0.0) + H_CABLE_GARE]]
	for i in range(pylones.size()):
		pts.append([float(pylones[i]["d"]), _tetes[i]])
	var L: float = longueur_h()
	pts.append([L - _h_nez[1], terrain(L) + H_CABLE_GARE])
	return pts


## Paramètres de chaînette des deux brins. Tension horizontale ~300 kN pour
## un câble de 47 mm, à l'échelle de la section ; poids : câble + véhicules
## (+ 80 kg par place sur le brin montée), répartis à l'espacement.
func _parametres_chainette() -> void:
	var g: float = 9.81
	# téléskis : les fiches gardent souvent le 47 mm par défaut ; un câble de téléski fait 14-20 mm
	var d_c: float = 16.0 if teleski() and diametre_cable >= 30.0 else diametre_cable
	var w_cable: float = 0.0039 * d_c * d_c * g                            # N/m
	var places: int = places_tc() if places_tc() > 0 else VehiculeRemontee.DESCRIPTIONS.get(famille, ["", 6, ""])[1]
	if famille == "cabine_funitel":
		places = CabineFunitel.places(livree_ligne())
	var m_v: float = masse_vehicule()                                      # kg à vide, pince comprise
	var e: float = maxf(espacement, 8.0)
	var w_desc: float = w_cable + m_v * g / e
	# 70 % d'occupation en montée, comme le pendule et la puissance (audit du 14/11/2026 : 100 % ici)
	# (Funival : câble sur galets, géométrie calée telle quelle — inchangé)
	var occ: float = 1.0 if self is Funival else OCCUPATION
	# (téléski : la neige porte le skieur ; le câble ne reprend que la part verticale de la traction)
	var w_mont: float = w_desc + (CHARGE_TIRE if teleski() else 80.0) * places * occ * g / e
	var H: float = tension_h()
	if tricable():
		# les véhicules roulent sur les porteurs (57 mm, 2 par voie) ; leur poids est compté à part, en
		# charges ponctuelles (_charges_ponctuelles) : la chaînette ne porte que les câbles
		w_desc = 2.0 * 0.0039 * 57.0 * 57.0 * g
		w_mont = w_desc
	_a_montee = H / w_mont
	# (par-dessus une crête, chaque brin monte chargé d'un côté et redescend vide de l'autre : charge de référence partout)
	_a_descente = H / (w_mont if d_crete > 0.0 else w_desc)


## Masse d'un véhicule à vide (kg), pince ou chariot compris.
const CHARGE_TIRE: float = 25.0        # kg par skieur tiré : 220 à 370 N de traction moyenne calculée, à 45° (ESTIMÉ)
const OCCUPATION: float = 0.7          # passagers en montée, part des places : référence de la géométrie précalculée

## Réglages propres à l'appareil, lus dans les données de la station (DonneesStation, table REGLAGES : clé de la
## ligne → réglages) : tout ce qui distinguait un appareil d'un autre par un test sur son nom. Le moteur ne connaît
## que la valeur par défaut de la famille.
var reglages: Dictionary = {}


func reglage(cle: String, defaut: Variant) -> Variant:
	return reglages.get(cle, defaut)


## Places de la fiche d'une télécabine des stations de la porte (réglage « places_cabine », mis par la porte ; 0
## ailleurs : la caisse de la famille, VehiculeRemontee.places_cabine).
func places_tc() -> int:
	if not famille.begins_with("cabine") or famille in ["cabine_3s", "cabine_tph", "cabine_funitel"]:
		return 0
	return int(reglage("places_cabine", 0))


func masse_vehicule() -> float:
	if tricable():
		return 2950.0                       # Zeta du 3S (fiche technique)
	if famille == "cabine_funitel":
		return float(CabineFunitel.fiche(livree_ligne()).get("masse", 2500.0))
	if teleski():
		return 25.0                         # perche ou arbalète, enrouleur compris (175 kg avant)
	# (masse donnée pour la ligne : celle de la famille, 95 kg par place et 80 kg de pince, est celle d'un siège débrayable
	# à bulle ; un siège fixe à arceau en pèse le tiers, et la flèche en dépend)
	var m_l: float = float(reglage("masse_vehicule", 0.0))
	if m_l > 0.0:
		return m_l
	var places: int = VehiculeRemontee.DESCRIPTIONS.get(famille, ["", 6, ""])[1]
	return 850.0 if famille.begins_with("cabine") else 95.0 * places + 80.0


## Tension horizontale (N) du câble qui porte les véhicules : le tracteur,
## ou au 3S les deux porteurs d'une voie (ancrages fixes). Tension estimée : celle qui donne la flèche relevée
## au milieu de la grande portée, faute de valeur constructeur.
func tension_h() -> float:
	if tricable():
		return 1100000.0
	if teleski():
		return 30000.0                      # téléski : 20 à 40 kN (câble de 14-20 mm), flèche ~4 % sur 100 m
	# (tension d'un brin donnée pour la ligne : fiche, ou flèche relevée au laser)
	var h_l: float = float(reglage("tension_cable", 0.0))
	if h_l > 0.0:
		return h_l
	# (funitel : deux câbles par voie portent chaque cabine)
	return 300000.0 * pow(diametre_cable / 47.0, 2.0) * (2.0 if famille == "cabine_funitel" else 1.0)


## Hauteur de la chaînette de paramètre a passant par (x1, y1) et (x2, y2), en x.
static func chainette(x: float, x1: float, y1: float, x2: float, y2: float, a: float) -> float:
	var L: float = maxf(x2 - x1, 0.01)
	var sh: float = sinh(L / (2.0 * a))
	var xm: float = (x1 + x2) * 0.5 - a * asinh((y2 - y1) / (2.0 * a * maxf(sh, 1e-9)))
	var c: float = y1 - a * cosh((x1 - xm) / a)
	return a * cosh((x - xm) / a) + c


## Les deux constantes [xm, c] de la même chaînette, pour l'évaluer en
## plusieurs points d'une portée (y = a·cosh((x − xm)/a) + c) : mêmes calculs
## que chainette(), faits une fois par portée.
static func chainette_xm_c(x1: float, y1: float, x2: float, y2: float, a: float) -> Array:
	var L: float = maxf(x2 - x1, 0.01)
	var sh: float = sinh(L / (2.0 * a))
	var xm: float = (x1 + x2) * 0.5 - a * asinh((y2 - y1) / (2.0 * a * maxf(sh, 1e-9)))
	return [xm, y1 - a * cosh((x1 - xm) / a)]       # (double précision, pas un Vector2)


static var garde_pire_us: int = 0
const GARDE_VEHICULE: float = 4.8       # câble au-dessus du sol, au moins : siège ou cabine dégagés


func _calculer_tetes() -> void:
	_parametres_chainette()
	_tetes.clear()
	if teleski():
		await _tetes_teleski()
		return
	# géométrie calculée une fois pour toutes (outils/precalcul_geometrie.gd :
	# capacité des galets, garde au sol, mesures GPS, réglés ensemble) : le
	# jeu la reprend telle quelle (demande d'un utilisateur, 28/10/2026)
	# (hauteurs données pour une partie des pylônes seulement — registre ou fiche incomplets — : elles sont tenues comme
	# celles d'une ligne entièrement connue, les autres sont calculées entre elles ; avant, une seule hauteur manquante
	# les faisait toutes ignorer et la ligne repartait de 9 m avec ses galets par défaut : Mossettes, 10 à 14 m au
	# registre, montait à 25 m sur ses sept derniers pylônes, siège à 21-29 m du sol — audit du 12/12/2026)
	var mixte: bool = _hauteurs_mixtes()
	if not ignorer_precalcul and (mixte or _precalcul_complet()):
		for p in pylones:
			_tetes.append(terrain(float(p["d"])) + float(p.get("h", 9.0)))
		if mixte:
			_relever_inconnues()
		_bornes_tetes()
		# (relief affiché : le précalcul ne le connaît pas tout à fait, et les véhicules passaient sous la
		# neige entre deux pylônes, retour d'utilisateur, 04/11/2026 : P9-P10 des Pyramides)
		var t0_g: int = Time.get_ticks_usec()
		_garde_au_sol(true)
		garde_pire_us = maxi(garde_pire_us, Time.get_ticks_usec() - t0_g)
		_compressions_appuyees()
		_angles_minimaux(true)
		return
	# lignes relevées au GPS : chaque tête part de la hauteur MESURÉE du câble
	# au droit du pylône (siège mesuré + suspente) ; sinon 9 m
	for p in pylones:
		var dp: float = float(p["d"])
		var gm: float = _garde_mesuree(dp)
		_tetes.append(terrain(dp) + (maxf(gm + 1.0, 6.5) if gm > 0.0 else 9.0))
	if tricable() and not vaetvient():
		await _tetes_tricable()
		return
	_garde_au_sol()
	await _pause("têtes des pylônes")     # (Leissières : 0,15 s d'un bloc)
	for i in range(_tetes.size()):
		var t: float = terrain(float(pylones[i]["d"]))
		_tetes[i] = clampf(_tetes[i], t + 6.5, t + (90.0 if tricable() or vaetvient() else 32.0))
		if _compression(pylones[i]) and hauteurs_mesurees.is_empty():
			_tetes[i] = minf(_tetes[i], t + 6.5)       # point de départ bas pour l'ajustement
	if balanciers_estimes:
		_choisir_balanciers()
	# pylônes de COMPRESSION (balancier côté montée en C) : le câble doit y
	# passer SOUS les galets, la ligne y est concave — tête abaissée sous la
	# corde de ses voisins (sinon le câble décollerait des galets)
	for it2 in range(30):
		await _pause("têtes des pylônes")
		var bouge: bool = false
		var pts2: Array = _points_appui()
		for i in range(pylones.size()):
			if not _compression(pylones[i]):
				continue
			var a: Array = pts2[i]
			var b: Array = pts2[i + 2]
			var d: float = float(pylones[i]["d"])
			var corde: float = lerpf(a[1], b[1], (d - a[0]) / maxf(b[0] - a[0], 0.01))
			# (pylône de compression : tête à 4 m au moins — ceux de sortie de
			# gare sont bas, sinon la ligne y restait saillante)
			var t2: float = terrain(d) + 4.0
			if corde - 0.8 < t2:
				# le terrain empêche d'abaisser la tête. Ligne relevée au GPS : la
				# compression reste plus faible (relever les voisins les faisait
				# monter en cascade jusqu'au plafond de 36 m, 20 à 30 m au-dessus
				# des mesures — Merles, Tommeuses, Leissières, retour d'utilisateur
				# du 25/10/2026) ; sinon on relève la corde par le voisin
				if not hauteurs_mesurees.is_empty():
					_tetes[i] = maxf(minf(_tetes[i], corde - 0.8), t2)
					continue
				var manque: float = t2 + 0.8 - corde
				if i + 1 < pylones.size():
					_tetes[i + 1] += manque * (b[0] - a[0]) / maxf(d - a[0], 0.01)
				elif i > 0:
					_tetes[i - 1] += manque * (b[0] - a[0]) / maxf(b[0] - d, 0.01)
				bouge = true
				continue
			if _tetes[i] > corde - 0.8 + 0.05:
				_tetes[i] = corde - 0.8
				bouge = true
		if not bouge:
			break
	_porteurs_convexes()
	# garde au sol, compressions et porteurs s'influencent : on boucle jusqu'à
	# ce que les trois tiennent ensemble (abaisser une compression faisait
	# raser le sol au câble chargé de la portée voisine)
	for passe in range(8):
		await _pause("têtes des pylônes")
		var garde_bouge: bool = _garde_au_sol(true)
		_porteurs_convexes()
		if not await _capacite_galets() and not garde_bouge:
			break
	await _pause("têtes des pylônes")
	_ajuster_aux_mesures()
	_bornes_tetes()
	_compressions_appuyees()
	_angles_minimaux()
	# portée qui passe encore sous la garde, têtes au plafond de leur type : un pylône y manque (relevé incomplet) —
	# intercalé au pire endroit, puis tout est recalculé (PLAN DU 11/12, point 2 : « pylônes ajoutés si le survol mini
	# est impossible » ; audit des Portes du Soleil du 12/12 : câble chargé 0,6 à 7,6 m sous le sol aux Bochasses,
	# Grand Paradis, Têtes). Hauteurs calculées seulement ; pylône ESTIMÉ (« reconstitue »).
	if _pylones_ajoutes_garde < 3 and _intercaler_pour_garde():
		_pylones_ajoutes_garde += 1
		await _calculer_tetes()


var _pylones_ajoutes_garde: int = 0


## Ligne déduite des cartes (porte) : au moins un pylône de hauteur à calculer ou de galets à composer.
func _ligne_deduite() -> bool:
	for p in pylones:
		if bool((p as Dictionary).get("h_calcul", false)) or bool((p as Dictionary).get("compo_estimee", false)):
			return true
	return false


## Hauteurs connues pour une partie des pylônes, à calculer (h_calcul, posé par la porte) pour les autres. Seulement
## si les galets des pylônes de hauteur connue sont à composer : ceux d'une fiche posée sur des positions estimées ne
## vont pas avec les hauteurs d'un registre (Kumme P1-P2, compressions à la fiche, saillants au registre : essayé,
## 30° sur une compression) — ces lignes gardent le calcul d'ensemble.
func _hauteurs_mixtes() -> bool:
	if teleski() or tricable() or vaetvient():
		return false
	var donnees: int = 0
	var calculees: int = 0
	for p in pylones:
		if bool((p as Dictionary).get("h_calcul", false)):
			calculees += 1
		# (« pylones_bas » : une hauteur mesurée est tenue même quand les galets viennent d'une fiche ; un seul pylône
		# inconnu, ou intercalé pour la garde, faisait recalculer toute la ligne — Charlanon, 11,8 m mesurés, 15,2 posés)
		elif (p as Dictionary).has("h") and (bool((p as Dictionary).get("compo_estimee", false)) or _mesure(p)):
			donnees += 1
		else:
			return false
	return donnees > 0 and calculees > 0


## Ligne aux hauteurs mixtes : un pylône de hauteur inconnue part de 9 m et monte seul, jusqu'au plafond de son type,
## tant que l'une de ses deux portées passe sous la garde — avant que la garde d'ensemble (_garde_au_sol) ne relève
## aussi ses voisins de hauteur connue. Le réglage fin vient ensuite (_optimiser_estimee, eux seuls).
func _relever_inconnues() -> void:
	for it in range(60):
		var bouge: bool = false
		for i in range(pylones.size()):
			if not bool((pylones[i] as Dictionary).get("h_calcul", false)):
				continue
			var plafond: float = terrain(float(pylones[i]["d"])) + h_max_pylone(i)
			if _tetes[i] >= plafond - 0.01:
				continue
			var m: float = minf(_garde_portee(i), _garde_portee(i + 1))
			if m < -0.05:
				_tetes[i] = minf(_tetes[i] + minf(-m, 2.0), plafond)
				bouge = true
		if not bouge:
			break
const GARDE_MANQUE_AJOUT: float = 0.5     # (m) manque de garde à partir duquel un pylône est intercalé
const ECART_AJOUT: float = 25.0           # (m) d'un pylône ou d'un nez de gare, au moins
## Télésiège qui passe par-dessus une crête (TelesiegeCrete) : distance du sommet depuis la gare aval, < 0 ailleurs. Le
## câble y redescend à hauteur de quai, sur DEMI_CRETE m de part et d'autre, comme aux gares.
const DEMI_CRETE: float = 13.0
var d_crete: float = -1.0


## Distance de d à l'endroit le plus proche où le câble est à hauteur de quai (gares, sommet).
func _d_quai(d: float) -> float:
	var m: float = minf(d, longueur_h() - d)
	return m if d_crete <= 0.0 else minf(m, maxf(absf(d - d_crete) - DEMI_CRETE, 0.0))


const APPROCHE_GARE: float = 30.0         # (m) du nez : en deçà, le câble descend vers le quai, pas de garde à tenir


## Pylône intercalé là où le brin montée chargé passe le plus sous la garde ; vrai s'il en a posé un.
## `final` (LigneRemontee._construire_corps, une fois la ligne réglée) : le manque se relève sur le câble posé, tous les
## GARDE_PAS_FIN m et jusqu'à APPROCHE_GARE des nez — têtes au plafond, le câble passait sous la garde à 32 m de
## l'arrivée sans qu'un pylône soit posé (Suisses : 0,7 m sous les skis, audit du 12/12/2026) ; le pylône, lui, reste à
## ECART_AJOUT au moins d'un pylône et de l'emprise d'une gare. Il entre dans `cible`, les pylônes d'avant les nez.
func _intercaler_pour_garde(final: bool = false, cible: Array = []) -> bool:
	if tricable() or vaetvient() or teleski() or pylones.is_empty() or _tetes.size() != pylones.size() \
			or not _hauteurs_calculees():
		return false
	if not final:
		cible = pylones
	var pire: float = GARDE_MANQUE_AJOUT
	var d_pire: float = -1.0
	var L: float = longueur_h()
	if final:
		var xs: PackedFloat64Array = PackedFloat64Array([0.0])
		for p in cible:
			xs.append(float(p["d"]))
		xs.append(L)
		for i in range(xs.size() - 1):
			# (portée entre deux hauteurs mesurées : aucun pylône n'y manque)
			if (i == 0 or _mesure(cible[i - 1])) and (i == xs.size() - 2 or _mesure(cible[i])):
				continue
			var d_bas: float = maxf(xs[i] + ECART_AJOUT, l_gare + ECART_AJOUT)
			var d_haut: float = minf(xs[i + 1] - ECART_AJOUT, L - l_gare - ECART_AJOUT)
			if d_bas > d_haut:
				continue
			# (à moins de 10 m d'un pylône, c'est sa tête qui est en cause : un voisin n'y change rien)
			var d: float = maxf(xs[i] + 10.0, APPROCHE_GARE)
			while d <= minf(xs[i + 1] - 10.0, L - APPROCHE_GARE):
				var sol_f: float = maxf(terrain(d), maxf(_sol_ligne(voie * 0.5 + decalage_axe(d), -d), _sol_ligne(-voie * 0.5 + decalage_axe(d), -d)))
				var manque_f: float = sol_f + _garde_exigee(d) - _y_chainette(d, true)
				if manque_f > pire and _d_quai(d) >= APPROCHE_GARE:
					pire = manque_f
					d_pire = clampf(d, d_bas, d_haut)
				d += GARDE_PAS_FIN
	else:
		var pts: Array = _points_appui()
		for i in range(pts.size() - 1):
			var a: Array = pts[i]
			var b: Array = pts[i + 1]
			var a_p: float = _a_portee(a[0], a[1], b[0], b[1], true)
			var xc: Array = chainette_xm_c(a[0], a[1], b[0], b[1], a_p)
			for k in range(1, 24):
				var d: float = lerpf(a[0], b[0], float(k) / 24.0)
				if d < l_gare + ECART_AJOUT or d > L - l_gare - ECART_AJOUT:
					continue
				if d - float(a[0]) < ECART_AJOUT or float(b[0]) - d < ECART_AJOUT:
					continue
				var yc: float = a_p * cosh((d - float(xc[0])) / a_p) + float(xc[1])
				var sol: float = maxf(terrain(d), maxf(_sol_ligne(voie * 0.5 + decalage_axe(d), -d), _sol_ligne(-voie * 0.5 + decalage_axe(d), -d)))
				var manque: float = sol + _garde_exigee(d) - yc
				if manque > pire:
					pire = manque
					d_pire = d
	if d_pire < 0.0:
		return false
	var nv: Dictionary = {"d": d_pire, "montee": [[8, "S"]], "descente": [[6, "S"]], "compo_estimee": true,
		"h_calcul": true, "reconstitue": true, "k": -1}
	if (cible[0] as Dictionary).has("x"):
		nv["x"] = decalage_montee(d_pire)
	var j: int = 0
	while j < cible.size() and float(cible[j]["d"]) < d_pire:
		j += 1
	cible.insert(j, nv)
	print("[Pylônes] %s : pylône ESTIMÉ intercalé à d = %.0f m (câble chargé %.1f m sous la garde%s)" % [name, d_pire, pire, ", ligne réglée" if final else ""])
	return true


## Têtes précalculées présentes pour tous les pylônes.
static var ignorer_precalcul: bool = false        # (l'outil de précalcul part du calcul d'ici)


func _precalcul_complet() -> bool:
	if pylones.is_empty():
		return false
	for p in pylones:
		if not (p as Dictionary).has("h"):
			return false
	return true


## Hauteur maximale et étages des croisements (RemonteesDomaine._croisements).
## Altitude de l'origine de la ligne, posée par le domaine : le sol du relief chargé sous la gare aval.
var y_origine: float = 0.0
## Bouts de la ligne au sol, dans le monde [aval, amont] (x, z), donnés à la pose : la gare se bâtit hors du fil principal.
var bouts_monde: Array = []


## Hauteur des pylônes (sol → câble) par type d'appareil, quand la fiche n'en donne pas de mesurée (demande
## d'utilisateur du 26/11/2026 : « borne hauteur max/min des pylônes en fonction de chaque type de remontée, de la
## réglementation et de la réalité ») :
##   téléski 4–9 m : perche à portée du skieur (au-delà de 9 m au pylône, elle ne l'atteint plus) ;
##   télésiège fixe 5–18 m, débrayable 6–25 m : évacuation à la corde — siège à 15 m du sol au plus en règle
##   générale (EN 12929-1 / STRMTG), 25 m par exception, plus les 2 à 3 m de la suspente ; parcs réels : 8 à 20 m ;
##   télécabine 7–35 m (évacuation par treuil ; parcs réels 10 à 35 m) ; 3S, téléphériques : pas de borne (90 m).
## Minimum : garde du véhicule au-dessus de la neige damée. Une hauteur mesurée (h_min / h_max des données)
## l'emporte ; les pylônes de nez, calés sur le câble en gare, n'y sont pas soumis.
static func bornes_hauteur(fam: String) -> Vector2:
	if fam.begins_with("perche"):
		return Vector2(4.0, 9.0)
	if fam.begins_with("siege_fixe"):
		return Vector2(5.0, 18.0)
	if fam.begins_with("siege"):
		return Vector2(6.0, 25.0)
	if fam in ["cabine_3s", "cabine_tph", "cabine_funi", "cabine_funitel"]:
		return Vector2(10.0, 90.0)
	if fam.begins_with("cabine"):
		return Vector2(7.0, 35.0)
	return Vector2(6.0, 36.0)


func h_min_pylone(i: int) -> float:
	return float((pylones[i] as Dictionary).get("h_min", bornes_hauteur(famille).x))


func h_max_pylone(i: int) -> float:
	var p: Dictionary = pylones[i]
	if pylones_bas() and p.has("h") and not bool(p.get("h_calcul", false)):
		return float(p.get("h_max", maxf(float(p["h"]), bornes_hauteur(famille).y)))      # (hauteur mesurée au-dessus de la borne du type : gardée)
	return float(p.get("h_max", bornes_hauteur(famille).y))


## Réglage « pylones_bas » de la ligne : hauteurs mesurées tenues telles quelles, et, pour les autres pylônes, la tête la
## plus basse qui garde le véhicule chargé au-dessus du sol (retour d'utilisateur du 30/12/2026 : « le plus bas possible,
## faut pas que ça touche par terre »). Sans lui, _opt_cout_local cherche la ligne la plus lisse : il arrondit chaque
## changement de pente en montant les pylônes jusqu'au plafond du type.
func pylones_bas() -> bool:
	return bool(reglage("pylones_bas", false))


## Hauteur mesurée (photo de reportage, laser) d'une ligne « pylones_bas » : ni le raccord des gares ni les angles ne la
## changent ; la garde au sol ne la relève que de son incertitude (le relief du jeu s'écarte du terrain de 1 à 2 m là où
## une gare est terrassée). Si elle ne convient toujours pas, le banc d'audit le dit (cimes/banc_audit_pylones.gd).
const TOLERANCE_MESURE: float = 0.5       # (m) incertitude d'une hauteur relevée au laser


func _plafond_garde(i: int) -> float:
	return float(pylones[i]["h"]) + TOLERANCE_MESURE if hauteur_mesuree(i) else h_max_pylone(i)


func hauteur_mesuree(i: int) -> bool:
	return _mesure(pylones[i])


func _mesure(p: Dictionary) -> bool:
	return pylones_bas() and p.has("h") and not bool(p.get("h_calcul", false)) and not bool(p.get("reconstitue", false))


func _bornes_tetes() -> void:
	for i3 in range(_tetes.size()):
		var t3: float = terrain(float(pylones[i3]["d"]))
		_tetes[i3] = minf(_tetes[i3], t3 + (90.0 if tricable() or vaetvient() else h_max_pylone(i3)))
		# croisement : pylône à deux étages (RemonteesDomaine._croisements)
		var p3: Dictionary = pylones[i3]
		# altitude du câble donnée par une source : elle ne dépend pas du relief chargé
		if p3.has("alt_cable"):
			_tetes[i3] = float(p3["alt_cable"]) - y_origine
		_deniveles = _deniveles or p3.has("dy_voies")
		if p3.has("h_min") or p3.has("h_max"):
			_tetes[i3] = clampf(_tetes[i3], t3 + float(p3.get("h_min", 0.0)), t3 + float(p3.get("h_max", 999.0)))


## Téléski : câble à ~6 m aux pylônes, jamais à moins de 3,8 m de la trace
## (les perches qui redescendent ne doivent pas traîner dans la neige) ni à
## plus de 9 m aux pylônes (la perche n'atteindrait plus le skieur) —
## retour d'utilisateur, 25/10/2026 : le câble passait à 12 m.
const H_TELESKI: float = 6.0
const GARDE_TELESKI: float = 3.8
## Téléskis débrayables (perche_debrayable, Poma) : câble de montée à ~4,3 m de la neige au pylône 1 du
## Chardonnet (photo, échelle par la protection orange du fût), perche du skieur tiré ~4,2 m. La perche
## (TKD_REPOS = 3,25 m au repos, 5 m au plus, un seul coulissant) tient le skieur à recul_perche() derrière la pince :
## redressée sous un câble haut, en biais sous un câble bas. Têtes visées à H_TKD au-dessus du sol sous le brin de
## montée ; un pylône intercalé si le câble passe sous GARDE_TKD, ou (compression) au-dessus de PLAFOND_TKD dans un
## creux. Le relief à 25 m n'étant pas la piste damée, un plafond plus bas multipliait les pylônes (jusqu'à 2,5 fois
## le réel) : à 6,5 m, la perche n'atteint plus le skieur au-delà de ~5,9 m — il « décolle » dans les creux
## (17/11/2026 ; avant, câble jusqu'à 9 m et perche de 10,4 m).
const H_TKD: float = 4.6
const GARDE_TKD: float = 3.0
## Plafond : ce que la perche tirée à fond (5,97 m, plus l'attache) atteint sans se redresser contre le corps du skieur
## (TractionTeleski.COT_CONTACT, 51°), appui à 0,66 m : 5,6 m au lieu de 6,5 (essai du 21/12/2026).
const PLAFOND_TKD: float = 5.6
const MIN_TKD: float = 4.0
## Brin retour d'un TKD au-dessus de son sol : perche au repos (articulation et perche) et 0,3 m (3,6 m avant les
## perches allongées du 01/12/2026).
const GARDE_RETOUR_TKD: float = VehiculeRemontee.TKD_ATTACHE + VehiculeRemontee.TKD_REPOS + 0.3


func _h_teleski() -> float:
	return H_TKD if famille == "perche_debrayable" else H_TELESKI


func _plafond_teleski() -> float:
	return PLAFOND_TKD if famille == "perche_debrayable" else 9.0


## Plafond au droit de d : pour les TKD, il baisse avec la pente, le skieur tiré étant 4 m derrière la pince, donc plus bas.
func _plafond_tk(d: float) -> float:
	if famille != "perche_debrayable":
		return _plafond_teleski()
	return CouloirsTkd.plafond((sol_montee_tkd(d) - sol_montee_tkd(maxf(d - 4.0, 0.0))) / 4.0)


func _garde_teleski() -> float:
	return GARDE_TKD if famille == "perche_debrayable" else GARDE_TELESKI


func _tetes_teleski() -> void:
	_sol_tk.clear()
	_sol_m_tk.clear()
	# (TKD : aucun pylône intercalé, la trace damée terrassée tient le câble — retour d'utilisateur du 18/11/2026)
	var n_ajouts: int = 0 if famille == "perche_debrayable" else 6
	for ajout in range(n_ajouts + 1):
		if _tetes_de_la_trace():
			return
		await _relever_tetes_teleski()
		if ajout == n_ajouts:
			break               # (têtes refaites après le dernier pylône intercalé : autant de têtes que de pylônes)
		# là où le câble touche encore, têtes à 9 m — une cassure de pente sous
		# une gare, une bosse du relief entre deux pylônes —, on intercale le
		# pylône qui y serait (Signal, Combe Folle, Col du Palet) ; aussi sur les
		# lignes relevées : le relief n'y est pas celui de la trace damée, et le
		# câble passait à 2 m de la neige (Legettaz, Palet, retour d'utilisateur, 10/11/2026)
		var pts2: Array = _points_appui()
		# pires points de chaque portée — câble trop bas, et (TKD) trop haut au-dessus de la trace : creux du
		# relief où la perche n'atteindrait plus le skieur, d'où un pylône de compression —, du pire au moindre ;
		# on prend le premier qui n'est pas contre un pylône existant (en remettre un au même endroit ne change rien)
		var cands: Array = []
		for k in range(pts2.size() - 1):
			var r2: Array = _pire_portee_teleski(pts2[k], pts2[k + 1])
			# (TKD : 0,15 m sous la garde au plus, comme le banc des charges ; 0,3 laissait le câble à 2,8 m de la trace
			# au Signal 1 une fois les bosses rabotées, 17/11/2026)
			if r2[0] > (0.15 if famille == "perche_debrayable" else 0.3):
				cands.append([r2[0], r2[1], false])
			if famille == "perche_debrayable":
				var r3: Array = _trop_haut_portee_tkd(pts2[k], pts2[k + 1])
				if r3[0] > 0.3:
					cands.append([r3[0], r3[1], true])
		cands.sort_custom(func(x: Array, y: Array) -> bool: return float(x[0]) > float(y[0]))
		var pire: Array = [0.0, 0.0]
		var trop_haut: bool = false
		for c in cands:
			var libre: bool = true
			for p3 in pylones:
				if absf(float(p3["d"]) - float(c[1])) < 8.0:
					libre = false
					break
			if libre:
				pire = [c[0], c[1]]
				trop_haut = c[2]
				break
		if pire[1] <= 0.0:
			break
		var genre: String = "S"
		if trop_haut:
			genre = "C"
		var nv: Dictionary = {"d": pire[1], "montee": [[4, genre]], "descente": [[4, genre]], "reconstitue": true}
		# (ligne en virage : le pylône intercalé prend le décalage de l'axe à cet endroit, sinon decalage_montee
		# ne trouvait plus de "x" partout et toute la ligne revenait droite)
		if not pylones.is_empty() and (pylones[0] as Dictionary).has("x"):
			nv["x"] = decalage_montee(pire[1])
		var j: int = 0
		while j < pylones.size() and float(pylones[j]["d"]) < pire[1]:
			j += 1
		pylones.insert(j, nv)
	for i in range(_tetes.size()):
		var t: float = _base_tete_tk(float(pylones[i]["d"]))
		var pl: float = _plafond_tk(float(pylones[i]["d"]))
		_tetes[i] = clampf(_tetes[i], t + minf(MIN_TKD if famille == "perche_debrayable" else 4.5, pl), t + pl)


## Têtes des pylônes de téléski à _h_teleski() au-dessus du sol, relevées (jusqu'au plafond) là où le câble chargé
## passe sous la garde.
## TKD : têtes fixées par la trace damée, terrassée pour elles (CouloirsTkd.tete) ; false sans trace.
var tetes_trace: bool = false


func _tetes_de_la_trace() -> bool:
	tetes_trace = false
	if famille != "perche_debrayable" or not tete_trace.is_valid():
		return false
	_tetes.clear()
	for p in pylones:
		var y: float = tete_trace.call(-float(p["d"]))
		if is_nan(y):
			_tetes.clear()
			return false
		_tetes.append(y)
	tetes_trace = true
	return true


func _relever_tetes_teleski() -> void:
	_tetes.clear()
	for p in pylones:
		_tetes.append(_base_tete_tk(float(p["d"])) + minf(_h_teleski(), _plafond_tk(float(p["d"]))))
	for it in range(15):
		# (une pause par passe : jusqu'à 15 ms d'un bloc au Col du Palet, relevé du 12/11/2026)
		await _pause("têtes des pylônes")
		var bouge: bool = false
		var pts: Array = _points_appui()
		for k in range(pts.size() - 1):
			var r: Array = _pire_portee_teleski(pts[k], pts[k + 1])
			if r[0] > 0.05:
				for i in [k - 1, k]:
					if i >= 0 and i < _tetes.size():
						var plafond: float = _base_tete_tk(float(pylones[i]["d"])) + _plafond_tk(float(pylones[i]["d"]))
						if _tetes[i] < plafond - 0.01:
							_tetes[i] = minf(_tetes[i] + r[0] + 0.1, plafond)
							bouge = true
		if not bouge:
			break


## Base des têtes de téléski : le sol sous les deux brins pour les TKD (dévers, bourrelets), l'axe sinon.
## Recul du skieur tiré derrière la pince (m) : RemonteesDomaine.RECUL_PERCHE, sauf au TKD sous un câble haut —
## la perche à ressort, tirée à fond (5 m), se redresse et le skieur passe plus près sous la pince :
## √(L² − Δy²), Δy de la pince aux hanches (0,72 m au-dessus de la neige). Avec 2,2 m de recul, la perche
## n'atteignait plus un câble à plus de ~5,4 m ; ainsi jusqu'à ~5,9 m.
func recul_perche(y_pince: float, y_sol: float) -> float:
	if famille != "perche_debrayable":
		return RemonteesDomaine.RECUL_PERCHE
	var dy: float = y_pince - (y_sol + 0.72)
	var l: float = 3.25 * VehiculeRemontee.PERCHE_TKD_MAX - 0.05
	var r_haut: float = sqrt(maxf(l * l - dy * dy, 0.0))
	if r_haut < RemonteesDomaine.RECUL_PERCHE:
		return maxf(r_haut, 0.8)
	# (câble bas : la perche ne rentre pas sous sa longueur au repos, le skieur est tiré plus en biais)
	# (perche au repos mesurée de son articulation, TKD_ATTACHE sous la pince ; jusqu'à 3,8 m : perches allongées de
	# 0,63 m le 01/12/2026, l'assiette ne rejoignait plus les hanches sous un câble à 3,2 m — Combe Folle,
	# bench_charge_remontees)
	var l0: float = VehiculeRemontee.TKD_REPOS + 0.02
	var dya: float = dy - VehiculeRemontee.TKD_ATTACHE
	return clampf(sqrt(maxf(l0 * l0 - dya * dya, 0.0)), RemonteesDomaine.RECUL_PERCHE, 3.8)


func _base_tete_tk(d: float) -> float:
	return sol_montee_tkd(d) if famille == "perche_debrayable" else terrain(d)


## TKD : sol sous le brin de montée (où sont les skieurs tirés), mis en cache.
var _sol_m_tk: Dictionary = {}


func sol_montee_tkd(d: float) -> float:
	var s: Variant = _sol_m_tk.get(d)
	if s == null:
		# (sous le brin lui-même : decalage_montee — avec decalage_axe, nul depuis le retour droit du 3000, la ligne
		# mesurait le sol sur l'axe, 18 m à côté de la montée, et le câble passait à 0,5 m du sol : retour d'essai PWA
		# du 01/12/2026, « le câble à la montée est trop bas et touche par terre »)
		s = _sol_ligne(x_brin_en(d, true) + decalage_montee(d), -d)
		_sol_m_tk[d] = s
	return float(s)


## TKD : sol sous le brin de retour.
func _sol_retour_tkd(d: float) -> float:
	return _sol_ligne(x_brin_en(d, false) + decalage_descente(d) + decalage_axe(d), -d)


## TKD : [dépassement maxi du câble chargé au-dessus de PLAFOND_TKD (+0,2 m) du sol sous le brin de montée, d où il a lieu] sur une portée.
func _trop_haut_portee_tkd(a: Array, b: Array) -> Array:
	var pire: float = 0.0
	var dp: float = 0.0
	var n: int = maxi(16, int(absf(b[0] - a[0]) / 3.0))
	for j in range(1, n):
		var d: float = lerpf(a[0], b[0], float(j) / float(n))
		# (pas contre les gares : le câble y monte à la poulie et au magasin, par construction)
		if d < 12.0 or d > longueur_h() - 25.0:
			continue
		var e: float = chainette(d, a[0], a[1], b[0], b[1], _a_portee(a[0], a[1], b[0], b[1], true)) - sol_montee_tkd(d) - (PLAFOND_TKD + 0.2)
		if e > pire:
			pire = e
			dp = d
	return [pire, dp]


## [enfoncement maxi du câble chargé sous la garde, d où il a lieu] sur une
## portée de téléski entre deux appuis [d, y].
func _pire_portee_teleski(a: Array, b: Array) -> Array:
	var pire: float = 0.0
	var dp: float = 0.0
	# (tous les 3 m : 16 points par portée laissaient passer une bosse)
	# (TKD : tous les mètres, les crêtes du déblai de la trace damée sont étroites — 0,2 m manqués au Signal 1)
	var n: int = maxi(16, int(absf(b[0] - a[0]) / (1.0 if famille == "perche_debrayable" else 3.0)))
	for j in range(1, n):
		var d: float = lerpf(a[0], b[0], float(j) / float(n))
		var sol_g: float = _sol_teleski(d) + _garde_teleski()
		if famille == "perche_debrayable":
			# (montée au-dessus de son sol ; retour, DY_RETOUR_TKD plus haut, au-dessus du sien, perches repliées)
			sol_g = maxf(sol_montee_tkd(d) + GARDE_TKD, _sol_retour_tkd(d) + GARDE_RETOUR_TKD - DY_RETOUR_TKD)
		var e: float = sol_g - chainette(d, a[0], a[1], b[0], b[1], _a_portee(a[0], a[1], b[0], b[1], true))
		if e > pire:
			pire = e
			dp = d
	return [pire, dp]


## Sol sous les deux brins d'un téléski en d (le profil de l'axe ignore le dévers et le relief :
## le câble passait à 2 m de la neige à la Legettaz, retour d'utilisateur, 10/11/2026), mis en cache.
var _sol_tk: Dictionary = {}


func _sol_teleski(d: float) -> float:
	var s: Variant = _sol_tk.get(d)
	if s == null:
		# (téléski coudé : sous les brins réels, décalés de l'axe — sous l'axe droit, le sol du 3000 était pris jusqu'à
		# 21 m à côté du câble, hors de la trace damée, 18/11/2026)
		var dx: float = decalage_axe(d)
		s = maxf(terrain(d), maxf(_sol_ligne(voie * 0.5 + dx, -d), _sol_ligne(-voie * 0.5 + dx, -d)))
		_sol_tk[d] = s
	return float(s)


## Hauteur exigée du câble chargé au-dessus du sol en d : la mesure GPS où
## elle existe, sinon la garde réglementaire (réduite près des gares).
## Pylône de bout (_equilibrer_galets) : la hauteur GPS près d'une gare (±10 m) ne retient plus sa tête, seule la garde
## réelle du véhicule au sol compte.
var _garde_sol_seul: bool = false


func _garde_exigee(d: float) -> float:
	var gm: float = _garde_mesuree(d)
	var pres_gare: float = smoothstep(0.0, 40.0, _d_quai(d))
	if gm > 0.0 and _garde_sol_seul:
		return lerpf(H_CABLE_GARE - 0.5, GARDE_VEHICULE, pres_gare)
	if gm > 0.0:
		# (mesure GPS : jamais assez basse pour que le véhicule touche la neige)
		return maxf(gm, lerpf(H_CABLE_GARE - 0.5, GARDE_VEHICULE, pres_gare))
	# lignes sans hauteurs connues (stations déduites des cartes) : le bas du véhicule — skis, plancher — à 2,5 m au
	# moins du sol (EN 12929-1 § 7.3 : 2,5 m entre véhicule et obstacle hors piste, d'après une note de calcul de ligne
	# publiée) ; avec les 5 m de câble seuls, les skis d'un 6 places passaient à 1 m du rocher (retour d'utilisateur du
	# 11/12/2026 : « P13 de Rosaël, les skis passent à 20 cm du rocher »)
	var g: float = maxf(GARDE, H_CABLE_GARE + GARDE_SKIS) if _garde_skis else GARDE
	if _garde_skis and pylones_bas() and famille.begins_with("siege"):
		g += GARDE_OUVERT if _hauteurs_calculees() else GARDE_BALANCE
	return lerpf(H_CABLE_GARE - 0.5, g, pres_gare)


const GARDE_SKIS: float = 2.5
const GARDE_BALANCE: float = 0.3          # (m) de plus pour un siège qui se balance (0,2 rad : 0,2 m, et le dévers sous lui — ESTIMÉ)
const GARDE_OUVERT: float = 0.5           # (m) de plus pour un véhicule ouvert avec skieurs (EN 12929-1 § 6.3.6, canevas_remontees.json)
var _garde_skis_lu: int = -1


## (lignes déduites des cartes : hauteurs calculées, ou données par un registre avec des galets à composer — une
## hauteur donnée qui laisse le véhicule à moins de cela du relief chargé est relevée, elle aussi : hauteurs de
## structure d'un registre sur un relief à 25 m, Cases 0,3 m et Furggsattel 1,1 m sous les sièges, audit du 12/12/2026)
var _garde_skis: bool:
	get:
		if _garde_skis_lu < 0:
			_garde_skis_lu = 1 if balanciers_estimes and (not pulsee() or navette()) and (_hauteurs_calculees()
				or (_ligne_deduite() and not (teleski() or tricable() or vaetvient()))) else 0
		return _garde_skis_lu == 1


## Les têtes relevées pour la garde dépassaient la réalité (jusqu'à +14 m en
## médiane sur les traces GPS) : chaque pylône PORTEUR dont les deux portées
## ont de la marge est abaissé, tant que la ligne y reste saillante.
func _ajuster_aux_mesures() -> void:
	if hauteurs_mesurees.is_empty() or tricable() or vaetvient() or teleski():
		return
	for it in range(25):
		var bouge: bool = false
		for i in range(pylones.size()):
			if _compression(pylones[i]):
				continue
			var pts: Array = _points_appui()
			var marge: float = INF
			for sp in [[pts[i], pts[i + 1]], [pts[i + 1], pts[i + 2]]]:
				var a: Array = sp[0]
				var b: Array = sp[1]
				var a_p: float = _a_portee(a[0], a[1], b[0], b[1], true)
				var xc: Array = chainette_xm_c(a[0], a[1], b[0], b[1], a_p)
				var xm: float = xc[0]
				var cc: float = xc[1]
				for k in range(1, 16):
					var d: float = lerpf(a[0], b[0], float(k) / 16.0)
					var yc: float = a_p * cosh((d - xm) / a_p) + cc
					marge = minf(marge, yc - terrain(d) - _garde_exigee(d))
			if marge < 0.8:
				continue
			var t: float = terrain(float(pylones[i]["d"]))
			var h0: float = _tetes[i]
			_tetes[i] = maxf(h0 - (marge - 0.5) * 0.6, t + 6.0)
			if minf(deviation_pylone(i, true), deviation_pylone(i, false)) < DEVIATION_MIN \
					or maxf(deviation_pylone(i, true), deviation_pylone(i, false)) > _capacite(pylones[i])[0]:
				_tetes[i] = h0
			elif _tetes[i] < h0 - 0.05:
				bouge = true
		if not bouge:
			break


## Hauteur du skieur au-dessus du sol mesurée sur les traces GPS (montre
## barométrique, gps_hauteurs.py du dossier) : (d, hauteur), tranches de 20 m.
## Le câble doit être au moins aussi haut qu'en vrai — les pylônes étaient
## trop petits, le câble rentrait dans le sol (retour d'utilisateur, 25/10/2026).
var hauteurs_mesurees: PackedVector2Array = PackedVector2Array():
	set(v):
		hauteurs_mesurees = v
		_mesures_x = PackedFloat32Array()
var _mesures_x: PackedFloat32Array = PackedFloat32Array()
## Garde exigée par la mesure en d (0 hors des mesures) : hauteur mesurée du
## skieur + hauteur du câble au-dessus de lui, moins 1 m de marge (bruit).
func _garde_mesuree(d: float) -> float:
	var n: int = hauteurs_mesurees.size()
	if n == 0:
		return 0.0
	if d < hauteurs_mesurees[0].x or d > hauteurs_mesurees[n - 1].x:
		return 0.0
	if n < 2:
		return 0.0
	if _mesures_x.size() != n:
		_mesures_x.resize(n)
		for k0 in range(n):
			_mesures_x[k0] = hauteurs_mesurees[k0].x
	# (premier segment [a, b] avec a.x ≤ d ≤ b.x)
	var k: int = (_premier_au_dela(_mesures_x, hauteurs_mesurees, d) - 1) if d > hauteurs_mesurees[0].x else 0
	var a: Vector2 = hauteurs_mesurees[k]
	var b: Vector2 = hauteurs_mesurees[k + 1]
	if b.x - a.x > 45.0:
		return 0.0                  # trou dans les mesures
	var h: float = lerpf(a.y, b.y, (d - a.x) / maxf(b.x - a.x, 0.1))
	# (tolérance 3 m : altitude barométrique de la montre, ±3 m et en retard ;
	# 1 m jusqu'au 28/10/2026 — elle contredisait les hauteurs de pylônes
	# mesurées dans les vidéos de la ligne, au-dessus des ravins de Borsat)
	return h + (H_CABLE_GARE - 0.6) - 3.0


const GARDE_PAS_FIN: float = 2.0          # (m) pas du relevé de la garde, lignes aux hauteurs calculées
var _garde_fine: bool = false             # (dernière passe de la construction : LigneRemontee._construire_corps)


## Garde au sol du brin montée chargé : la ou les têtes de chaque portée
## trop basse sont relevées (pas les gares). `proteger_c` : une tête de
## compression n'est pas relevée (sa ligne doit rester creuse), c'est
## l'autre bout de la portée qui l'est. Renvoie vrai si une tête a bougé.
func _garde_au_sol(proteger_c: bool = false) -> bool:
	# (téléskis : leur garde et leur plafond sont ceux de _tetes_teleski ; celle des sièges relevait les pylônes des lignes
	# déduites des cartes jusqu'à 9 m, hors de portée des perches — essai du 21/12/2026)
	# (tricâble : _tetes_tricable, qui compte la cabine et sa flèche ; cette passe-ci repassait derrière et remontait le P3
	# de Jandri II de 74 à 90 m)
	if teleski() or (tricable() and not vaetvient() and _tetes_3s_faites):
		return false
	var a_bouge: bool = false
	# (sol et garde exigée aux points d'échantillonnage : ils ne dépendent que des abscisses des appuis, pas des
	# têtes — relevés une fois par portée, pas à chacune des 80 passes ; ~1 ms par appel au Vallon de l'Iseran)
	var seuils: Dictionary = {}
	# lignes aux hauteurs calculées, dernière passe (_garde_fine) : garde relevée tous les GARDE_PAS_FIN m (11 points
	# par portée, quelle que soit sa longueur, laissaient passer une bosse entre deux points : skis à 1,6-1,9 m du sol
	# au milieu de portées de 200 à 300 m, audit du 12/12/2026) et au droit de chaque pylône (dévers : le sol sous un
	# brin plus haut que sous l'axe) ; pas à l'approche des gares, où le câble descend vers le quai
	var fin: bool = _garde_fine and _garde_skis and not (teleski() or tricable() or vaetvient())
	var L_f: float = longueur_h()
	var bas_pylone: Dictionary = {}
	for it in range(80):
		var pts: Array = _points_appui()
		var change: bool = false
		if fin:
			for j in range(pylones.size()):
				if not (bool((pylones[j] as Dictionary).get("h_calcul", false)) or bool((pylones[j] as Dictionary).get("compo_estimee", false))) \
						or (j == 0 and _nez_par_pylone[0]) or (j == pylones.size() - 1 and _nez_par_pylone[1]):
					continue
				var dj: float = float(pylones[j]["d"])
				if _d_quai(dj) < APPROCHE_GARE:
					continue
				if not bas_pylone.has(j):
					bas_pylone[j] = maxf(terrain(dj), maxf(_sol_ligne(voie * 0.5 + decalage_axe(dj), -dj), _sol_ligne(-voie * 0.5 + decalage_axe(dj), -dj))) + _garde_exigee(dj)
				var hj: float = minf(float(bas_pylone[j]), maxf(terrain(dj) + _plafond_garde(j), _tetes[j]))
				if hj > _tetes[j] + 1e-4:
					_tetes[j] = hj
					change = true
					a_bouge = true
			if change:
				pts = _points_appui()
		for i in range(pts.size() - 1):
			var a: Array = pts[i]
			var b: Array = pts[i + 1]
			var pire: float = 0.0
			var a_p: float = _a_portee(a[0], a[1], b[0], b[1], true)
			var xc: Array = chainette_xm_c(a[0], a[1], b[0], b[1], a_p)
			var xm: float = xc[0]
			var cc: float = xc[1]
			var cle: Vector2i = Vector2i(i, 0)
			var sl: Array = seuils.get(cle, [])
			var n_f: int = clampi(int(ceil((float(b[0]) - float(a[0])) / GARDE_PAS_FIN)), 12, 240) if fin else 0
			if sl.is_empty() or float(sl[0]) != float(a[0]) or float(sl[1]) != float(b[0]):
				var g: PackedFloat64Array = PackedFloat64Array()
				for k0 in range(1, 12):
					var d0: float = lerpf(a[0], b[0], float(k0) / 12.0)
					# garde pleine en ligne, réduite près des gares où le câble
					# rejoint la hauteur du quai (sinon le dernier pylône était
					# relevé jusqu'à la butée de 32 m — retour d'utilisateur, 23/10/2026)
					# (sol réel sous les deux brins : le profil de l'axe ignore le dévers et le relief fin)
					g.append(maxf(terrain(d0), maxf(_sol_ligne(voie * 0.5 + decalage_axe(d0), -d0), _sol_ligne(-voie * 0.5 + decalage_axe(d0), -d0))) + _garde_exigee(d0))
				var g_f: PackedFloat64Array = PackedFloat64Array()
				for k0 in range(1, n_f):
					var d0: float = lerpf(a[0], b[0], float(k0) / float(n_f))
					if _d_quai(d0) < APPROCHE_GARE:
						g_f.append(-INF)
						continue
					g_f.append(maxf(terrain(d0), maxf(_sol_ligne(voie * 0.5 + decalage_axe(d0), -d0), _sol_ligne(-voie * 0.5 + decalage_axe(d0), -d0))) + _garde_exigee(d0))
				sl = [float(a[0]), float(b[0]), g, g_f]
				seuils[cle] = sl
			var gs: PackedFloat64Array = sl[2]
			for k in range(1, 12):
				var u: float = float(k) / 12.0
				var d: float = lerpf(a[0], b[0], u)
				# brin montée (chargé) : la flèche la plus forte
				var yc: float = a_p * cosh((d - xm) / a_p) + cc
				pire = maxf(pire, gs[k - 1] - yc)
			# (pire_fin : pour les têtes de hauteur calculée, ou donnée avec des galets à composer ; une hauteur donnée
			# avec les galets d'une fiche garde le relevé d'avant)
			var pire_fin: float = pire
			if fin:
				var gf: PackedFloat64Array = sl[3]
				for k in range(1, n_f):
					var d: float = lerpf(a[0], b[0], float(k) / float(n_f))
					pire_fin = maxf(pire_fin, gf[k - 1] - (a_p * cosh((d - xm) / a_p) + cc))
			if pire_fin > 0.05:
				var ga: bool = i > 0
				var dr: bool = i < pts.size() - 2
				if proteger_c and not ((ga and hauteur_mesuree(i - 1)) or (dr and hauteur_mesuree(i))):
					var ca: bool = ga and _compression(pylones[i - 1])
					var cd: bool = dr and _compression(pylones[i])
					if ca and dr and not cd:
						ga = false
					elif cd and ga and not ca:
						dr = false
				var f: float = 0.6 if (ga and dr) else 1.0
				var bouge: bool = false
				for j in ([i - 1] if ga else []) + ([i] if dr else []):
					# (hauteur maximale du pylône — mesurée, sinon celle de son type, bornes_hauteur — : pas au-delà ; retour d'utilisateur, 26/11/2026 :
					# Marais P2 relevé à 26 m pour la garde d'un sol qui monte dès la sortie de gare, réel ~10 m)
					var plafond: float = terrain(float(pylones[j]["d"])) + _plafond_garde(j)
					var pire_j: float = pire_fin if bool((pylones[j] as Dictionary).get("h_calcul", false)) or bool((pylones[j] as Dictionary).get("compo_estimee", false)) else pire
					if pire_j <= 0.05:
						continue
					var hn: float = minf(_tetes[j] + pire_j * f, maxf(plafond, _tetes[j]))
					if hn > _tetes[j] + 1e-4:
						_tetes[j] = hn
						bouge = true
				if bouge:
					change = true
					a_bouge = true
		if not change:
			break
	return a_bouge


## Tricâble (3S) sans hauteurs connues : les pylônes les plus bas qui laissent passer une cabine pleine. La garde des autres
## lignes ne regardait que les porteurs nus ; or la caisse pend à H_CABLE_GARE + CAISSE_3S sous eux, et la cabine les fait
## fléchir de P·a·b / (H·L) dans sa portée, 14 m au milieu de 1 200 m : au 3S des Grands Montets elle passait jusqu'à 8 m sous
## la neige (retour d'utilisateur du 01/01/2027). Contrôle : cimes/banc_garde_3s.gd.
const CAISSE_3S: float = 0.45          # du plancher au-dessous de la caisse — ESTIMÉ
const GARDE_3S: float = 4.0            # m sous la caisse en ligne : skieur debout, neige et balancement — ESTIMÉ
const GARDE_3S_GARE: Vector2 = Vector2(1.3, 1.5)      # m à 40 puis 100 m d'un quai, d'où la cabine part au ras du sol — ESTIMÉ
const TETE_3S: Vector2 = Vector2(12.0, 90.0)          # m, tête au-dessus du sol (la cabine doit passer le pied) — ESTIMÉ


var _tetes_3s_faites: bool = false


func _tetes_tricable() -> void:
	_tetes_3s_faites = true
	var n: int = pylones.size()
	var places: int = int(VehiculeRemontee.DESCRIPTIONS.get(famille, ["", 26, ""])[1])
	var poids: float = (masse_vehicule() + 80.0 * places) * 9.81
	# sol sous les deux voies et garde demandée, tous les 10 m (ne dépendent pas des têtes)
	var bas: PackedFloat64Array = PackedFloat64Array()
	var L: float = longueur_h()
	for k in range(int(L / 10.0) + 1):
		var d: float = float(k) * 10.0
		var q: float = _d_quai(d)
		var xa: float = decalage_axe(d)
		var sol: float = maxf(_sol_ligne(voie * 0.5 + xa, -d), _sol_ligne(-voie * 0.5 + xa, -d))
		# (près du quai, sol affiché seul et garde qui croît : 1 m de trop à 40 m de la gare d'arrivée levait de 7 m le dernier
		# pylône, 290 m plus bas, qui n'y peut presque rien — Jandri II montait à 87 m)
		if q > 100.0:
			sol = maxf(sol, terrain(d)) + GARDE_3S
		else:
			sol += lerpf(GARDE_3S_GARE.x, GARDE_3S_GARE.y, clampf((minf(q, minf(d, L - d)) - 40.0) / 60.0, 0.0, 1.0))
		# (à moins de 40 m d'un bout, la cabine est à la hauteur de la gare : aucun pylône n'y change rien)
		bas.append(-INF if minf(q, minf(d, L - d)) < 40.0 else sol + H_CABLE_GARE + CAISSE_3S)
	await _pause("têtes du tricâble : sol")
	# manque le plus fort de la portée i, et sa place (0 à son début, 1 à sa fin)
	var manque: Callable = func(i: int) -> Vector2:
		var pts: Array = _points_appui()
		var a: Array = pts[i]
		var b: Array = pts[i + 1]
		var ap: float = _a_portee(a[0], a[1], b[0], b[1], true)
		var xc: Array = chainette_xm_c(a[0], a[1], b[0], b[1], ap)
		var lp: float = maxf(float(b[0]) - float(a[0]), 1.0)
		var pire: Vector2 = Vector2(-INF, 0.5)
		for k in range(maxi(0, int(ceil(float(a[0]) / 10.0))), mini(bas.size() - 1, int(float(b[0]) / 10.0)) + 1):
			var d: float = float(k) * 10.0
			var m: float = bas[k] - (ap * cosh((d - float(xc[0])) / ap) + float(xc[1])) \
				+ poids * (d - float(a[0])) * (float(b[0]) - d) / (tension_h() * lp)
			if m > pire.x:
				pire = Vector2(m, (d - float(a[0])) / lp)
		return pire
	var borner: Callable = func(j: int, y: float) -> float:
		var t: float = terrain(float(pylones[j]["d"]))
		return clampf(y, t + TETE_3S.x, t + TETE_3S.y)
	for j in range(n):
		_tetes[j] = borner.call(j, _tetes[j])
	# relever les deux appuis de chaque portée trop basse, le plus proche du point bas davantage
	for _tour in range(120):
		var change: bool = false
		for i in range(n + 1):
			var m: Vector2 = manque.call(i)
			if m.x <= 0.05:
				continue
			for e in [[i - 1, 1.0 - m.y], [i, m.y]]:
				var j: int = e[0]
				if j < 0 or j >= n:
					continue
				var y: float = borner.call(j, _tetes[j] + m.x * maxf(float(e[1]), 0.15))
				if y > _tetes[j] + 0.01:
					_tetes[j] = y
					change = true
		if not change:
			break
	await _pause("têtes du tricâble : garde")
	# puis rabaisser chacun tant que ses deux portées passent : le plus bas possible
	for pas in [4.0, 1.0, 0.25]:
		for _tour in range(40):
			var change: bool = false
			for j in range(n):
				var avant: float = _tetes[j]
				var m0: float = maxf(maxf((manque.call(j) as Vector2).x, (manque.call(j + 1) as Vector2).x), 0.05)
				var y: float = borner.call(j, avant - float(pas))
				if y > avant - 0.01:
					continue
				_tetes[j] = y
				if maxf((manque.call(j) as Vector2).x, (manque.call(j + 1) as Vector2).x) > m0 + 1e-6:
					_tetes[j] = avant
				else:
					change = true
			if not change:
				break
	_bornes_tetes()


## Plus grand angle par galet (rad) des deux brins d'un pylône, comme l'audit le compte (cimes/banc_audit_pylones.gd).
func _angle_par_galet(i: int) -> float:
	var pire: float = 0.0
	for montee in [true, false]:
		var ns: int = 0
		var nc: int = 0
		for g in (pylones[i] as Dictionary).get("montee" if montee else "descente", []):
			var n: int = int(g[0]) if g[0] != null else 2
			match String(g[1]):
				"S": ns += n
				"C": nc += n
				_:
					ns += n / 2
					nc += n / 2
		var dv: float = deviation_pylone(i, montee)
		pire = maxf(pire, absf(dv) / float(maxi(nc if dv < 0.0 else ns, 1)))
	return pire


## Lignes aux hauteurs calculées, dernière passe (après le réglage d'ensemble, le partage des angles et la garde sous
## les skis, qui déplacent les têtes de quelques mètres) : une compression où un brin est redevenu saillant — le câble
## y décollait des galets (Chavanne P2, Mélèzes P1, Mont de la Chambre P1, audit du 12/12/2026 : gares relevées au
## niveau du relevé, sortie de gare à plat puis brin chargé qui redescend). En ligne, sa tête descend
## (_compressions_appuyees) ; au nez d'une gare elle reste à la hauteur du câble en gare et c'est le porteur voisin,
## s'il est de hauteur calculée, qui monte — sans le charger au-delà de ANGLE_GALET_MAX par galet s'il ne l'était pas.
const ANGLE_GALET_MAX: float = deg_to_rad(2.1)


func _compressions_finales() -> void:
	if tricable() or vaetvient() or teleski() or _tetes.size() != pylones.size() or not _hauteurs_calculees():
		return
	var n: int = pylones.size()
	for passe in range(3):
		var bouge: bool = false
		for i in range(n):
			var p: Dictionary = pylones[i]
			if p.has("alt_cable") or bool(p.get("croisement", false)):
				continue
			# (par brin : un pylône peut porter un brin et tenir l'autre dessous)
			var dev: float = -INF          # brins en compression : le plus saillant
			var dev_s: float = INF         # brins porteurs : le moins saillant
			for montee in [true, false]:
				var compo: Array = p.get("montee" if montee else "descente", [])
				if compo.size() != 1:
					continue
				if String(compo[0][1]) == "C":
					dev = maxf(dev, deviation_pylone(i, montee))
				elif String(compo[0][1]) == "S":
					dev_s = minf(dev_s, deviation_pylone(i, montee))
			if dev <= -DEVIATION_MIN * 0.4:
				continue
			var vise: float = minf(dev + DEVIATION_MIN * 0.6, dev_s - DEVIATION_MIN)
			if vise <= 0.0:
				continue
			var pts: Array = _points_appui()
			var d: float = float(p["d"])
			if not ((i == 0 and _nez_par_pylone[0]) or (i == n - 1 and _nez_par_pylone[1])):
				if not bool(p.get("h_calcul", false)):
					continue
				var a: float = maxf(d - float(pts[i][0]), 1.0)
				var b: float = maxf(float(pts[i + 2][0]) - d, 1.0)
				var h: float = maxf(_tetes[i] - vise / (1.0 / a + 1.0 / b), terrain(d) + 4.0)
				if h < _tetes[i] - 0.01:
					_tetes[i] = h
					bouge = true
				continue
			var j: int = i + 1 if i == 0 else i - 1
			if j < 0 or j >= n or j == i:
				continue
			var q: Dictionary = pylones[j]
			if not bool(q.get("h_calcul", false)) or _compression(q) or q.has("alt_cable") or bool(q.get("croisement", false)):
				continue
			var dj: float = float(q["d"])
			var h0: float = _tetes[j]
			var g0: float = _angle_par_galet(j)
			_tetes[j] = minf(h0 + vise * absf(dj - d), maxf(terrain(dj) + h_max_pylone(j), h0))
			if _tetes[j] < h0 + 0.01 or (not bool(q.get("compo_estimee", false)) and _angle_par_galet(j) > maxf(ANGLE_GALET_MAX, g0 + deg_to_rad(0.1))):
				_tetes[j] = h0
				continue
			bouge = true
		if not bouge:
			break
		_garde_au_sol(true)


## Survol d'une portée par le siège chargé (m au-dessus du profil de l'axe), comme l'audit le relève
## (cimes/banc_audit_pylones.gd) : [le plus haut, plus grande longueur d'un tenant au-dessus de SURVOL_REGLE].
const SURVOL_REGLE: float = 15.0          # (m) siège au-dessus du sol, règle générale (EN 12929-1 § 8.3)
const SURVOL_EXCEPTION: float = 25.0      # (m) sur une courte dépression…
const SURVOL_LONGUEUR: float = 100.0      # (m) …d'un tenant au plus


func _survol_portee(k: int) -> Vector2:
	var pts: Array = _points_appui()
	var a: Array = pts[k]
	var b: Array = pts[k + 1]
	var a_p: float = _a_portee(a[0], a[1], b[0], b[1], true)
	var xc: Array = chainette_xm_c(a[0], a[1], b[0], b[1], a_p)
	var haut: float = 0.0
	var tenant: float = 0.0
	var long_max: float = 0.0
	var x: float = float(a[0])
	while x < float(b[0]):
		var h: float = a_p * cosh((x - float(xc[0])) / a_p) + float(xc[1]) - H_CABLE_GARE - terrain(x)
		haut = maxf(haut, h)
		tenant = tenant + 2.0 if h > SURVOL_REGLE else 0.0
		long_max = maxf(long_max, tenant)
		x += 2.0
	return Vector2(haut, long_max)


## Plus petite marge (m) du brin chargé au-dessus de la garde sur la portée k, relevée tous les GARDE_PAS_FIN m, sol
## sous les deux brins compris ; rien à moins d'APPROCHE_GARE des gares (le câble y descend vers le quai).
func _marge_fine(k: int) -> float:
	var pts: Array = _points_appui()
	var a: Array = pts[k]
	var b: Array = pts[k + 1]
	var a_p: float = _a_portee(a[0], a[1], b[0], b[1], true)
	var xc: Array = chainette_xm_c(a[0], a[1], b[0], b[1], a_p)
	var L: float = longueur_h()
	var m: float = INF
	var x: float = float(a[0])
	while x <= float(b[0]):
		if _d_quai(x) >= APPROCHE_GARE:
			var sol: float = maxf(terrain(x), maxf(_sol_ligne(voie * 0.5 + decalage_axe(x), -x), _sol_ligne(-voie * 0.5 + decalage_axe(x), -x)))
			m = minf(m, a_p * cosh((x - float(xc[0])) / a_p) + float(xc[1]) - sol - _garde_exigee(x))
		x += GARDE_PAS_FIN
	return m


## Galets du pylône i hors de ce que l'audit admet : plus de ANGLE_GALET_MAX par galet, ou câble qui décolle de galets
## donnés par une fiche (des galets à composer suivent l'angle : seul leur nombre, 24 au plus, borne).
func _galets_en_defaut(i: int) -> bool:
	var p: Dictionary = pylones[i]
	if bool(p.get("compo_estimee", false)):
		return maxf(absf(deviation_pylone(i, true)), absf(deviation_pylone(i, false))) > 24.0 * DEV_PAR_GALET_S
	if _angle_par_galet(i) > ANGLE_GALET_MAX:
		return true
	for montee in [true, false]:
		var ns: int = 0
		var nc: int = 0
		for g in p.get("montee" if montee else "descente", []):
			var n: int = int(g[0]) if g[0] != null else 2
			match String(g[1]):
				"S": ns += n
				"C": nc += n
				_:
					ns += n / 2
					nc += n / 2
		var dv: float = deviation_pylone(i, montee)
		if (nc == 0 and dv < DEVIATION_MIN * 0.4) or (ns == 0 and dv > -DEVIATION_MIN * 0.4):
			return true
	return false


## Télésièges aux hauteurs calculées, dernière passe : une portée où le siège reste au-dessus de la règle (plus de
## SURVOL_EXCEPTION m, ou plus de SURVOL_REGLE m sur plus de SURVOL_LONGUEUR m d'un tenant) alors que ses pylônes
## peuvent descendre — le réglage d'ensemble pèse le survol contre les angles et laissait le siège à 16-24 m du sol sur
## des portées sans vallon (Chamossière P2, Morclan P4, Portette P8, audit du 12/12/2026). Ses deux pylônes, s'ils sont
## de hauteur calculée, descendent par pas de 0,5 m tant que la garde fine des portées voisines tient et qu'aucun
## pylône voisin ne sort de ce que ses galets portent ; rien n'est gardé si la portée ne rentre pas dans la règle
## (vallon réellement franchi, hauteurs données par un registre, galets d'une fiche déjà à leur limite).
func _survols_finaux() -> void:
	if not famille.begins_with("siege") or tricable() or vaetvient() or teleski() or _tetes.size() != pylones.size() \
			or not _hauteurs_calculees():
		return
	var n: int = pylones.size()
	for k in range(1, n + 1):
		var s0: Vector2 = _survol_portee(k)
		if s0.x <= SURVOL_EXCEPTION and s0.y <= SURVOL_LONGUEUR:
			continue
		var mobiles: Array = []
		for j in [k - 1, k]:
			if j < 0 or j >= n:
				continue
			var q: Dictionary = pylones[j]
			if bool(q.get("h_calcul", false)) and not q.has("alt_cable") and not bool(q.get("croisement", false)) \
					and not ((j == 0 and _nez_par_pylone[0]) or (j == n - 1 and _nez_par_pylone[1])):
				mobiles.append(j)
		if mobiles.is_empty():
			continue
		var avant: Array = _tetes.duplicate()
		var regle: bool = false
		for it in range(60):
			var meilleur: int = -1
			var s_m: Vector2 = _survol_portee(k)
			for j in mobiles:
				var h0: float = _tetes[j]
				var hn: float = maxf(h0 - 0.5, terrain(float(pylones[j]["d"])) + h_min_pylone(j))
				if hn > h0 - 0.01:
					continue
				var m0: Vector2 = Vector2(minf(_marge_fine(j), 0.0), minf(_marge_fine(j + 1), 0.0))
				var g0: Array = []
				for i in [j - 1, j, j + 1]:
					g0.append(i >= 0 and i < n and _galets_en_defaut(i))
				_tetes[j] = hn
				var bon: bool = _marge_fine(j) >= m0.x - 0.01 and _marge_fine(j + 1) >= m0.y - 0.01
				var r: int = 0
				for i in [j - 1, j, j + 1]:
					if bon and i >= 0 and i < n and not bool(g0[r]) and _galets_en_defaut(i):
						bon = false
					r += 1
				if bon:
					var s1: Vector2 = _survol_portee(k)
					if s1.y < s_m.y - 0.01 or (s1.y <= s_m.y + 0.01 and s1.x < s_m.x - 0.01):
						s_m = s1
						meilleur = j
				_tetes[j] = h0
			if meilleur < 0:
				break
			_tetes[meilleur] = maxf(_tetes[meilleur] - 0.5, terrain(float(pylones[meilleur]["d"])) + h_min_pylone(meilleur))
			if s_m.x <= SURVOL_EXCEPTION and s_m.y <= SURVOL_LONGUEUR:
				regle = true
				break
		if not regle:
			_tetes = avant


## Pylônes PORTEURS (galets sous le câble) : la ligne doit y faire un angle
## saillant, flèche des portées comprise — sinon le câble décollerait des
## galets et on le tirerait artificiellement vers le bas (retour d'utilisateur,
## 24/10/2026 : « sur Bollin, pylônes 5 et 6, des galets en mode porteur avec le
## câble qui passe au-dessus »). Le pylône trop bas est relevé jusqu'à une
## déviation d'au moins 0,3°.
const DEVIATION_MIN: float = 0.005


func deviation_pylone(i: int, montee: bool = true) -> float:
	var d: float = float(pylones[i]["d"])
	if (pylones[i] as Dictionary).has("dd_voies"):
		d = d_appui(i, montee)               # (voies décalées : au droit du sabot de chacune)
	var e: float = 3.0
	var y0: float = _y_chainette(d - e, montee)
	var y1: float = _y_chainette(d, montee)
	var y2: float = _y_chainette(d + e, montee)
	return atan2(y1 - y0, e) - atan2(y2 - y1, e)


## Balanciers estimés (pas de relevé remontees-mecaniques.net) : la nature
## de chaque pylône suit la géométrie — compression là où la ligne est
## creuse (il faudrait sinon relever le pylône de plus de 3 m), support là
## où elle est saillante.
var balanciers_estimes: bool = false


func _choisir_balanciers() -> void:
	if tricable() or vaetvient() or teleski():
		return
	var pts: Array = _points_appui()
	for i in range(pylones.size()):
		# (funitel, hauteur du câble mesurée et galets de la fiche : les têtes provisoires d'ici ne les jugent pas)
		if famille == "cabine_funitel" and (pylones[i] as Dictionary).has("alt_cable") and not bool((pylones[i] as Dictionary).get("compo_estimee", false)):
			continue
		var dev: float = minf(deviation_pylone(i, true), deviation_pylone(i, false))
		var d: float = float(pylones[i]["d"])
		var a: float = maxf(d - float(pts[i][0]), 1.0)
		var b: float = maxf(float(pts[i + 2][0]) - d, 1.0)
		var releve: float = (DEVIATION_MIN * 1.2 - dev) / (1.0 / a + 1.0 / b)
		var p: Dictionary = (pylones[i] as Dictionary).duplicate()
		var n: int = 0
		for g in p.get("montee", [[8, "S"]]):
			n += int(g[0]) if g[0] != null else 2
		if releve > 3.0:
			p["montee"] = [[n, "C"]]
			p["descente"] = [[n, "C"]]
		elif dev > 0.0:
			p["montee"] = [[n, "S"]]
			p["descente"] = [[n, "S"]]
		pylones[i] = p


## Pylônes de COMPRESSION où la ligne reste saillante sur un brin : le câble y décollerait des galets (il passe
## sous eux et doit les pousser vers le haut). Physique du câble (retour d'utilisateur du 12/11/2026, pylône 2 du
## TCD de la Daille : « le câble est collé sous les galets en lévitation », +1° sur le brin montée chargé) : la
## tête descend jusqu'à ce que les deux brins fassent un angle creux, le câble appuie alors vraiment sur les galets.
func _compressions_appuyees() -> void:
	if tricable() or vaetvient() or teleski():
		return
	for it in range(20):
		var bouge: bool = false
		var pts: Array = _points_appui()
		for i in range(pylones.size()):
			if not _compression(pylones[i]) or hauteur_mesuree(i):
				continue
			var dev: float = maxf(deviation_pylone(i, true), deviation_pylone(i, false))
			if dev <= -DEVIATION_MIN * 0.4:
				continue
			var d: float = float(pylones[i]["d"])
			var a: float = maxf(d - float(pts[i][0]), 1.0)
			var b: float = maxf(float(pts[i + 2][0]) - d, 1.0)
			var h: float = maxf(_tetes[i] - (dev + DEVIATION_MIN * 0.6) / (1.0 / a + 1.0 / b), terrain(d) + 4.0)
			if h < _tetes[i] - 0.01:
				_tetes[i] = h
				bouge = true
		if not bouge:
			break
	_tenir_croisements()


func _porteurs_convexes() -> void:
	if tricable() or vaetvient():
		return
	for it in range(40):
		var bouge: bool = false
		var pts: Array = _points_appui()
		for i in range(pylones.size()):
			if _compression(pylones[i]):
				continue
			# (le brin descente, moins chargé, a moins de flèche : il décolle le premier)
			var dev: float = minf(deviation_pylone(i, true), deviation_pylone(i, false))
			if dev >= DEVIATION_MIN:
				continue
			var d: float = float(pylones[i]["d"])
			var a: float = maxf(d - float(pts[i][0]), 1.0)
			var b: float = maxf(float(pts[i + 2][0]) - d, 1.0)
			var t: float = terrain(d)
			# ligne relevée au GPS : pas plus de 4 m au-dessus du câble mesuré
			# (dans un creux, rester convexe demandait 30 m : c'est en réalité un
			# pylône à compression — le câble y frôle les galets)
			var plafond: float = t + 32.0
			var gm2: float = _garde_mesuree(d)
			if gm2 > 0.0:
				plafond = minf(plafond, t + gm2 + 1.0 + 4.0)
			var h: float = minf(_tetes[i] + (DEVIATION_MIN * 1.2 - dev) / (1.0 / a + 1.0 / b), plafond)
			if h > _tetes[i] + 0.01:
				_tetes[i] = h
				bouge = true
		if not bouge:
			break


## Hauteur tenue par la fiche (h_min/h_max), par une tête imposée ou par ses voisins : sur le brin où le câble fait
## encore le contraire de ses galets (support sous un câble creux, compression sous une bosse), ce sont les galets
## qui changent de côté — le câble appuie toujours sur eux (audit des câbles, retour d'essai PC/PWA du 01/12/2026 :
## « ou mettre support/compression »). Mesuré sur le câble posé (nez des gares compris), de part et d'autre du train.
func _galets_du_bon_cote() -> void:
	if tricable() or vaetvient() or _tetes.size() != pylones.size():
		return
	var imp: Dictionary = DonneesStation.table("TETES_IMPOSEES").get(String(name), {})
	var n: int = pylones.size()
	for i in range(n):
		var p: Dictionary = pylones[i]
		if imp.has(int(p.get("k", -1))):
			continue
		var d: float = float(p["d"])
		var prev: float = float(pylones[i - 1]["d"]) if i > 0 else 0.0
		var nxt: float = float(pylones[i + 1]["d"]) if i < n - 1 else longueur_h()
		for montee in [true, false]:
			if teleski() and not montee:
				continue          # (téléski : le retour n'a que des poulies porteuses, ou passe libre — _retour_libre)
			var cle: String = "montee" if montee else "descente"
			var compo: Array = p.get(cle, [])
			if compo.size() != 1 or not String(compo[0][1]) in ["S", "C"]:
				continue
			var ng: int = int(compo[0][0]) if compo[0][0] != null else 2
			var fc: Dictionary = _fiche_cadres(d)
			var pas_g: float = PyloneRemontee.PAS_GALET if fc.is_empty() else PyloneFunitel.pas_galets(fc)
			var h: float = minf(maxf(ng * pas_g * 0.5, 0.5) + 0.3, minf(d - prev, nxt - d) * 0.45)
			var e: float = 0.05
			var s0: float = (y_cable(d - h + e, montee) - y_cable(d - h - e, montee)) / (2.0 * e)
			var s1: float = (y_cable(d + h + e, montee) - y_cable(d + h - e, montee)) / (2.0 * e)
			var creux: float = atan(s1) - atan(s0)          # > 0 : le câble remonte, concave
			var nat: String = String(compo[0][1])
			var seuil: float = deg_to_rad(0.3)
			if (nat == "S" and creux > seuil) or (nat == "C" and creux < -seuil):
				var q: Dictionary = p.duplicate(true)
				q[cle] = [[compo[0][0], "C" if nat == "S" else "S"]]
				pylones[i] = q
				p = q
				print("[Câbles] %s P%d %s : %s → %s (%+.1f°)" % [name, i + 1, cle, nat, q[cle][0][1], rad_to_deg(creux)])


## Déviation que les galets d'un pylône peuvent encaisser (rad) : [convexe
## (supports), concave (compressions)]. Chaque galet porte quelques kN, le
## câble est tendu à quelques centaines : la déviation par galet vaut leur
## rapport, ≈ 1,3° en support, ≈ 0,65° en compression (médianes mesurées sur
## les 519 pylônes relevés : 1,2° et 0,5-0,6°). Un pylône de crête à 12
## galets ne dévie donc le câble que de ~15° — Leissières en avait un seul
## à 91°, où il y en a trois (retour d'utilisateur, 28/10/2026).
const DEV_PAR_GALET_S: float = 1.3 * PI / 180.0
const DEV_PAR_GALET_C: float = 0.65 * PI / 180.0


## Angle minimal du câble sur les galets (audit des câbles, retour d'essai PC/PWA du 01/12/2026 : « TSD Marais,
## pylône 5 compression, en fait le câble est plat » ; « pas de câble qui colle aux galets, qu'il y ait bien des
## angles au passage des pylônes ») : un train de n galets dévie le câble d'au moins n × ces valeurs, ~45 % des
## médianes relevées (1,2° en support, 0,5-0,6° en compression), sur les DEUX brins (le brin descente, moins
## chargé, a moins de flèche : c'est lui le plus plat). Les têtes précalculées n'y passaient pas : des supports
## restaient creux (galets en lévitation au-dessus du câble — Vallon P3, Datcha P10, Lanches P22/P27), des
## compressions presque droites (Marais P5 : 2,4° sur 8 galets).
const DEV_MIN_PAR_GALET_S: float = 0.55 * PI / 180.0
const DEV_MIN_PAR_GALET_C: float = 0.45 * PI / 180.0
## (une tête ne bouge pas de plus de ça : au-delà, la ligne réelle est autre chose qu'un défaut de calage)
const DEV_MIN_COURSE: float = 4.0


func _angles_minimaux(hauteurs_donnees: bool = false) -> void:
	if tricable() or vaetvient() or teleski() or _tetes.size() != pylones.size():
		return
	var imp: Dictionary = DonneesStation.table("TETES_IMPOSEES").get(String(name), {})
	var h0: Array = _tetes.duplicate()
	for it in range(30):
		var bouge: bool = false
		var pts: Array = _points_appui()
		for i in range(pylones.size()):
			var p: Dictionary = pylones[i]
			if imp.has(int(p.get("k", -1))) or p.has("alt_cable"):
				continue
			# (hauteur donnée, galets par défaut de l'importation — 8 et 6 en support, pas ceux de la ligne : ils sont
			# composés ensuite d'après l'angle, _composer_estimee ; les prendre pour vrais relevait chaque tête de
			# 3 à 4 m pour leur donner 4,4° : Cases, 15 à 19 m au registre, siège à 18-25 m du sol)
			if hauteurs_donnees and bool(p.get("compo_estimee", false)):
				continue
			var n_s: int = 0
			var n_c: int = 0
			for g in p.get("montee", []):
				var ng: int = int(g[0]) if g[0] != null else 2
				if String(g[1]) == "S":
					n_s += ng
				elif String(g[1]) == "C":
					n_c += ng
				else:
					n_s = -999           # (batterie mixte : elle tient dans les deux sens)
			if n_s < 0 or (n_s > 0) == (n_c > 0):
				continue
			var d: float = float(p["d"])
			var a: float = maxf(d - float(pts[i][0]), 1.0)
			var b: float = maxf(float(pts[i + 2][0]) - d, 1.0)
			var k: float = 1.0 / a + 1.0 / b
			var t: float = terrain(d)
			if n_s > 0:
				var dev: float = minf(deviation_pylone(i, true), deviation_pylone(i, false))
				var voulu: float = n_s * DEV_MIN_PAR_GALET_S
				if dev >= voulu:
					continue
				var h: float = minf(minf(_tetes[i] + (voulu * 1.1 - dev) / k, float(h0[i]) + DEV_MIN_COURSE), t + h_max_pylone(i))
				if p.has("h_max"):
					h = minf(h, t + float(p["h_max"]))
				if h > _tetes[i] + 0.01:
					_tetes[i] = h
					bouge = true
			else:
				var dev2: float = maxf(deviation_pylone(i, true), deviation_pylone(i, false))
				var voulu2: float = n_c * DEV_MIN_PAR_GALET_C
				if dev2 <= -voulu2:
					continue
				var h2: float = maxf(maxf(_tetes[i] - (dev2 + voulu2 * 1.1) / k, float(h0[i]) - DEV_MIN_COURSE), t + 4.0)
				if p.has("h_min"):
					h2 = maxf(h2, t + float(p["h_min"]))
				if h2 < _tetes[i] - 0.01:
					_tetes[i] = h2
					bouge = true
		if not bouge:
			break
	# (une compression abaissée rapproche du sol le câble chargé des portées voisines)
	_garde_au_sol(true)
	_tenir_croisements()


## Pylône à deux étages d'un croisement (RemonteesDomaine._croisements) : tête ramenée entre ses bornes (h_min du
## dessus, h_max du dessous) après les retouches d'angle et de compression, qui l'abaissaient (lignes à hauteurs
## calculées : le dessus restait 0 à 7 m au-dessus du dessous, audit des croisements du 12/12/2026). Sans effet
## quand elle y est déjà.
func _tenir_croisements() -> void:
	if teleski() or _tetes.size() != pylones.size():
		return
	for i in range(pylones.size()):
		var p: Dictionary = pylones[i]
		if bool(p.get("croisement", false)):
			var t: float = terrain(float(p["d"]))
			_tetes[i] = clampf(_tetes[i], t + float(p.get("h_min", 0.0)), t + float(p.get("h_max", 999.0)))


## Partage de l'angle entre pylônes voisins (retour d'essai PC/PWA du 02/12/2026 : Tovière, le dernier pylône pliait le
## câble de 25° et l'avant-dernier de 4°, les trois en support d'après la fiche ; audit : 108 brins à plus de 2° par
## galet). Les têtes voisines d'un pylône trop chargé bougent par petits pas (EQ_COURSE m au plus) tant que cela baisse
## l'excès total d'angle par galet, sans sortir des hauteurs mesurées, sans perdre de garde au sol et sans décoller le
## câble d'un galet. Pylônes de nez, têtes imposées, câble d'altitude connue et croisements ne bougent pas.
const EQ_COURSE: float = 4.0
const EQ_SEUIL_S: float = 1.5 * PI / 180.0
const EQ_SEUIL_C: float = 1.2 * PI / 180.0


func _exces_galets(i: int) -> float:
	var e: float = 0.0
	for montee in [true, false]:
		var ns: int = 0
		var nc: int = 0
		for g in (pylones[i] as Dictionary).get("montee" if montee else "descente", []):
			var n: int = int(g[0]) if g[0] != null else 2
			match String(g[1]):
				"S": ns += n
				"C": nc += n
				_:
					ns += n / 2
					nc += n / 2
		if ns + nc == 0:
			continue
		var dev: float = deviation_pylone(i, montee)
		var lim: float = float(maxi(ns, 1)) * EQ_SEUIL_S if dev > 0.0 else float(maxi(nc, 1)) * EQ_SEUIL_C
		var x: float = maxf(absf(dev) - lim, 0.0) / float(maxi(ns + nc, 2))
		# (galets du mauvais côté, ou câble qui ne fait plus qu'effleurer)
		if ns > 0 and nc == 0:
			x += 2.0 * maxf(float(ns) * DEV_MIN_PAR_GALET_S - dev, 0.0) / float(ns)
		elif nc > 0 and ns == 0:
			x += 2.0 * maxf(dev + float(nc) * DEV_MIN_PAR_GALET_C, 0.0) / float(nc)
		e += x * x
	return e


func _seulement_support(i: int) -> bool:
	for c in ["montee", "descente"]:
		for g in (pylones[i] as Dictionary).get(c, []):
			if String(g[1]) != "S":
				return false
	return true


## --- Lignes sans hauteurs ni balanciers connus (stations déduites des cartes) -------------------------------------
## Demande d'utilisateur du 11/12/2026 : « ni trop haut ni trop bas », skis à 2 m au moins du rocher, pas de pylône géant
## qui remet le câble à plat 50 m avant la gare, assez de galets pour l'angle. Canevas : outils/canevas_remontees.json.
## Têtes réglées ensemble par descente de coordonnées sur un coût : angles au carré (une ligne lisse), garde manquante
## (quasi interdite), survol au-delà de 15 m pour un siège (EN 12929-1 § 8.3.1), hauteur (le plus bas l'emporte à angle
## égal), angle de sortie de gare au-delà de ce que ses galets absorbent (~11°, note de calcul de ligne publiée).
const OPT_GARE_DEV: float = 11.0          # (°) déviation absorbée par la batterie du nez
const OPT_PAS: float = 4.0                # (m) échantillonnage de la garde
## Réglage « pylones_bas » : la hauteur seule compte, tant que l'angle tient dans OPT_BAS_ANGLE (12 galets de 1,3°) et que les
## deux brins appuient du même côté, de OPT_BAS_APPUI au moins. Poids ESTIMÉS, essayés sur 78 pylônes mesurés au laser.
const OPT_BAS_ANGLE: float = 15.6         # (°)
const OPT_BAS_APPUI: float = 1.0          # (°)


func _opt_portee(xa: float, ya: float, xb: float, yb: float, montee: bool) -> float:
	return _a_portee(xa, ya, xb, yb, montee)


## Pente (rad) de la chaînette de la portée a → b, à son départ (debut) ou à son arrivée.
func _opt_pente(xa: float, ya: float, xb: float, yb: float, montee: bool, debut: bool) -> float:
	var ap: float = _opt_portee(xa, ya, xb, yb, montee)
	var e: float = minf(1.0, (xb - xa) * 0.25)
	if debut:
		return atan2(chainette(xa + e, xa, ya, xb, yb, ap) - ya, e)
	return atan2(yb - chainette(xb - e, xa, ya, xb, yb, ap), e)


func _opt_cout_local(i0: int, i1: int, pts: Array, seuils: Array, bornes: Array) -> float:
	# portées i0..i1 (portée k : de pts[k] à pts[k+1]) et appuis i0..i1+1 qui les bornent
	var c: float = 0.0
	var ouvert: bool = famille.begins_with("siege")
	var dessous: float = H_CABLE_GARE
	var np: int = pts.size()
	var bas: bool = pylones_bas()
	for k in range(maxi(i0, 0), mini(i1, np - 2) + 1):
		var a: Array = pts[k]
		var b: Array = pts[k + 1]
		var ap: float = _opt_portee(a[0], a[1], b[0], b[1], true)
		var g: PackedFloat64Array = seuils[k]
		var pire: float = 0.0
		var haut: float = 0.0
		for j in range(g.size() / 3):
			var x: float = g[3 * j]
			var y: float = chainette(x, a[0], a[1], b[0], b[1], ap)
			pire = maxf(pire, g[3 * j + 1] - y)
			haut = maxf(haut, y - dessous - g[3 * j + 2])
		c += 1.0e4 * pire * pire
		if ouvert and haut > 15.0:
			c += 30.0 * (haut - 15.0) * (haut - 15.0)
	for k in range(maxi(i0, 0), mini(i1 + 1, np - 1) + 1):
		var dv_mini: float = INF
		var dv_maxi: float = -INF
		for montee in [true, false]:
			var dv: float
			if k == 0 or k == np - 1:
				# sortie de gare : pente du câble au nez (la gare est horizontale)
				var s: float = _opt_pente(pts[0][0], pts[0][1], pts[1][0], pts[1][1], montee, true) if k == 0 \
						else _opt_pente(pts[np - 2][0], pts[np - 2][1], pts[np - 1][0], pts[np - 1][1], montee, false)
				dv = maxf(absf(rad_to_deg(s)) - OPT_GARE_DEV, 0.0) * 3.0
			else:
				var s0: float = _opt_pente(pts[k - 1][0], pts[k - 1][1], pts[k][0], pts[k][1], montee, false)
				var s1: float = _opt_pente(pts[k][0], pts[k][1], pts[k + 1][0], pts[k + 1][1], montee, true)
				dv = rad_to_deg(s0 - s1)
				# galets donnés par une fiche (pas recomposés) : l'angle reste dans ce qu'ils portent, 1,5° chacun
				var pk: Dictionary = pylones[k - 1]
				if not bool(pk.get("compo_estimee", false)):
					var n_f: int = 0
					for g in pk.get("montee" if montee else "descente", []):
						n_f += int(g[0]) if g[0] != null else 2
					var trop: float = absf(dv) - 1.5 * float(maxi(n_f, 1))
					if trop > 0.0:
						c += 20.0 * trop * trop
				if bas:
					dv_mini = minf(dv_mini, dv)
					dv_maxi = maxf(dv_maxi, dv)
					c += 0.02 * dv * dv + pow(maxf(absf(dv) - OPT_BAS_ANGLE, 0.0), 2.0)
					continue
			c += 0.5 * dv * dv
		if dv_mini < INF:
			c += 4.0 * pow(maxf(OPT_BAS_APPUI - maxf(dv_mini, -dv_maxi), 0.0), 2.0)
	for k in range(maxi(i0, 1), mini(i1 + 1, np - 2) + 1):
		c += (1.0 if bas else 0.4) * (float(pts[k][1]) - float(bornes[k - 1].x))
	return c


func _hauteurs_calculees() -> bool:
	for p in pylones:
		if bool((p as Dictionary).get("h_calcul", false)):
			return true
	return false


func _optimiser_estimee() -> void:
	if tricable() or vaetvient() or teleski() or pylones.is_empty() or _tetes.size() != pylones.size() \
			or not _hauteurs_calculees():
		return
	var n: int = pylones.size()
	var pts: Array = _points_appui()
	var seuils: Array = []
	for k in range(pts.size() - 1):
		var g: PackedFloat64Array = PackedFloat64Array()
		var xa: float = float(pts[k][0])
		var xb: float = float(pts[k + 1][0])
		var m: int = maxi(int((xb - xa) / OPT_PAS), 2)
		for j in range(1, m):
			var x: float = lerpf(xa, xb, float(j) / float(m))
			var sol: float = maxf(terrain(x), maxf(_sol_ligne(voie * 0.5 + decalage_axe(x), -x), _sol_ligne(-voie * 0.5 + decalage_axe(x), -x)))
			g.append(x)
			g.append(sol + _garde_exigee(x))
			g.append(terrain(x))
		seuils.append(g)
	var bornes: Array = []
	for i in range(n):
		var t: float = terrain(float(pylones[i]["d"]))
		bornes.append(Vector2(t + h_min_pylone(i), t + h_max_pylone(i)))
	for pas in [4.0, 2.0, 1.0, 0.5]:
		for it in range(20):
			await _pause("têtes des pylônes")
			var bouge: bool = false
			for i in range(n):
				var p: Dictionary = pylones[i]
				# (seulement les hauteurs inconnues : une hauteur donnée par une source ou un complément reste)
				if not bool(p.get("h_calcul", false)) or p.has("alt_cable") or bool(p.get("croisement", false)):
					continue
				var k: int = i + 1
				var y0: float = float(pts[k][1])
				var c0: float = _opt_cout_local(k - 1, k, pts, seuils, bornes)
				var meilleur: float = c0
				var y_m: float = y0
				for sg in [1.0, -1.0]:
					var y: float = clampf(y0 + sg * pas, bornes[i].x, bornes[i].y)
					if absf(y - y0) < 0.01:
						continue
					pts[k][1] = y
					var c1: float = _opt_cout_local(k - 1, k, pts, seuils, bornes)
					if c1 < meilleur - 1e-3:
						meilleur = c1
						y_m = y
				pts[k][1] = y_m
				if y_m != y0:
					_tetes[i] = y_m
					bouge = true
			if pylones_bas() and _optimiser_paires(pts, seuils, bornes, pas):
				bouge = true
			if not bouge:
				break


## Deux pylônes voisins déplacés ensemble (l'un monte, l'autre descend, ou les deux) : la garde d'une portée tient par ses
## deux bouts, un pylône seul reste bloqué haut tant que son voisin est bas.
func _optimiser_paires(pts: Array, seuils: Array, bornes: Array, pas: float) -> bool:
	var bouge: bool = false
	for i in range(pylones.size() - 1):
		var libre: bool = true
		for q in [pylones[i], pylones[i + 1]]:
			if not bool((q as Dictionary).get("h_calcul", false)) or (q as Dictionary).has("alt_cable") or bool((q as Dictionary).get("croisement", false)):
				libre = false
		if not libre:
			continue
		var y0: float = float(pts[i + 1][1])
		var y1: float = float(pts[i + 2][1])
		var meilleur: float = _opt_cout_local(i, i + 2, pts, seuils, bornes) - 1e-3
		var garde: Vector2 = Vector2(y0, y1)
		for m in [Vector2(-1, 1), Vector2(1, -1), Vector2(-1, -1), Vector2(1, 1), Vector2(-1, 0.5), Vector2(0.5, -1)]:
			pts[i + 1][1] = clampf(y0 + m.x * pas, bornes[i].x, bornes[i].y)
			pts[i + 2][1] = clampf(y1 + m.y * pas, bornes[i + 1].x, bornes[i + 1].y)
			var c: float = _opt_cout_local(i, i + 2, pts, seuils, bornes)
			if c < meilleur:
				meilleur = c - 1e-3
				garde = Vector2(pts[i + 1][1], pts[i + 2][1])
		pts[i + 1][1] = garde.x
		pts[i + 2][1] = garde.y
		if garde != Vector2(y0, y1):
			_tetes[i] = garde.x
			_tetes[i + 1] = garde.y
			bouge = true
	return bouge


## Galets par brin d'après l'angle que le câble y fait : support ≤ 1,3° par galet, compression ≤ 1,0° (lignes réelles :
## 0,5 à 2,1° — note de calcul de ligne publiée, 0,009 à 0,037 rad par galet), 4 à 24 galets (deux trains de 12 sur les grands pylônes de crête), nombre pair ; le sens
## (support, compression) suit la courbure (_galets_du_bon_cote). Une batterie mixte ou relevée n'est pas touchée.
func _composer_estimee() -> void:
	if tricable() or vaetvient() or teleski() or _tetes.size() != pylones.size():
		return
	for i in range(pylones.size()):
		if not bool((pylones[i] as Dictionary).get("compo_estimee", false)):
			continue
		var q: Dictionary = (pylones[i] as Dictionary).duplicate(true)
		for montee in [true, false]:
			var cle: String = "montee" if montee else "descente"
			var compo: Array = q.get(cle, [])
			if compo.size() != 1 or not String(compo[0][1]) in ["S", "C"]:
				continue
			var dv: float = deviation_pylone(i, montee)
			var nat: String = "S" if dv >= 0.0 else "C"
			var n_g: int = int(ceil(absf(rad_to_deg(dv)) / (1.3 if nat == "S" else 1.0)))
			n_g = clampi(n_g + (n_g % 2), 4, 24)
			q[cle] = [[n_g, nat]]
		pylones[i] = q


func _equilibrer_galets() -> void:
	if tricable() or vaetvient() or teleski() or _tetes.size() != pylones.size() or pylones.size() < 3:
		return
	var n: int = pylones.size()
	var imp: Dictionary = DonneesStation.table("TETES_IMPOSEES").get(String(name), {})
	var h0: Array = _tetes.duplicate()
	var fige: Array = []
	for i in range(n):
		var p: Dictionary = pylones[i]
		# (hauteur donnée, galets à composer : la hauteur est la donnée, elle ne bouge pas pour des galets estimés)
		fige.append(imp.has(int(p.get("k", -1))) or p.has("alt_cable") or bool(p.get("croisement", false))
			or (p.has("h") and bool(p.get("compo_estimee", false)) and not bool(p.get("h_calcul", false)))
			or (get("trainage") != null and hauteur_mesuree(i))        # (1974 : relevées sur photos et vidéo)
			or (i == 0 and _nez_par_pylone[0] and not _seulement_support(i))
			or (i == n - 1 and _nez_par_pylone[1] and not _seulement_support(i)))
	var ex: Array = []
	for i in range(n):
		ex.append(_exces_galets(i))
	for pas in [1.0, 0.5, 0.25]:
		for it in range(12):
			await _pause("galets")
			var bouge: bool = false
			for i in range(n):
				if fige[i]:
					continue
				var local: float = float(ex[i]) + (float(ex[i - 1]) if i > 0 else 0.0) + (float(ex[i + 1]) if i < n - 1 else 0.0)
				if local < 1e-8:
					continue
				var t: float = terrain(float(pylones[i]["d"]))
				var av: float = _tetes[i]
				# (près des gares, même règle : la hauteur GPS y est trop imprécise)
				var pres: bool = minf(float(pylones[i]["d"]), longueur_h() - float(pylones[i]["d"])) < 60.0
				_garde_sol_seul = pres or (i == 0 and _nez_par_pylone[0]) or (i == n - 1 and _nez_par_pylone[1])
				var g0: float = minf(_garde_portee(i), 0.0)
				var g1: float = minf(_garde_portee(i + 1), 0.0)
				# (porteur au bout de la ligne : il ne peut que descendre — Datcha P12, Cugnai P9 : câble monté au-dessus de
				# la gare puis redescendu vers elle, 36° et 18° sur 4 galets)
				var bout: bool = (i == 0 and _nez_par_pylone[0]) or (i == n - 1 and _nez_par_pylone[1])
				for dh in ([-pas] if bout else [pas, -pas]):
					var h: float = av + float(dh)
					if absf(h - float(h0[i])) > EQ_COURSE * (1.5 if pres else 1.0) + 1e-3 or h < t + (4.5 if bout else maxf(h_min_pylone(i), 4.0)) or h > t + h_max_pylone(i):
						continue
					_tetes[i] = h
					if _garde_portee(i) < g0 - 1e-3 or _garde_portee(i + 1) < g1 - 1e-3:
						continue
					var e0: float = _exces_galets(i)
					var em: float = _exces_galets(i - 1) if i > 0 else 0.0
					var ep: float = _exces_galets(i + 1) if i < n - 1 else 0.0
					if e0 + em + ep < local * 0.98:
						ex[i] = e0
						if i > 0:
							ex[i - 1] = em
						if i < n - 1:
							ex[i + 1] = ep
						av = h
						bouge = true
						break
				_garde_sol_seul = false
				_tetes[i] = av
			if not bouge:
				break


func _capacite(p: Dictionary) -> Array:
	var n_s: int = 0
	var n_c: int = 0
	for g in p.get("montee", []):
		var n: int = int(g[0]) if g[0] != null else 2
		if String(g[1]) == "SC":
			# batterie mixte : n galets, la moitié de chaque côté du câble
			n_s += n / 2
			n_c += n / 2
		elif String(g[1]) == "S":
			n_s += n
		elif String(g[1]) == "C":
			n_c += n
	return [n_s * DEV_PAR_GALET_S, n_c * DEV_PAR_GALET_C]


## Têtes ramenées dans la capacité de leurs galets : un support trop
## saillant est abaissé, une compression trop creuse relevée (sans repasser
## sous la garde : la boucle de _calculer_tetes alterne avec _garde_au_sol).
## Renvoie vrai si une tête a bougé.
func _capacite_galets() -> bool:
	if tricable() or vaetvient() or teleski():
		return false
	var a_bouge: bool = false
	# (abscisses des appuis et capacités des galets : elles ne changent pas ici, seules les têtes bougent — relevées une
	# fois, et la déviation prise sur les seules portées voisines du pylône quand ils sont rangés par abscisse : chaque
	# pylône reparcourait toute la ligne six fois par passe, 4,4 s des 7,4 s du calcul des câbles de croisement des
	# 3 Vallées sur un seul fil, 13/12/2026 ; mêmes valeurs au bit près)
	var xs: PackedFloat64Array = PackedFloat64Array()
	var caps: Array = []
	var direct: bool = _retour_libre.is_empty()
	for p in pylones:
		var dp: float = float(p["d"])
		if (p as Dictionary).has("appui_aval") or (not xs.is_empty() and dp < xs[xs.size() - 1]):
			direct = false
		xs.append(dp)
		caps.append(_capacite(p))
	var x_aval: float = _h_nez[0]
	var x_amont: float = longueur_h() - _h_nez[1]
	# (pylône dont les trois points de mesure, d − 3, d et d + 3 m, tiennent dans ses deux portées)
	var n_p: int = xs.size()
	var voisines: PackedByteArray = PackedByteArray()
	voisines.resize(n_p)
	for i in range(n_p):
		voisines[i] = 1 if (i == 0 or xs[i] - 3.0 > xs[i - 1]) and (i + 1 == n_p or xs[i] + 3.0 <= xs[i + 1]) else 0
	var vues: PackedByteArray = PackedByteArray()
	vues.resize(n_p)
	var v_av: PackedFloat64Array = PackedFloat64Array()
	var v_i: PackedFloat64Array = PackedFloat64Array()
	var v_am: PackedFloat64Array = PackedFloat64Array()
	var v_dm: PackedFloat64Array = PackedFloat64Array()
	var v_dd: PackedFloat64Array = PackedFloat64Array()
	for v in [v_av, v_i, v_am, v_dm, v_dd]:
		v.resize(n_p)
	var sols: Array = []
	sols.resize(n_p + 1)
	for it in range(40):
		# (une passe sur tous les pylônes par tranche : jusqu'à 45 ms d'un bloc pour les 40 passes au Vallon de
		# l'Iseran, relevé du 07/11/2026)
		if it > 0:
			await _pause("têtes des pylônes")
		var bouge: bool = false
		for i in range(pylones.size()):
			var cap: Array = caps[i]
			var dm: float
			var dd: float
			if direct:
				# (la déviation ne dépend que de la tête et de ses deux voisines : gardée tant qu'aucune ne bouge)
				var t_av: float = _tetes[i - 1] if i > 0 else 0.0
				var t_am: float = _tetes[i + 1] if i + 1 < xs.size() else 0.0
				if vues[i] == 1 and v_av[i] == t_av and v_i[i] == float(_tetes[i]) and v_am[i] == t_am:
					dm = v_dm[i]
					dd = v_dd[i]
				else:
					dm = _deviation_directe(i, true, xs)
					dd = _deviation_directe(i, false, xs)
					if voisines[i] == 1:
						vues[i] = 1
						v_av[i] = t_av
						v_i[i] = _tetes[i]
						v_am[i] = t_am
						v_dm[i] = dm
						v_dd[i] = dd
			else:
				dm = deviation_pylone(i, true)
				dd = deviation_pylone(i, false)
			var d: float = xs[i]
			var a: float = maxf(d - (xs[i - 1] if i > 0 else x_aval), 1.0)
			var b: float = maxf((xs[i + 1] if i + 1 < xs.size() else x_amont) - d, 1.0)
			var k: float = 1.0 / a + 1.0 / b
			var t: float = terrain(d)
			var trop: float = maxf(dm, dd) - float(cap[0])
			if trop > 0.002:
				# d'abord abaisser la tête, si les deux portées gardent leur garde ;
				# sinon relever les voisins (jamais sous la garde)
				var h0: float = _tetes[i]
				_tetes[i] = maxf(h0 - trop * 0.7 / k, t + 6.5)
				if _tetes[i] < h0 - 0.01 and _garde_portee_relevee(i, xs, x_aval, x_amont, sols) >= 0.0 \
						and _garde_portee_relevee(i + 1, xs, x_aval, x_amont, sols) >= 0.0:
					bouge = true
					continue
				_tetes[i] = h0
				var e: float = trop * 0.7 / k
				for j in [i - 1, i + 1]:
					if j < 0 or j >= pylones.size():
						continue
					var tj: float = terrain(float(pylones[j]["d"]))
					var hj: float = minf(_tetes[j] + e, tj + 36.0)
					if hj > _tetes[j] + 0.01:
						_tetes[j] = hj
						bouge = true
				continue
			var creux: float = -minf(dm, dd) - float(cap[1])
			if creux > 0.002:
				# compression trop creuse (ou support où le câble décolle) : relever
				var h2: float = minf(_tetes[i] + creux * 0.7 / k, t + 36.0)
				if h2 > _tetes[i] + 0.01:
					_tetes[i] = h2
					bouge = true
		if not bouge:
			break
		a_bouge = true
	return a_bouge


## Plus petite marge (m) du câble chargé au-dessus de la garde exigée, sur la
## portée qui va de l'appui k à l'appui k + 1 (0 : gare aval).
func _garde_portee(k: int) -> float:
	var pts: Array = _points_appui()
	var a: Array = pts[k]
	var b: Array = pts[k + 1]
	var a_p: float = _a_portee(a[0], a[1], b[0], b[1], true)
	var xc: Array = chainette_xm_c(a[0], a[1], b[0], b[1], a_p)
	var m: float = INF
	for j in range(1, 20):
		var x: float = lerpf(a[0], b[0], float(j) / 20.0)
		m = minf(m, a_p * cosh((x - float(xc[0])) / a_p) + float(xc[1]) - terrain(x) - _garde_exigee(x))
	return m


## _garde_portee pour _capacite_galets : abscisses des appuis (`xs`, gares en `x_aval` et `x_amont`) et sol sous la portée
## (`sols` : par portée, [abscisses, terrain, garde exigée] des 19 points, relevés une fois) donnés. Même valeur.
func _garde_portee_relevee(k: int, xs: PackedFloat64Array, x_aval: float, x_amont: float, sols: Array) -> float:
	var n: int = xs.size()
	var xa: float = xs[k - 1] if k > 0 else x_aval
	var ya: float = float(_tetes[k - 1]) if k > 0 else terrain(0.0) + H_CABLE_GARE
	var xb: float = xs[k] if k < n else x_amont
	var yb: float = float(_tetes[k]) if k < n else terrain(longueur_h()) + H_CABLE_GARE
	if sols[k] == null:
		var px: PackedFloat64Array = PackedFloat64Array()
		var pt: PackedFloat64Array = PackedFloat64Array()
		var pg: PackedFloat64Array = PackedFloat64Array()
		for j in range(1, 20):
			var x: float = lerpf(xa, xb, float(j) / 20.0)
			px.append(x)
			pt.append(terrain(x))
			pg.append(_garde_exigee(x))
		sols[k] = [px, pt, pg]
	var qx: PackedFloat64Array = sols[k][0]
	var qt: PackedFloat64Array = sols[k][1]
	var qg: PackedFloat64Array = sols[k][2]
	var a_p: float = _a_portee(xa, ya, xb, yb, true)
	var xc: Array = chainette_xm_c(xa, ya, xb, yb, a_p)
	var xm: float = xc[0]
	var c: float = xc[1]
	var m: float = INF
	for j in range(19):
		m = minf(m, a_p * cosh((qx[j] - xm) / a_p) + c - qt[j] - qg[j])
	return m


func _compression(p: Dictionary) -> bool:
	var n_c: int = 0
	var n_s: int = 0
	for g in p.get("montee", []):
		var n: int = int(g[0]) if g[0] != null else 2
		if String(g[1]) == "C":
			n_c += n
		elif String(g[1]) == "S":
			n_s += n
	return n_c > n_s


## Batteries de galets des nez de gare : le câble passe de l'horizontale
## de la gare à la pente de la ligne en suivant l'arc des galets (avant, il
## faisait un angle au nez et traversait les galets — retour d'utilisateur,
## 22/10/2026). La batterie compte 2 galets par 2° de déviation (4 à 16) ;
## l'horizontale de la gare et la ligne se croisent en son milieu.
func _preparer_nez() -> void:
	_h_nez = [0.0, 0.0]
	if tricable() or vaetvient() or teleski():
		return
	var L: float = longueur_h()
	_pylones_de_nez(L)
	var e: float = 6.0
	var p_a: float = atan2(y_cable(e) - y_cable(0.0), e)
	var p_b: float = atan2(y_cable(L) - y_cable(L - e), e)
	# un pylône juste à la sortie de la gare fait le raccord : pas de batterie en plus. TSF : s'il n'a pas pu rester
	# à hauteur de gare (relevé pour la garde au sol), le câble y sortait en pente sans un galet — angle fantôme
	# (Rogoney amont, 5,4°) : la batterie du nez de gare le prend. Toutes les lignes depuis le 25/11/2026 (retour
	# d'utilisateur : « angle fantôme » au départ du Vallon de l'Iseran, câble à 18° au nez ; Bollin à l'arrivée, 13°).
	var tsf: bool = compressions_nez_tsf
	_h_nez = [0.0 if _nez_par_pylone[0] and not (tsf and absf(p_a) > PENTE_NEZ_TSF) else _demi_batterie(p_a),
		0.0 if _nez_par_pylone[1] and not (tsf and absf(p_b) > PENTE_NEZ_TSF) else _demi_batterie(p_b)]


const PENTE_NEZ_TSF: float = deg_to_rad(1.5)    # rad : au-delà, sortie de gare en pente → batterie de nez
const NEZ_PYLONE: float = 45.0          # m : un pylône plus près que ça du nez fait le raccord
const NEZ_PYLONE_C: float = 130.0       # m : même chose pour un pylône de compression
const NEZ_D_MIN: float = 8.0            # m : pas plus près du nez (les galets et le lanceur)
var _nez_par_pylone: Array = [false, false]


## Pylône collé à une gare (retour d'utilisateur, 04/11/2026 : les galets au départ étaient en lévitation
## à côté d'un P1 qui faisait double emploi) : le câble sort de la gare à l'horizontale jusqu'à lui, et
## c'est lui qui le fait passer à la pente de la ligne, si le sol le permet.
## Tête à la hauteur du câble en gare : le câble sort à l'horizontale, sans angle hors des galets. Si le
## sol monte trop vite, le pylône se rapproche de la gare jusqu'où il tient (retour d'utilisateur, 04/11/2026 :
## P1 trop loin aux Brévières, angle fantôme à la sortie du lanceur).
func _caler_pylone_nez(i: int, d_nez: float) -> void:
	var y_gare: float = terrain(d_nez) + H_CABLE_GARE
	var hauteur_min: float = H_CABLE_GARE - 0.3
	var d0: float = float(pylones[i]["d"])
	var sens: float = signf(d0 - d_nez)
	var l0: float = absf(d0 - d_nez)
	var d_ok: float = d0
	var l: float = l0
	while l >= NEZ_D_MIN:
		var dl: float = d_nez + sens * l
		d_ok = dl
		if terrain(dl) + hauteur_min <= y_gare + 0.1:
			break
		l -= 1.0
	if d_ok != d0:
		var p: Dictionary = (pylones[i] as Dictionary).duplicate()
		p["d"] = d_ok
		p["d_avant_nez"] = d0         # (place des données : LigneRemontee._sorties_horizontales l'y remet s'il le faut)
		pylones[i] = p
	_tetes[i] = maxf(y_gare, terrain(d_ok) + hauteur_min)
	# hauteur calculée, porteur : pas plus haut que son type (gare au-dessus d'un versant raide : pylône de nez de 21 m
	# pour un télésiège fixe, 18 m au plus — Glacier des Bossons, Sources, audit du 12/12/2026) ; le câble finit de
	# monter jusqu'à la gare, dont la batterie du nez prend le reste de l'angle
	var pn: Dictionary = pylones[i]
	if bool(pn.get("h_calcul", false)) and not _compression(pn):
		_tetes[i] = minf(_tetes[i], terrain(d_ok) + maxf(h_max_pylone(i), hauteur_min))


## TSF (retour d'utilisateur, 23/11/2026 : « le premier pylône n'était pas compression mais support et
## était trop loin, donc un angle fantôme après le départ ») : le câble sort de la gare à l'horizontale ; si la
## ligne MONTE ensuite (angle creux), c'est un pylône de COMPRESSION collé à la gare qui le tient dessous.
## Le pylône d'extrémité collé à la gare (moins de NEZ_TSF_CONVERTIR) devient ce pylône-là ; plus loin, on en
## intercale un à NEZ_TSF_C et le porteur des données reste à sa place, à sa hauteur : il tient la ligne qui monte.
## Seulement là où l'extrémité avait un pylône de nez (moins de NEZ_PYLONE) : plus loin, la batterie du nez de gare
## fait déjà le raccord en compression.
## (Le changer lui-même en compression basse ramenée à 15 m laissait une longue portée en creux sur un sol qui monte :
## le pylône suivant, relevé pour la garde, prenait jusqu'à 32° de déviation pour 10° admissibles — Rogoney P2.)
## Avant : ce porteur, devenu pylône de nez, était ramené vers la gare puis relevé pour la garde ; le câble sortait
## de la gare en montant de 5 à 9° sans un galet.
const NEZ_TSF_C: float = 15.0
const NEZ_TSF_CONVERTIR: float = 25.0
static var compressions_nez_tsf: bool = not "--sans-nez-tsf" in OS.get_cmdline_user_args()   # (bancs : avant / après)


func _compressions_nez_tsf(L: float) -> void:
	if not compressions_nez_tsf or not famille.begins_with("siege_fixe") or pylones.is_empty() \
			or _tetes.size() != pylones.size():
		return
	for aval in [true, false]:
		var i: int = 0 if aval else pylones.size() - 1
		var d_nez: float = 0.0 if aval else L
		if _compression(pylones[i]) or hauteur_mesuree(i):
			continue
		# (tête imposée : le pylône reste celui de la fiche)
		if (DonneesStation.table("TETES_IMPOSEES").get(String(name), {}) as Dictionary).has(int((pylones[i] as Dictionary).get("k", -1))):
			continue
		# (pylône d'extrémité à plus de NEZ_PYLONE : pas de pylône de nez, c'est la batterie de galets du nez de gare
		# qui fait le raccord, en compression quand la ligne monte — pas d'angle hors des galets)
		if absf(float(pylones[i]["d"]) - d_nez) >= NEZ_PYLONE:
			continue
		var y_gare: float = terrain(d_nez) + H_CABLE_GARE
		# (sens de la ligne au-delà du nez : le pylône d'extrémité, sauf s'il devient lui-même le pylône de nez, à
		# hauteur de gare : alors le suivant)
		var convertir: bool = absf(float(pylones[i]["d"]) - d_nez) < NEZ_TSF_CONVERTIR
		var k: int = i
		if convertir and pylones.size() > 1:
			k = 1 if aval else pylones.size() - 2
		var dk: float = absf(float(pylones[k]["d"]) - d_nez)
		if _tetes[k] <= y_gare + maxf(0.5, 0.02 * dk):
			continue                # (ligne qui descend en quittant la gare : angle saillant, un porteur convient)
		var d_c: float = NEZ_TSF_C if aval else L - NEZ_TSF_C
		var compo: Array = [[6, "C"]]
		if convertir:
			var p: Dictionary = (pylones[i] as Dictionary).duplicate()
			p["d"] = minf(float(p["d"]), d_c) if aval else maxf(float(p["d"]), d_c)
			p["montee"] = compo
			p["descente"] = compo.duplicate(true)
			p["galets_nez"] = true
			if p.has("x"):
				p["x"] = decalage_montee(float(p["d"]))
			pylones[i] = p
			continue
		# (k = −1 : pas dans les données ; precalcul_geometrie ne l'écrit pas comme un pylône de croisement)
		var nv: Dictionary = {"d": d_c, "montee": compo, "descente": compo.duplicate(true), "h": H_CABLE_GARE, "reconstitue": true,
			"k": -1, "galets_nez": true}
		if (pylones[0] as Dictionary).has("x"):
			nv["x"] = decalage_montee(d_c)
		if aval:
			pylones.insert(0, nv)
			_tetes.insert(0, y_gare)
		else:
			pylones.append(nv)
			_tetes.append(y_gare)


## Galets des pylônes de compression posés au nez des TSF (_compressions_nez_tsf) : six par défaut, quelle que soit la
## pente prise en quittant la gare — 26° sur 6 galets aux Grandes Combes et à la Dzeleuna, 4,5° par galet (audit des
## 3 Vallées et de Chamonix, 12/12/2026). Lignes aux hauteurs calculées : nombre ESTIMÉ d'après l'angle du câble,
## 1° par galet comme les compressions recomposées (_composer_estimee), nombre pair, 24 au plus (deux trains de 12) ;
## jamais moins qu'avant.
func _galets_nez_tsf() -> void:
	if _tetes.size() != pylones.size():
		return
	var calc: bool = _hauteurs_calculees()
	for i in range(pylones.size()):
		var p: Dictionary = pylones[i]
		if not bool(p.get("galets_nez", false)) or not _compression(p):
			continue
		# (hauteurs données : le pylône intercalé ici n'est pas dans les données, son nombre de galets non plus — repris
		# seulement au-delà de 2,1° par galet ; Chavanette, 2,95° sur 6 galets, audit du 28/12/2026)
		if not calc and (not bool(p.get("reconstitue", false)) \
				or maxf(absf(deviation_pylone(i, true)), absf(deviation_pylone(i, false))) <= deg_to_rad(2.1) * 6.0):
			continue
		var q: Dictionary = p.duplicate(true)
		for montee in [true, false]:
			var cle: String = "montee" if montee else "descente"
			var compo: Array = q.get(cle, [])
			if compo.size() != 1 or String(compo[0][1]) != "C":
				continue
			var n0: int = int(compo[0][0]) if compo[0][0] != null else 2
			var n_g: int = int(ceil(absf(rad_to_deg(deviation_pylone(i, montee))) / 1.0))
			n_g = mini(n_g + (n_g % 2), 24)
			if n_g > n0:
				q[cle] = [[n_g, "C"]]
		pylones[i] = q


## Têtes imposées (altitude dans le repère de la ligne, origine au sol de la gare aval), par rang dans les données
## (« k ») : profils réglés à la main là où le calcul ne trouve pas seul ; un pylône d'extrémité imposé reste à sa place.
## Cas réglés (retours d'essai 29/11–03/12/2026, profils SageMath) : TCD de la Daille P1–P3 (creux régulier, 5,7° par
## appui), Vallon de l'Iseran P1–P2 (24,4° partagés nez/P1), Cugnai (deux derniers pylônes), Fresse P2.


func _imposer_tetes() -> void:
	if teleski() and _tetes.size() == pylones.size():
		for it in range(pylones.size()):
			# (tête fixée par la trace : la hauteur minimale y est déjà comptée au-dessus du relief d'origine, et la neige
			# remontée d'autant ; comptée une seconde fois au-dessus de la trace, elle met le câble hors de portée)
			if tetes_trace and not bool((pylones[it] as Dictionary).get("croisement", false)):
				continue
			if (pylones[it] as Dictionary).has("h_min"):
				_tetes[it] = maxf(_tetes[it], _sol_teleski(float(pylones[it]["d"])) + float(pylones[it]["h_min"]))
	var imp: Dictionary = DonneesStation.table("TETES_IMPOSEES").get(String(name), {})
	if imp.is_empty() or _tetes.size() != pylones.size():
		return
	for ii in range(pylones.size()):
		var kk: int = int(pylones[ii].get("k", -1))
		if imp.has(kk):
			_tetes[ii] = float(imp[kk])


func _pylones_de_nez(L: float) -> void:
	_nez_par_pylone = [false, false]
	if pylones.is_empty() or _tetes.size() != pylones.size():
		return
	var imp: Dictionary = DonneesStation.table("TETES_IMPOSEES").get(String(name), {})
	_imposer_tetes()
	_compressions_nez_tsf(L)
	var n: int = pylones.size() - 1
	# (un pylône de compression en première ou dernière place fait le raccord, même plus loin : c'est lui
	# le P1 du schéma, la batterie sans numéro à côté décalait la lecture de la ligne)
	# (« fixe » : place et hauteur mesurées au laser, la batterie du nez fait le reste du raccord)
	if not imp.has(int(pylones[0].get("k", -1))) and not bool(pylones[0].get("fixe", false)) and not hauteur_mesuree(0) and (float(pylones[0]["d"]) < NEZ_PYLONE or (_compression(pylones[0]) and float(pylones[0]["d"]) < NEZ_PYLONE_C)):
		_nez_par_pylone[0] = true
		_caler_pylone_nez(0, 0.0)
	if n > 0 and not imp.has(int(pylones[n].get("k", -1))) and not bool(pylones[n].get("fixe", false)) and not hauteur_mesuree(n) and (L - float(pylones[n]["d"]) < NEZ_PYLONE or (_compression(pylones[n]) and L - float(pylones[n]["d"]) < NEZ_PYLONE_C)):
		_nez_par_pylone[1] = true
		_caler_pylone_nez(n, L)
	if _nez_par_pylone[0] or _nez_par_pylone[1]:
		_garde_au_sol(true)                # (la portée voisine ne doit pas y laisser sa garde)
	_imposer_tetes()                       # (la garde ne les relève pas)


func _galets_batterie(dev: float) -> int:
	return clampi(2 * int(ceil(rad_to_deg(absf(dev)) / 2.0)), 4, 16)


func _demi_batterie(dev: float) -> float:
	if absf(dev) < deg_to_rad(0.8):
		return 0.0
	return (_galets_batterie(dev) - 1) * PyloneRemontee.PAS_GALET * 0.5


## Pente (m/m) de la ligne en quittant la gare (aval ou amont), au
## croisement avec l'horizontale de la gare.
func _pente_nez(aval: bool, montee: bool) -> float:
	var L: float = longueur_h()
	if aval:
		return (_y_chainette(_h_nez[0] + 0.5, montee) - _y_nez(true)) / 0.5
	return (_y_chainette(L - _h_nez[1] - 0.5, montee) - _y_nez(false)) / 0.5


## Hauteur du câble au nez d'une gare : à hauteur de quai, plus la levée d'un sabot cintré placé DANS la gare
## (téléphériques, Telepherique._preparer_nez) ; 0 ailleurs.
var _leve_nez: Array = [0.0, 0.0]


func _y_nez(aval: bool) -> float:
	return terrain(0.0 if aval else longueur_h()) + H_CABLE_GARE + float(_leve_nez[0 if aval else 1])


# --- 3S : câbles raccordés sur les sabots et aux nez des gares ---------------------
## Retour d'utilisateur, 25/10/2026 (photo à l'appui) : « regarde l'angle du câble à
## la sortie du pylône, pareil aux entrées en gare — il y a un angle entre la
## ligne et la gare ». Les chaînettes se coupaient en pointe à la tête des
## pylônes et au nez des gares ; le porteur, lui, se couche sur le sabot
## cintré et entre en gare tangent au rail. Raccord d'Hermite (valeur et
## pente des chaînettes de part et d'autre) sur la longueur du sabot, et du
## rail horizontal de la gare à la ligne sur NEZ_3S m.
const NEZ_3S: float = 12.0


static func l_sabot_3s(p: Dictionary) -> float:
	if p.has("l_aval"):
		return float(p["l_aval"]) + float(p["l_amont"])
	var n_g: int = int((p.get("montee", [[6, "S"]])[0] as Array)[0])
	return clampf(n_g * 0.6, 7.0, 26.0)


## Bouts d'une poutre de sabot, en abscisse de la ligne ; elle peut être décentrée sur le sommet de la chaînette.
static func bouts_sabot_3s(p: Dictionary) -> Vector2:
	var a: float = float(p["d"])
	if p.has("l_aval"):
		return Vector2(a - float(p["l_aval"]), a + float(p["l_amont"]))
	var h: float = l_sabot_3s(p) * 0.5
	return Vector2(a - h, a + h)


func _pente_chainette(d: float, montee: bool) -> float:
	return (_y_chainette(d + 0.25, montee) - _y_chainette(d - 0.25, montee)) / 0.5


static func _hermite(t: float, y0: float, y1: float, m0: float, m1: float, l: float) -> float:
	var t2: float = t * t
	var t3: float = t2 * t
	return (2.0 * t3 - 3.0 * t2 + 1.0) * y0 + (t3 - 2.0 * t2 + t) * l * m0 \
		+ (-2.0 * t3 + 3.0 * t2) * y1 + (t3 - t2) * l * m1


func _y_lisse_3s(d: float, montee: bool) -> float:
	var L: float = longueur_h()
	if d < NEZ_3S:
		var y0: float = terrain(0.0) + H_CABLE_GARE
		return _hermite(clampf(d / NEZ_3S, 0.0, 1.0), y0, _y_chainette(NEZ_3S, montee), 0.0, _pente_chainette(NEZ_3S, montee), NEZ_3S)
	if d > L - NEZ_3S:
		var y1: float = terrain(L) + H_CABLE_GARE
		var da: float = L - NEZ_3S
		return _hermite(clampf((d - da) / NEZ_3S, 0.0, 1.0), _y_chainette(da, montee), y1, _pente_chainette(da, montee), 0.0, NEZ_3S)
	for p in pylones:
		var b: Vector2 = bouts_sabot_3s(p)
		if d > b.x and d < b.y:
			var arc: Array = arc_sabot_3s(b.x, b.y, montee)
			if not arc.is_empty():
				return _y_arc(d, arc)
			return _hermite((d - b.x) / (b.y - b.x), _y_chainette(b.x, montee), _y_chainette(b.y, montee),
				_pente_chainette(b.x - 0.3, montee), _pente_chainette(b.y + 0.3, montee), b.y - b.x)
	return _y_chainette(d, montee)


## Sabot du 3S en ARC DE CERCLE de rayon constant (retour d'utilisateur, 06/11/2026, P3 de l'Olympique : « le
## truc qui porte les câbles et donc les câbles doivent faire une courbe d'arc de cercle, et là ton truc est
## plat vers la vallée et sa courbure augmente vers la gare amont » — le raccord d'Hermite y concentrait la
## courbure vers l'amont, et le porte-à-faux aval suivait la portée, presque droit). Le cercle est tangent aux
## deux tangentes des portées aux bouts du sabot (d0 aval, d1 amont), à égale distance de leur intersection :
## le bout le plus proche de l'intersection est le point de tangence, l'autre bout est relié à l'arc par sa
## tangente, droite. Rend [d0, y0, m0, d1, y1, m1, de, ds, cx, cy, r], vide si le sabot n'est pas convexe.
func arc_sabot_3s(d0: float, d1: float, montee: bool) -> Array:
	var y0: float = _y_chainette(d0, montee)
	var y1: float = _y_chainette(d1, montee)
	var m0: float = _pente_chainette(d0 - 0.3, montee)
	var m1: float = _pente_chainette(d1 + 0.3, montee)
	if m0 - m1 < 0.002:
		return []
	# intersection des tangentes : y0 + m0 (x - d0) = y1 + m1 (x - d1)
	var xi: float = (y1 - y0 + m0 * d0 - m1 * d1) / (m0 - m1)
	if xi <= d0 or xi >= d1:
		return []
	var yi: float = y0 + m0 * (xi - d0)
	var u0: Vector2 = Vector2(1.0, m0).normalized()
	var u1: Vector2 = Vector2(1.0, m1).normalized()
	var t: float = minf(Vector2(xi - d0, yi - y0).length(), Vector2(d1 - xi, y1 - yi).length())
	var e: Vector2 = Vector2(xi, yi) - u0 * t
	var x: Vector2 = Vector2(xi, yi) + u1 * t
	var dth: float = u0.angle_to(u1)       # < 0 : le câble tourne vers le bas (convexe)
	var r: float = t / tan(absf(dth) * 0.5)
	var c: Vector2 = e + Vector2(u0.y, -u0.x) * r
	return [d0, y0, m0, d1, y1, m1, e.x, x.x, c.x, c.y, r]


## Ouvrage à deux appuis (P3 de l'Olympique) : la portée aval s'arrête à la pointe du sabot (d − l_aval), à
## l'altitude qui rend l'arc tangent aux deux portées. L'arc est tangent à la portée amont au bout amont du sabot
## (d + l_amont) ; à la pointe, la tangente de l'arc vaut 2φ − θ1 (φ : pente de la corde). On cherche
## l'altitude de la pointe où la portée aval (depuis l'appui précédent xa, ya) arrive avec cette pente.
## Mis en cache par pylône et par brin (les têtes bougent pendant la construction : clé sur elles).
var _appuis_arc: Dictionary = {}


func _appui_arc(i: int, xa: float, ya: float, montee: bool) -> Vector2:
	var p: Dictionary = pylones[i]
	var d: float = float(p["d"])
	var a_c: float = _a_montee if montee else _a_descente
	var cle: String = "%d|%s|%.3f|%.3f|%.3f|%.3f" % [i, montee, xa, ya, _tetes[i], a_c]
	if _appuis_arc.has(cle):
		return _appuis_arc[cle]
	var xe: float = d - float(p.get("l_aval", p["appui_aval"]))
	var xx: float = d + float(p.get("l_amont", 0.0))
	# portée amont : de la tête au support suivant (tête suivante ou nez de la gare amont)
	var xn: float
	var yn: float
	if i + 1 < pylones.size():
		xn = float(pylones[i + 1]["d"])
		yn = _tetes[i + 1]
	else:
		xn = longueur_h() - _h_nez[1]
		yn = terrain(longueur_h()) + H_CABLE_GARE
	var y1: float = chainette(xx, d, _tetes[i], xn, yn, a_c)
	var th1: float = atan((chainette(xx + 0.25, d, _tetes[i], xn, yn, a_c) - chainette(xx - 0.25, d, _tetes[i], xn, yn, a_c)) / 0.5)
	var ecart := func(ye: float) -> float:
		var phi: float = atan2(y1 - ye, xx - xe)
		var m: float = (chainette(xe + 0.25, xa, ya, xe, ye, a_c) - chainette(xe - 0.25, xa, ya, xe, ye, a_c)) / 0.5
		return atan(m) - (2.0 * phi - th1)
	# altitude de la pointe : bornée par la donnée (appui relevé) ± 15 m, résolue par dichotomie
	var y_ref: float = float(p["appui_alt"]) - y_origine
	var lo: float = y_ref - 15.0
	var hi: float = y_ref + 15.0
	var flo: float = ecart.call(lo)
	var r: Vector2 = Vector2(d - float(p["appui_aval"]), y_ref)
	if flo * float(ecart.call(hi)) < 0.0:
		for k in range(48):
			var mi: float = (lo + hi) * 0.5
			var fm: float = ecart.call(mi)
			if fm * flo <= 0.0:
				hi = mi
			else:
				lo = mi
				flo = fm
		r = Vector2(xe, (lo + hi) * 0.5)
	_appuis_arc[cle] = r
	return r


static func _y_arc(d: float, a: Array) -> float:
	if d < float(a[6]):
		return float(a[1]) + float(a[2]) * (d - float(a[0]))
	if d > float(a[7]):
		return float(a[4]) + float(a[5]) * (d - float(a[3]))
	var r: float = a[10]
	var dx: float = d - float(a[8])
	return float(a[9]) + sqrt(maxf(r * r - dx * dx, 0.0))


## Hauteur du câble (chaînette) à la distance d, brin montée ou descente ;
## aux nez, raccord parabolique sur 2 h (l'arc de la batterie de galets).
const SABOT_TPH: float = 16.0   # sabot de pylône des va-et-vient (photo de profil de la Grande Motte : ~17 m)
const SABOT_PORTIQUE: float = 2.4   # portiques bas (PyloneTreillis._construire_portique) : balancier à deux galets
var _sabot_vv: float = 0.0


## Longueur du sabot des pylônes de cette ligne à va-et-vient : le câble n'y est courbé que là où il est vraiment porté (sur
## les portiques de la ligne de service, l'arc de 16 m d'un grand sabot flottait de part et d'autre de deux galets).
func pylone_ancien() -> bool:
	return String(reglage("pylones", "")) in PyloneTphAncien.FORMES


func sabot_vv() -> float:
	if _sabot_vv <= 0.0:
		_sabot_vv = SABOT_PORTIQUE if String(reglage("pylones", "")) == "portiques" else clampf(float(reglage("sabot_pylone", SABOT_TPH)), 3.0, 24.0)
	return _sabot_vv


func y_cable(d: float, montee: bool = true) -> float:
	if not montee and famille == "perche_debrayable":
		var i1: int = premier_retour()
		if i1 >= 0 and d < d_appui(i1, false):
			# (droit du premier pylône jusque sous la grande poulie de renvoi : le coude est sur la poulie, pas devant
			# la gare — retour d'utilisateur du 18/11/2026)
			var d1: float = d_appui(i1, false)
			# (tangente au bas de la poulie, puis la chaînette : sur une longue portée — le Redon — ce retour était droit
			# comme une règle ; 01/01/2027)
			var rt: Vector2 = _retour_tkd()
			var u: float = clampf(d, 0.0, d1)
			return rt.x - rt.y * u + pow(u + _retour_tkd_f.y, 2.0) * _retour_tkd_f.x
		return _y_cable_brut(d, false) + surhausse_retour_tkd(d)
	return _y_cable_brut(d, montee)


func _y_cable_brut(d: float, montee: bool = true) -> float:
	if tricable():
		return _y_lisse_3s(d, montee)
	var L: float = longueur_h()
	# batterie du nez : de l'horizontale de la gare à la chaînette, raccord d'Hermite (valeur et pente de la chaînette au
	# bout de la batterie). Avant, une parabole à la pente prise au milieu de la batterie : sur une portée raide peu tendue
	# (chaînette très courbe au pied), le câble cassait de 1,7 à 2,9° au dernier galet (Véran, audit du 22/12/2026)
	var h: float = _h_nez[0]
	if h > 0.0 and d < 2.0 * h:
		var x1: float = 2.0 * h
		return _hermite(maxf(d, 0.0) / x1, terrain(0.0) + H_CABLE_GARE, _y_chainette(x1, montee), 0.0,
			_pente_chainette(x1 + 0.25, montee), x1)
	h = _h_nez[1]
	if h > 0.0 and L - d < 2.0 * h:
		var u1: float = 2.0 * h
		return _hermite(maxf(L - d, 0.0) / u1, terrain(L) + H_CABLE_GARE, _y_chainette(L - u1, montee), 0.0,
			-_pente_chainette(L - u1 - 0.25, montee), u1)
	if vaetvient() and (d > L or d < 0.0):
		# gare en porte-à-faux (réglage « arrivee_pente ») : le câble y garde la pente de son arrivée jusqu'au quai
		var ap: String = String(reglage("arrivee_pente", ""))
		if (d > L and ap in ["amont", "les_deux"]) or (d < 0.0 and ap in ["aval", "les_deux"]):
			var xe: float = L if d > L else 0.0
			var e: float = 0.5 if d > L else -0.5
			var ye: float = _y_chainette(xe, montee)
			return ye + (ye - _y_chainette(xe - e, montee)) / e * (d - xe)
	if vaetvient():
		for p in pylones:
			var a_p: float = float(p["d"])
			var ls: float = sabot_vv()
			if absf(d - a_p) < ls * 0.5:
				var d0: float = a_p - ls * 0.5
				var d1: float = a_p + ls * 0.5
				return _hermite((d - d0) / ls, _y_chainette(d0, montee), _y_chainette(d1, montee),
					_pente_chainette(d0 - 0.3, montee), _pente_chainette(d1 + 0.3, montee), ls)
	for r in _raccords[0 if montee else 1]:
		if d < r[0] - r[1]:
			break
		if d <= r[0] + r[1]:
			# Hermite cubique entre les deux tangentes de la chaînette
			var u: float = (d - (r[0] - r[1])) / (2.0 * r[1])
			var u2: float = u * u
			var u3: float = u2 * u
			var ld: float = 2.0 * r[1]
			return (2.0 * u3 - 3.0 * u2 + 1.0) * r[2] + (u3 - 2.0 * u2 + u) * ld * r[3] \
					+ (-2.0 * u3 + 3.0 * u2) * r[4] + (u3 - u2) * ld * r[5]
	return _y_chainette(d, montee)


## Au droit d'un pylône, le câble suit l'arc du train de galets au lieu de casser
## en un point (retour d'utilisateur, 02/11/2026 : ruptures d'angle avant les galets,
## câble au-dessus ou en dessous) : pour chaque brin, [d, demi-longueur, y0, pente0, y1, pente1].
var _raccords: Array = [[], []]


## TKD : pylônes que le brin retour survole sans les toucher (retour d'utilisateur du 27/11/2026 : « sur la ligne de
## descente il n'y a pas de poulie de compression ; si besoin il n'y a pas de poulie du tout et le câble de descente
## passe très haut ») : le retour ne s'appuie que sur des poulies porteuses, donc seulement aux sommets de son profil —
## l'enveloppe convexe par-dessus des têtes (et des deux gares) ; les pylônes dessous (creux) restent libres.
var _retour_libre: Dictionary = {}       # indice de pylône → true


## (la chaînette du retour pend : sur une longue portée, elle repasserait sous la tête d'un pylône survolé — il porte
## alors, on le rend et on recommence, tant qu'un survolé n'a pas GARDE_RETOUR_LIBRE au-dessus de sa tête)
const GARDE_RETOUR_LIBRE: float = 0.5
## Hauteur au plus d'un retour qui passe libre au-dessus de la place de sa poulie. Sans borne, il franchissait les creux tendu
## d'une crête à l'autre, à 22,8 m de la neige au Ferrand Sud, virage compris (retour d'essai du 30/12/2026 : « la ligne
## retour dans la stratosphère »). Reportage de cette ligne : une poulie par brin à CHAQUE pylône, creux et virage compris, le
## retour 1 à 1,5 m plus haut que la montée. Au-delà, le pylône le tient par une poulie de compression. ESTIMÉ.
const HAUT_RETOUR_LIBRE: float = 1.5


func _calculer_retour_libre() -> void:
	_retour_libre = {}
	if famille != "perche_debrayable" or _tetes.size() != pylones.size() or pylones.size() < 2:
		return
	var portants: Dictionary = {maxi(premier_retour(), 0): true}
	# (virage : sans poulie, rien ne dévierait le câble)
	for iv in _virages_axe:
		portants[iv] = true
	for _it in range(pylones.size()):
		_enveloppe_retour(portants)
		var pire: int = -1
		var g_min: float = GARDE_RETOUR_LIBRE
		var g_max: float = HAUT_RETOUR_LIBRE
		var haut: int = -1
		for i in _retour_libre:
			if bool(pylones[i].get("sans_retour", false)):
				continue
			var g: float = _y_chainette(d_appui(i, false), false) - _tetes[i]
			if g < g_min:
				g_min = g
				pire = i
			if g > g_max:
				g_max = g
				haut = i
		# (d'abord les trop bas ; puis le plus haut, tenu : la portée d'à côté baisse avec lui)
		if pire < 0:
			pire = haut
		if pire < 0:
			return
		portants[pire] = true


## Téléski à axe coudé : là où l'axe va en biais sur la droite des gares, les deux brins ne passent pas au pylône à la même
## abscisse (le pylône est d'équerre à l'axe) : ±voie/2 · sin(biais) · cos(biais), 0,45 m à 18°. Comptés à la même, le câble pliait à
## côté de ses poulies (Ferrand Nord P10 : 26 cm dans la roue, 30/12/2026). Pylônes de virage : 0, leur poulie est au coude.
var _virages_axe: Dictionary = {}         # indice de pylône → true : l'axe y tourne de plus de ANGLE_VIRAGE_AXE
const ANGLE_VIRAGE_AXE: float = 0.05      # rad (VirageTkd.ANGLE_MINI)
var _biais: Dictionary = {}               # indice de pylône → décalage du brin montée (m) ; retour : l'opposé


func _calculer_biais() -> void:
	_biais = {}
	_virages_axe = {}
	# (appui en biais sous la ligne, pylône « dd_voies » : la voie de droite, vue vers l'amont, porte plus loin que l'autre)
	for j in range(pylones.size()):
		if (pylones[j] as Dictionary).has("dd_voies"):
			_biais[j] = signf(_x_brin(true)) * 0.5 * float(pylones[j]["dd_voies"])
	if not teleski() or not axe_coude:
		return
	var L: float = longueur_h()
	for i in range(pylones.size()):
		var d: float = float(pylones[i]["d"])
		var x: float = float((pylones[i] as Dictionary).get("x", 0.0))
		var a: Vector2 = Vector2(float(pylones[i - 1]["d"]), float((pylones[i - 1] as Dictionary).get("x", 0.0))) if i > 0 else Vector2.ZERO
		var b: Vector2 = Vector2(float(pylones[i + 1]["d"]), float((pylones[i + 1] as Dictionary).get("x", 0.0))) if i < pylones.size() - 1 else Vector2(L, 0.0)
		var a_in: float = atan2(x - a.y, maxf(d - a.x, 0.01))
		var a_out: float = atan2(b.y - x, maxf(b.x - d, 0.01))
		if absf(a_out - a_in) > ANGLE_VIRAGE_AXE:
			_virages_axe[i] = true
		if absf(a_out - a_in) < 0.002 and absf(a_in) > 0.002:
			_biais[i] = -_x_brin(true) * sin(a_in) * cos(a_in)


## Abscisse où le brin porte sur le pylône i.
func d_appui(i: int, montee: bool) -> float:
	var d: float = float(pylones[i]["d"])
	if _biais.is_empty():
		return d
	return d + (1.0 if montee else -1.0) * float(_biais.get(i, 0.0))


func _enveloppe_retour(portants: Dictionary) -> void:
	_retour_libre = {}
	var L: float = longueur_h()
	var pts: Array = [[_h_nez[0], terrain(0.0) + H_CABLE_GARE, -1]]
	for i in range(pylones.size()):
		if bool(pylones[i].get("sans_retour", false)):
			_retour_libre[i] = true          # (pas de pylône de retour : RemonteesDomaine.RETOUR_SANS)
			continue
		pts.append([d_appui(i, false), _tetes[i], i])
	pts.append([L - _h_nez[1], terrain(L) + H_CABLE_GARE, -1])
	var change: bool = true
	while change:
		change = false
		for k in range(1, pts.size() - 1):
			var a: Array = pts[k - 1]
			var b: Array = pts[k]
			var c: Array = pts[k + 1]
			# (le premier pylône garde sa poulie : le retour y arrive de la poulie de renvoi, en biais)
			if int(b[2]) < 0 or portants.has(int(b[2])):
				continue
			var p_in: float = (float(b[1]) - float(a[1])) / maxf(float(b[0]) - float(a[0]), 0.01)
			var p_out: float = (float(c[1]) - float(b[1])) / maxf(float(c[0]) - float(b[0]), 0.01)
			if p_out > p_in + 1e-4:
				_retour_libre[int(b[2])] = true
				pts.remove_at(k)
				change = true
				break


## Fiche du pylône en d s'il est un grand pylône à cadres (PyloneCadres : long train courbe), vide sinon.
func _fiche_cadres(d: float) -> Dictionary:
	if famille != "cabine_funitel":
		return {}
	var f: Dictionary = PyloneFunitel.fiche(reglage("dessin_pylones", {}), d)
	return f if PyloneRemontee.Cadres.forme(f) else {}


func _preparer_raccords() -> void:
	_raccords = [[], []]
	_voies_variables = pylones.any(func(p: Variant) -> bool: return (p as Dictionary).has("l_voie"))
	_calculer_biais()
	_calculer_retour_libre()
	# (téléskis : aucun raccord, le câble suit la roue elle-même — PouliesTk)
	if tricable() or vaetvient() or teleski() or _tetes.size() != pylones.size():
		return
	var n: int = pylones.size()
	for k in [0, 1]:
		var montee: bool = k == 0
		for i in range(n):
			if not montee and _retour_libre.has(i):
				continue
			var p: Dictionary = pylones[i]
			var n_pos: int = 0
			var groupes: Array = p.get("montee" if montee else "descente", [])
			for g in groupes:
				if get("trainage") != null and groupes.size() > 1 and String(g[1]) == "C":
					continue                          # (contre-galets au-dessus des supports : ils n'allongent pas le train)
				var ng: int = int(g[0]) if g[0] != null else 2
				n_pos += ng / 2 if String(g[1]) == "SC" else ng
			if n_pos < 2:
				continue
			var d: float = d_appui(i, montee)
			var h: float = float(n_pos) * PyloneRemontee.PAS_GALET * 0.5
			var fd: Dictionary = _fiche_cadres(d)
			if not fd.is_empty():
				# (long train courbe : son entraxe à lui, compté le long de l'arc et non à l'horizontale)
				h = float(n_pos) * PyloneFunitel.pas_galets(fd) * 0.5
				h *= cos(atan2(_y_chainette(d + h, montee) - _y_chainette(d - h, montee), 2.0 * h))
			if pylone_ancien():
				h = sabot_vv() * 0.5              # (sabot du porteur : le câble y suit toute la déviation)
			if p.has("l_sabot"):
				h = float(p["l_sabot"]) * 0.5     # (sabot dessiné par un édifice de la station)
			if i > 0:
				h = minf(h, (d - float(pylones[i - 1]["d"])) * 0.5 - 0.1)
			if i < n - 1:
				h = minf(h, (float(pylones[i + 1]["d"]) - d) * 0.5 - 0.1)
			if h < 0.3:
				continue
			var e: float = 0.05
			var y0: float = _y_chainette(d - h, montee)
			var y1: float = _y_chainette(d + h, montee)
			(_raccords[k] as Array).append([d, h, y0, (y0 - _y_chainette(d - h - e, montee)) / e,
				y1, (_y_chainette(d + h + e, montee) - y1) / e])


## (Mêmes appuis que _points_appui, parcourus sans recopier la liste : appelé
## des milliers de fois par le calcul des têtes.)
## Tension du câble le long de la ligne (audit du 14/11/2026 : la même partout) : T(y) = T0 + w·y, le câble
## est plus tendu en haut qu'en bas (Grattalu : 121 kN d'écart, 40 % de H) ; et H = T·cos θ dans les
## portées en pente. Paramètre de chaînette de la portée, la moyenne de la ligne gardée (calage inchangé
## en moyenne : les têtes sont recalées par _calculer_tetes). Monocâbles seulement.
func _a_portee(xa: float, ya: float, xb: float, yb: float, montee: bool) -> float:
	var a: float = _a_montee if montee else _a_descente
	if tricable() or vaetvient():
		return a
	if _ligne_moy.x <= 0.0:
		var L: float = longueur_h()
		_ligne_moy = Vector2(cos(atan2(terrain(L) - terrain(0.0), maxf(L, 1.0))), 0.5 * (terrain(0.0) + terrain(L)))
	var cos_p: float = cos(atan2(yb - ya, maxf(xb - xa, 0.1)))
	var dy: float = 0.5 * (ya + yb) - _ligne_moy.y
	return maxf((a / _ligne_moy.x + dy) * cos_p, 0.3 * a)


var _ligne_moy: Vector2 = Vector2.ZERO        # cos de la pente moyenne, altitude moyenne des gares


## Appui penché (pylône « dy_voies » : voie de gauche moins voie de droite, vues vers l'amont, m) : chaque voie a sa hauteur,
## de part et d'autre de celle de l'appui (_tetes) ; 0 partout ailleurs.
var _deniveles: bool = false


func _tete_brin(i: int, montee: bool) -> float:
	if not _deniveles:
		return _tetes[i]
	return float(_tetes[i]) - signf(_x_brin(montee)) * 0.5 * float((pylones[i] as Dictionary).get("dy_voies", 0.0))


## Côté (x) d'un brin en d, compté depuis l'axe : la demi-voie de la ligne, sauf près d'un appui qui a son écart à lui
## (pylône « l_voie »), raccordé tout droit aux appuis voisins et aux gares.
var _voies_variables: bool = false


func x_brin_en(d: float, montee: bool) -> float:
	var x: float = _x_brin(montee)
	if not _voies_variables:
		return x
	var d0: float = 0.0
	var l0: float = voie
	for p in pylones:
		var d1: float = float(p["d"])
		var l1: float = float((p as Dictionary).get("l_voie", voie))
		if d <= d1:
			return signf(x) * 0.5 * lerpf(l0, l1, clampf((d - d0) / maxf(d1 - d0, 0.01), 0.0, 1.0))
		d0 = d1
		l0 = l1
	return signf(x) * 0.5 * lerpf(l0, voie, clampf((d - d0) / maxf(longueur_h() - d0, 0.01), 0.0, 1.0))


func _y_chainette(d: float, montee: bool = true) -> float:
	var n: int = pylones.size()
	var xa: float = _h_nez[0]
	var ya: float = _y_nez(true)
	for i in range(n + 1):
		if i < n and not montee and _retour_libre.has(i):
			continue
		var xb: float
		var yb: float
		if i < n:
			xb = d_appui(i, montee)
			yb = _tetes[i] if not _deniveles else _tete_brin(i, montee)
			# ouvrage à deux appuis : la portée s'arrête au premier, le câble suit ensuite la poutre (_y_lisse_3s)
			if pylones[i].has("appui_aval"):
				var ap: Vector2 = _appui_arc(i, xa, ya, montee)
				xb = ap.x
				yb = ap.y
		else:
			var L: float = longueur_h()
			xb = L - _h_nez[1]
			yb = _y_nez(false)
		if d <= xb or i == n:
			return chainette(clampf(d, xa, xb), xa, ya, xb, yb, _a_portee(xa, ya, xb, yb, montee))
		if i < n:
			xb = d_appui(i, montee)
			yb = _tetes[i] if not _deniveles else _tete_brin(i, montee)
		xa = xb
		ya = yb
	return 0.0


## _y_chainette quand les pylônes sont rangés par abscisse (`xs`), sans ouvrage à deux appuis ni retour libre : la portée
## est cherchée à partir du pylône `k` au lieu de la gare aval. Même valeur.
func _y_chainette_directe(d: float, montee: bool, xs: PackedFloat64Array, k: int) -> float:
	var n: int = xs.size()
	while k > 0 and d <= xs[k - 1]:
		k -= 1
	while k < n and d > xs[k]:
		k += 1
	var xa: float = xs[k - 1] if k > 0 else float(_h_nez[0])
	var ya: float = _tete_brin(k - 1, montee) if k > 0 else _y_nez(true)
	var xb: float
	var yb: float
	if k < n:
		xb = xs[k]
		yb = _tete_brin(k, montee)
	else:
		var L: float = longueur_h()
		xb = L - _h_nez[1]
		yb = _y_nez(false)
	return chainette(clampf(d, xa, xb), xa, ya, xb, yb, _a_portee(xa, ya, xb, yb, montee))


## deviation_pylone par _y_chainette_directe.
func _deviation_directe(i: int, montee: bool, xs: PackedFloat64Array) -> float:
	var d: float = xs[i]
	var e: float = 3.0
	var y0: float = _y_chainette_directe(d - e, montee, xs, i)
	var y1: float = _y_chainette_directe(d, montee, xs, i)
	var y2: float = _y_chainette_directe(d + e, montee, xs, i)
	return atan2(y1 - y0, e) - atan2(y2 - y1, e)


func _x_brin(montee: bool) -> float:
	return (1.0 if montee == sens_droite else -1.0) * voie * 0.5


## TKD : premier pylône qui porte le brin retour (RemonteesDomaine.RETOUR_SANS : « sans_retour ») ; −1 si aucun.
func premier_retour() -> int:
	for i in range(pylones.size()):
		if not bool((pylones[i] as Dictionary).get("sans_retour", false)):
			return i
	return -1


## Téléski en virage (TKD du 3000) : décalage latéral du brin MONTÉE au droit
## de d (interpolé entre les pylônes de virage, nul aux gares) ; la descente
## va droit, elle coupe le virage (retour d'utilisateur, 24/10/2026).
func decalage_montee(d: float) -> float:
	if not teleski() and not axe_coude:
		return 0.0
	if axe_coude and not teleski():
		# coude arrondi sur le train de galets du pylône (B_COUDE de part et d'autre) : en angle vif au milieu du
		# pylône, le câble sortait de 142 mm des galets aux bouts du train, droit (Panoramic P2, banc_batteries)
		for p in pylones:
			var dk: float = float(p["d"])
			if absf(d - dk) < B_COUDE:
				var x0: float = _decalage_brut(dk - B_COUDE)
				var s_in: float = (_decalage_brut(dk) - x0) / B_COUDE
				var s_out: float = (_decalage_brut(dk + B_COUDE) - _decalage_brut(dk)) / B_COUDE
				var t: float = d - (dk - B_COUDE)
				return x0 + s_in * t + (s_out - s_in) * t * t / (4.0 * B_COUDE)
	return _decalage_brut(d)


## Demi-longueur de l'arrondi du câble au droit d'un pylône de ligne coudée (train de 8 galets : 1,82 m ; à 2,2 m, 12 mm à côté des galets des bouts).
const B_COUDE: float = 3.5


func _decalage_brut(d: float) -> float:
	var L: float = longueur_h()
	var d0: float = 0.0
	var x0: float = 0.0
	for p in pylones:
		if not (p as Dictionary).has("x"):
			return 0.0
		var d1: float = float(p["d"])
		var x1: float = float(p["x"])
		if d <= d1:
			return lerpf(x0, x1, clampf((d - d0) / maxf(d1 - d0, 0.01), 0.0, 1.0))
		d0 = d1
		x0 = x1
	return lerpf(x0, 0.0, clampf((d - d0) / maxf(L - d0, 0.01), 0.0, 1.0))


## Décalage du brin descente au droit de d : celui de l'axe pour un téléski coudé, nul sinon.
func decalage_axe(d: float) -> float:
	return decalage_montee(d) if axe_coude else 0.0


## TKD (description d'un utilisateur, 14/11/2026) : au départ, la poulie motrice est bien plus étroite que la
## voie (Ø 1,8 m pour 2,6 m). Elle est décalée côté montée : le brin montée file droit sous le magasin, tangent
## à la poulie ; le brin retour, rentré au dernier pylône par un galet incliné, arrive en biais.
const R_POULIE_TKD: float = 0.9
## La roue motrice d'un TKD est en haut, au niveau du rail du magasin, inclinée vers l'avant dans l'axe du câble :
## le brin montée en descend le long du rail jusqu'au skieur, au nez de la gare (photos du Chardonnet). Le brin
## retour arrive haut du premier pylône et passe sous une grande poulie verticale (même diamètre), 1 m avant
## la roue, qui le remet dans le plan incliné de la roue (retour d'utilisateur, 16/11/2026).
const PENTE_TKD: float = 0.25


## Dénivelé de la roue motrice d'un TKD au-dessus du câble au nez de la gare.
## Gare de départ d'un TKD coudé tournée dans l'axe de sa première portée (TKD du 3000, retour d'essai PC du
## 29/11/2026 : « faut que tu mettes la gare de départ dans l'axe de la ligne de montée ») : le premier pylône est
## décalé de x1 à d1, la gare tourne de rot_aval autour de son nez (origine du repère) — sa boucle (sauf le point
## d'entrée du retour, qui reste celui de la ligne), son nœud, ses collisions, la glissière du magasin.
var rot_aval: float = 0.0


func _calculer_rot_aval() -> void:
	rot_aval = 0.0
	if famille != "perche_debrayable" or pylones.is_empty() or not (pylones[0] as Dictionary).has("x"):
		return
	var d1: float = float(pylones[0]["d"])
	var x1: float = decalage_montee(d1)
	if absf(x1) < 2.0 or d1 < 10.0:
		return
	rot_aval = -atan2(x1, d1)


## Point (ou vecteur) du repère de la gare aval vers celui de la ligne, et l'inverse.
func vers_ligne_aval(p: Vector3) -> Vector3:
	return p if rot_aval == 0.0 else Basis(Vector3.UP, rot_aval) * p


func vers_gare_aval(p: Vector3) -> Vector3:
	return p if rot_aval == 0.0 else Basis(Vector3.UP, -rot_aval) * p


## Centre de la grande poulie de renvoi du brin retour, repère de la GARE aval : son bas touche le plan incliné de
## la roue, sa jante est à JEU_RENVOI_TKD + ECART_RENVOI_TKD de celle de la roue, le long du brin.
## Retour d'essai PWA du 01/12/2026 (TKD du 3000, gare tournée vers la montée) : « écarte et oriente la poulie verticale
## retour de la gare du bas pour qu'elle soit alignée avec la descente et non la montée, et sur la poulie motrice le
## câble fera moins de 180° » : la poulie est dans le plan vertical du brin qui file vers son premier pylône
## (_tangence_retour_tkd), plus seulement dans l'axe de la gare ; le brin quitte la roue tangent, vers ce pylône.
const JEU_RENVOI_TKD: float = 1.0
const ECART_RENVOI_TKD: float = 1.0
func poulie_retour_tkd() -> Vector3:
	var tg: Array = _tangence_retour_tkd()
	var T: Vector2 = tg[0]
	var w: Vector2 = tg[1]
	var sp: float = 2.0 * R_POULIE_TKD + JEU_RENVOI_TKD + ECART_RENVOI_TKD
	var c: Vector2 = T + w * sp
	var th: float = atan(PENTE_TKD)
	var z: float = l_gare - sp
	var zt: float = z + sin(th) * R_POULIE_TKD          # point de tangence côté roue, sur le plan de la roue
	return Vector3(c.x, terrain(0.0) + H_CABLE_GARE + PENTE_TKD * zt + cos(th) * R_POULIE_TKD, c.y)


## Brin retour d'un TKD sur la roue motrice (repère de la gare aval, plan horizontal (x, z)) : [point de tangence,
## direction du brin vers son premier pylône (unitaire), angle de la roue au point de tangence (0 : côté retour dans
## l'axe de la gare, > 0 : en arrière — enroulement de π − a)]. Tangente à la roue menée du premier pylône qui porte
## le retour (RemonteesDomaine.RETOUR_SANS).
var _tangence_c: Array = []
func _tangence_retour_tkd() -> Array:
	_calculer_rot_aval()
	var i1: int = premier_retour()
	var d1: float = d_appui(i1, false) if i1 >= 0 else 100.0
	if _tangence_c.size() == 4 and float(_tangence_c[3]) == d1 + rot_aval * 1000.0:
		return _tangence_c
	var sm: float = signf(_x_brin(true))
	var R: float = R_POULIE_TKD
	var C: Vector2 = Vector2(x_poulie(true), l_gare)
	var q3: Vector3 = vers_gare_aval(Vector3(_x_brin(false), 0.0, -d1))
	var q: Vector2 = Vector2(q3.x, q3.z) - C
	var D: float = maxf(q.length(), R + 0.01)
	var al: float = acos(clampf(R / D, -1.0, 1.0))
	var n1: Vector2 = (q / D).rotated(al)
	var n2: Vector2 = (q / D).rotated(-al)
	var n: Vector2 = n1 if n1.x * -sm > n2.x * -sm else n2
	var T: Vector2 = C + n * R
	var w: Vector2 = (Vector2(q3.x, q3.z) - T).normalized()
	_tangence_c = [T, w, atan2(n.y, -sm * n.x), d1 + rot_aval * 1000.0]
	return _tangence_c


## Brin retour d'un TKD entre le premier pylône et la grande poulie de renvoi : la tangente au bas de la poulie
## menée de la tête du premier pylône (retour d'utilisateur du 18/11/2026 : « le coude du câble retour ne coïncide
## pas avec la poulie verticale en gare aval » — le relevé linéaire ajouté à la courbe du nez supposait la tête du
## premier pylône à la hauteur de la gare, et le câble s'y cassait). [hauteur au nez (d = 0), pente dy/dz].
## Refait à chaque tracé de la boucle (les têtes sont alors définitives).
var _retour_tkd_c: Vector2 = Vector2(NAN, NAN)
func _retour_tkd() -> Vector2:
	if not is_nan(_retour_tkd_c.x):
		return _retour_tkd_c
	var i1: int = premier_retour()
	var d1: float = d_appui(i1, false) if i1 >= 0 else 0.0
	var pc: Vector3 = poulie_retour_tkd()
	if d1 <= 1.0:
		_retour_tkd_c = Vector2(pc.y - R_POULIE_TKD, 0.0)
		_retour_tkd_f = Vector2.ZERO
		return _retour_tkd_c
	var y1: float = _y_cable_brut(d1, false) + surhausse_retour_tkd(d1)
	# repère (z vers la gare, y) : tête en (−d1, y1), centre de la poulie en (pc.z, pc.y) ; la tangente passe
	# SOUS la poulie (le centre à gauche du sens de marche vers +z)
	var zl: float = vers_ligne_aval(Vector3(pc.x, 0.0, pc.z)).z
	var x1: float = zl + d1
	# flèche : la même tension que les autres portées du retour ; un câble vide ne descend pas sous GARDE_PORTEE_RETOUR du sol
	# tant qu'il y est plus haut quand il est droit (tendu davantage : ESTIMÉ)
	var k: float = 0.5 / maxf(_a_portee(0.0, pc.y - R_POULIE_TKD, d1, y1, false), 50.0)
	for essai in range(7):
		var bas: float = y1 - k * x1 * x1
		var v: Vector2 = Vector2(x1, pc.y - bas)
		var a: float = atan2(v.y, v.x) - asin(clampf(R_POULIE_TKD / maxf(v.length(), 1e-3), -1.0, 1.0))
		_retour_tkd_c = Vector2(bas + tan(a) * d1, tan(a))
		_retour_tkd_f = Vector2(k, zl)
		var garde: float = INF
		for j in range(1, 20):
			var d: float = d1 * float(j) / 20.0
			garde = minf(garde, _retour_tkd_c.x - _retour_tkd_c.y * d + pow(d + zl, 2.0) * k - terrain(d))
		if garde >= GARDE_PORTEE_RETOUR:
			break
		k *= 0.6 if essai < 5 else 0.0
	return _retour_tkd_c


const GARDE_PORTEE_RETOUR: float = 3.0     # m ESTIMÉ : un skieur passe dessous
var _retour_tkd_f: Vector2 = Vector2.ZERO  # [courbure/2 (1/m), recul de la poulie derrière le nez (m)]


## Brin retour d'un TKD plus haut que celui de montée sur toute la ligne (retour d'utilisateur du 16/11/2026 :
## « les pylônes sont entre le câble de montée et le câble de descente et la ligne de descente est plus haute que
## celle de montée ») : DY_RETOUR_TKD du départ au dernier pylône, puis raccord droit jusqu'à la poulie de retour
## de la gare amont, horizontale, où les deux brins se rejoignent.
const DY_RETOUR_TKD: float = 1.5
const RACCORD_RETOUR_MIN: float = 30.0
func surhausse_retour_tkd(d: float) -> float:
	if famille != "perche_debrayable" or pylones.is_empty():
		return 0.0
	var L: float = longueur_h()
	# (raccord depuis le dernier pylône à RACCORD_RETOUR_MIN au moins de la gare amont : au Col du Palet, le P14 à
	# 11 m de l'arrivée faisait perdre au retour 1,5 m sur 11 m, poulie retour bien plus haute que celle de montée —
	# point 7, « le bazar »)
	var k: int = pylones.size() - 1
	while k > 0 and L - float(pylones[k]["d"]) < RACCORD_RETOUR_MIN:
		k -= 1
	var dn: float = d_appui(k, false)
	if d <= dn:
		return DY_RETOUR_TKD
	return DY_RETOUR_TKD * clampf((L - d) / maxf(L - dn, 1.0), 0.0, 1.0)


## Centre (x) de la poulie motrice d'un TKD, repère de la ligne ; 0 ailleurs.
func x_poulie(aval: bool) -> float:
	if not aval or famille != "perche_debrayable":
		return 0.0
	return signf(_x_brin(true)) * (voie * 0.5 - R_POULIE_TKD)


## Rentrée latérale du brin retour d'un TKD, de 0 au dernier pylône à 2·(voie/2 − R) au nez de la gare.
func decalage_descente(d: float) -> float:
	if famille != "perche_debrayable":
		return 0.0
	var i1: int = premier_retour()
	var d1: float = d_appui(i1, false) if i1 >= 0 else longueur_h()
	if d >= d1:
		return 0.0
	# (droit de la poulie de renvoi au premier pylône du retour, repère de la ligne : _tangence_retour_tkd)
	var pc: Vector3 = vers_ligne_aval(poulie_retour_tkd())
	var xd: float = _x_brin(false)
	return (pc.x - xd) * (1.0 - (pc.z + maxf(d, 0.0)) / maxf(pc.z + d1, 0.01)) if pc.z > -d1 else 0.0


## Téléski à tracé coudé (TKD du 3000, orthophoto IGN) : les "x" des pylônes décalent l'AXE, les deux brins le
## suivent et les pylônes portent les deux brins, tournés sur la bissectrice ; sans lui, seul le brin montée se
## décale et la descente coupe le virage (24/10/2026).
var axe_coude: bool = false


## Sol réel sous un point (x, z) du repère de la ligne : posé par
## RemonteesDomaine (relief affiché) ; à défaut, le profil sous l'axe.
var sol_local: Callable = Callable()
## Sol de calcul de la ligne (voir ReliefBuilder.hauteur_ligne) ; _sol : le sol affiché.
var sol_garde: Callable = Callable()
## TKD : tête du pylône posé en z (repère de la ligne), fixée par sa trace damée (CouloirsTkd.tete) ou NAN.
var tete_trace: Callable = Callable()


func _sol_ligne(x: float, z: float) -> float:
	if sol_garde.is_valid():
		return float(sol_garde.call(x, z))
	return _sol(x, z)


func _sol(x: float, z: float) -> float:
	if sol_local.is_valid():
		return float(sol_local.call(x, z))
	return terrain(clampf(-z, 0.0, longueur_h()))


## Tricâble (3S) : pylônes en treillis, deux porteurs par voie, le
## véhicule roule sur les porteurs, le tracteur passe dessous.
func tricable() -> bool:
	return famille == "cabine_3s"


## Téléphérique va-et-vient (classe Telepherique).
func vaetvient() -> bool:
	return false


## Livrée de la ligne (annexe livrees.json) : pour un funitel, elle choisit aussi la cabine, le cadre et l'écart des câbles.
func livree_ligne() -> String:
	return String(DonneesStation.table("TEINTES_CABINES").get(String(name), ""))


## Funitel : écart des deux câbles d'une voie (m).
func e_funitel() -> float:
	return CabineFunitel.ecart(livree_ligne())


const FunitelMarche: GDScript = preload("res://scripts/funitel_marche.gd")
## État d'un funitel à va-et-vient (FunitelMarche) ; vide ailleurs.
var nav: Dictionary = {}


## Va-et-vient à câble continu : deux trains à pinces serrées, un par voie, funitel ou télécabine monocâble (les autres
## funitels sont débrayables, en boucle).
func navette() -> bool:
	return (famille == "cabine_funitel" or monocable()) and bool((reglage("pulse", {}) as Dictionary).get("va_et_vient", false))


## Trains de cabines à pinces serrées sur l'UNIQUE câble, porteur et tracteur à la fois (réglage « pulse.monocable ») : ni
## câble porteur, ni chariot à galets, ni rail de demi-tour ; cabines à la taille de la fiche.
func monocable() -> bool:
	return famille.begins_with("cabine") and famille != "cabine_funitel" and bool((reglage("pulse", {}) as Dictionary).get("monocable", false))


## Quai entre les deux voies d'un va-et-vient (réglage « quai_central ») : caisses tournées d'un demi-tour sous leur suspente,
## portes vers l'intérieur de la boucle.
func quai_central() -> bool:
	return navette() and monocable() and bool(reglage("quai_central", false))


## Du point d'embarquement à la place d'attente sur le quai (m, vers l'extérieur de la voie) : déjà dessus au quai central.
func ecart_quai() -> float:
	return 0.0 if quai_central() else 1.8


## Sens du câble : −1 quand un va-et-vient à câble continu revient, +1 partout ailleurs.
func sens_marche() -> float:
	return float(nav.get("sens", 1.0)) if not nav.is_empty() else 1.0


## Côté (signe de x) du véhicule i en gare : au va-et-vient, il garde sa voie ; ailleurs, le brin du sens de marche.
func cote_vehicule(i: int, monte: bool) -> float:
	return signf(_x_brin(FunitelMarche.train(self, i) == 0) if navette() else _x_brin(monte))


## Ordre de départ du pupitre (mode manuel) : le train à quai ferme ses portes et part. "" : pas de refus.
func depart_quai() -> String:
	if navette() and FunitelMarche.a_quai(self):
		nav["depart"] = true
	return ""


## Portes ouvertes (voyant du pupitre) : ici, funitel à va-et-vient à quai ; les téléphériques ont les leurs.
func portes_ouvertes() -> bool:
	return navette() and FunitelMarche.porte(self) > 0.5


func pulsee() -> bool:
	return reglage("pulse", {}) is Dictionary and not (reglage("pulse", {}) as Dictionary).is_empty()
