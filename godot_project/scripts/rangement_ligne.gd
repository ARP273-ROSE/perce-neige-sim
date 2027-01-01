extends RefCounted
## Fermeture d'une remontée et rangement de ses véhicules : relie LigneRemontee au calcul (rangement_calcul.gd). Conception :
## docs/FERMETURE_STATION.md. Une instance par ligne, commune à tous les tronçons d'une chaîne ; créée par
## rangement_station.gd, jamais avec `--sans-rangement`.
## Boucle débrayable, seule ou en tronçons enchaînés (`fine`) : appelée à chaque pas de la ligne, véhicules rangés un à un.
## Les autres (pinces fixes, téléskis, va-et-vient, marche pulsée, tronçons où un siège sur deux seulement passe à l'autre
## ligne) se vident puis s'arrêtent : pas de garage.
## Tronçons enchaînés : le calcul voit une seule boucle, du quai du bas au quai du haut et retour (`_segs`). Un siège dessiné
## n'appartient qu'à son tronçon : au passage de la gare intermédiaire, le véhicule change de siège dessiné (`_obj`).

const Calcul = preload("res://scripts/rangement_calcul.gd")
const Banderole = preload("res://scripts/banderole_fermee.gd")
const T_REFUS: float = 20.0              # s dans la cabine arrivée avant la pique — ESTIMÉ
const T_ATTENTE: float = 180.0           # s : tronçons voisins encore en construction, au-delà la chaîne s'arrête ou repart simplement — ESTIMÉ
const T_OUBLI: float = 600.0             # s sans personne avant la pique « oubliée allumée » — ESTIMÉ
# encombrement le long du rail et en travers (m), comme outils/rangement_vehicules.py — ESTIMÉ
const BOUT_LANCEUR: float = 2.0          # m de came d'embrayage au bout du lanceur : aucun véhicule n'y reste — ESTIMÉ
const T_COMPTE: float = 30.0             # s entre deux annonces du nombre de véhicules rangés — ESTIMÉ
const T_CHARGES: float = 40.0            # s pour que les derniers embarqués quittent la gare — ESTIMÉ
const CABINES: Array = [[4, 1.6, 1.6], [6, 1.9, 1.8], [8, 2.2, 2.0], [10, 2.5, 2.1], [12, 2.8, 2.2], [16, 3.2, 2.4],
	[24, 4.0, 2.6], [999, 5.0, 2.8]]

var lg: LigneRemontee = null
var c: Calcul = Calcul.new()
var fine: bool = false
var donnees: Dictionary = {}             # {type, ou, part, nombre} : réglage « rangement » de la ligne (premier tronçon)
var donnees_de: Dictionary = {}          # le même, par ligne, d'un fichier d'essai (--rangements=)
var _constr: int = -1
var _masque: bool = false
var _t_monde: float = 0.0
var _pax: Dictionary = {}                # passagers des véhicules qui changent de siège dessiné (_poser_chaine)
var _autres_venus: Dictionary = {}          # « ligne/véhicule » qu'un autre joueur a amené de la ligne
var _pleins: Dictionary = {}             # véhicules qui portent quelqu'un, {numéro du calcul: vrai}
var _monde: bool = false                 # passagers en ligne au dernier relevé
var _t_bord: float = 0.0
var _dit: Dictionary = {}
var _voyages: int = 0
var _quai_vu: bool = false
var _t_seule: float = 0.0
var _t_recu: float = -1e9
var publie: bool = false
var _ch: Array = []                      # tronçons, du bas vers le haut ; vide : ligne seule
var _segs: Array = []                    # [tronçon, place où il commence (s), durée (s)], dans l'ordre du parcours
var _obj: Array = []                     # véhicule → [tronçon, numéro dessiné], ou [] au garage
var _veh: Array = []                     # tronçon → numéro dessiné → véhicule, ou −1
# Chaîne dont tous les tronçons ne sont pas encore construits (le joueur revient) : fermée, ses véhicules sont déjà cachés,
# sauf celui qui est à quai à chaque bout ; ce qui demande de les suivre un à un attend la fin de la construction.
var _attend: bool = false
var _attend_tout: bool = false           # le garage prend tout (sinon rien n'est caché d'avance)
var _t_attend: float = 0.0
var _lasse: bool = false
var _a_quai_vu: Dictionary = {}          # nom du tronçon → véhicules laissés visibles
var _cran_avant: int = -1                # marche à remettre après le rangement (appareil à deux marches)
var t_loin: float = 0.0                  # s depuis que plus rien de la ligne ne tourne (rangement_station.gd)
var _dessins: Array = []                 # garages dessinés (garage_remontee.gd)
var _nb: Array = []                      # véhicules en ligne ou à quai, par tronçon


func _init(ligne: LigneRemontee, essai: Dictionary) -> void:
	lg = ligne
	donnees_de = essai
	donnees = _donnees(lg)


func _donnees(l: LigneRemontee) -> Dictionary:
	return donnees_de.get(String(l.name), (DonneesStation.table("RANGEMENT") as Dictionary).get(String(l.name), {}))


func lignes() -> Array:
	return lg.chaine() if lg.jumele() else [lg]


func rd() -> RemonteesDomaine:
	return lg.get_parent() as RemonteesDomaine


func etat() -> int:
	return c.etat


func ouverte() -> bool:
	return c.etat == Calcul.OUVERTE


## Ligne construite (ou reconstruite) : places et géométrie relues, état remis.
func preparer() -> void:
	var ls: Array = lignes()
	var k: int = 0
	for l in ls:
		k += l.fois_pret
		if not l.roule:
			if ls.size() == 1:
				return
			k = -1                             # (un tronçon démonté au loin : la chaîne n'est plus suivie véhicule par véhicule)
			break
	if k < 0:
		for l in ls:
			k -= 1000 + l.fois_pret if l.roule else 0
	if _constr == k:
		return
	_constr = k
	var suite: int = c.etat if _attend and not _lasse else -1
	if c.etat in [Calcul.SORT_UN, Calcul.REMET] and c.ranges() * 2 > c.nombre():
		suite = c.etat                         # (tronçon reconstruit pendant la sortie : elle reprend, au lieu d'un câble plein d'un coup)
	_attend = false
	_a_quai_vu.clear()
	_ch = []
	fine = k >= 0
	for l in ls:
		fine = fine and l._tab_s.size() > 1 and l._vehicules.size() >= 3 and not (l.vaetvient() or l.navette() or l.pulsee()
			or l.teleski() or l.fixe() or l.jumele() and not l.continu or l.crete != null)
	if not fine:
		_attendre(ls, k < 0)
		if ls.size() > 1:
			_masque = not _cache_tout()              # (bascule refaite : un tronçon vient d'être construit)
		_maj_masque()
		if ls.size() > 1:
			c.garage = [0, 0]
			c.contour = [0, 0]
			c.poser(PackedFloat64Array(), 1.0)
		_maj_attente()
		return
	if ls.size() > 1:
		_ch = ls
		_decouper()
	_relever()
	_geometrie()
	if suite in [Calcul.SORT_UN, Calcul.REMET]:
		# (rallumée pendant l'attente : la ligne tourne, les véhicules sortent maintenant du garage)
		c.poser_final(true)
		c.aller(suite)
		_appliquer_places()
		_changer()
	elif not c.etat in [Calcul.OUVERTE, Calcul.DERNIERE, Calcul.SE_VIDE] and suite != Calcul.RANGE:
		poser_d_un_coup(c.etat != Calcul.REMET)


# --- tronçons pas encore tous construits -------------------------------------------------------------------
func _attendre(ls: Array, partielle: bool) -> void:
	_t_attend = 0.0
	_lasse = false
	if not partielle or not ls.all(func(l: LigneRemontee) -> bool: return l.continu):
		return
	_attend = ls.any(func(l: LigneRemontee) -> bool: return String(_donnees(l).get("type", "aucun")) != "aucun")
	_attend_tout = _garage_prend_tout()


## D'après les données seules (ligne pas construite) : le garage prend-il tous les véhicules ?
func _garage_prend_tout() -> bool:
	for l in lignes():
		var d: Dictionary = _donnees(l)
		if String(d.get("type", "aucun")) != "aucun":
			return String(d["type"]) in ["accole", "souterrain"] and String(d.get("part", "tout")) == "tout"
	return false


## Près du joueur, en attente des tronçons voisins (celui du haut ne tourne pas sans eux).
func attend_pres(p: Vector3) -> bool:
	return _attend and pres(p)


func pres(p: Vector3) -> bool:
	return lignes().any(func(l: LigneRemontee) -> bool: return l.pret and rd()._distance_ligne(l, p) < rd().VEHICULES_JUSQUA)


func _cache_tout() -> bool:
	# (arrêtée, câble vide : même quand seule une partie va au garage, le reste est en gare)
	return _attend and (_attend_tout and c.etat in [Calcul.SORT_UN, Calcul.REMET] or c.etat == Calcul.ARRETEE)


func _maj_attente() -> void:
	if not _attend:
		return
	_maj_masque()
	if not _cache_tout():
		return
	var ls: Array = lignes()
	for q in ls.size():
		var l: LigneRemontee = ls[q]
		if not l.roule:
			continue
		var vus: Array = []
		for aval in [true, false]:
			if aval and q == 0 or not aval and q == ls.size() - 1:
				var i: int = _pres_du_quai(l, aval)
				if i >= 0:
					vus.append(i)
		_a_quai_vu[l.name] = vus
		for i in l._vehicules.size():
			if cache(l, i):
				_cacher_net(l, i)


## Véhicule le plus près du milieu du quai, dans la gare ; −1 : aucun.
func _pres_du_quai(l: LigneRemontee, aval: bool) -> int:
	var lz: float = l.longueur_zone(aval)
	var s: float = l.s_gare(aval, lz * 0.5)
	var best: int = -1
	var dm: float = lz * 0.5
	for i in l._vehicules.size():
		var d: float = absf(wrapf(float(l._vehicules[i][1]) - s, -l.longueur_boucle * 0.5, l.longueur_boucle * 0.5))
		if d < dm:
			dm = d
			best = i
	return best


func _rallumer() -> void:
	if _attend and c.etat in [Calcul.ARRETEE, Calcul.SORT_UN]:
		_t_attend = 0.0
		c.aller(Calcul.REMET)
	else:
		c.rallumer()


## Vrai tant que la suite attend les tronçons voisins.
func _patienter(delta: float) -> bool:
	if not _attend or _lasse or not c.etat in [Calcul.RANGE, Calcul.SORT_UN, Calcul.REMET]:
		return false
	_t_attend += delta
	if _t_attend < T_ATTENTE:
		return true
	if c.etat == Calcul.RANGE:
		_lasse = true                         # (arrêt simple : vide, elle s'arrête)
		return false
	c.aller(Calcul.OUVERTE)
	_changer()
	return true


## Ligne vue de loin (LigneCuite) : fermée, elle ne bouge plus ; tout au garage, ses véhicules ne se voient plus.
func au_repos() -> bool:
	return c.etat == Calcul.ARRETEE or _attend and c.etat in [Calcul.SORT_UN, Calcul.REMET]


func tout_au_garage() -> bool:
	return _cache_tout() or c.etat == Calcul.ARRETEE and (c.tout_rentre() if fine else _garage_prend_tout())


func _relever() -> void:
	var p: PackedFloat64Array = PackedFloat64Array()
	if not _ch.is_empty():
		_obj = []
		_veh = []
		for q in _ch.size():
			var nums: Array = []
			for i in _ch[q]._vehicules.size():
				nums.append(_obj.size())
				_obj.append([q, i])
				p.append(_place_lue(q, i))
			_veh.append(nums)
		var tour: float = 0.0
		for sg in _segs:
			tour += float(sg[2])
		c.poser(p, tour)
		return
	for e in lg._vehicules:
		p.append(lg._t_de_s(float(e[1])))
	c.poser(p, (lg._tab_s.size() - 1) * 0.05)


# --- tronçons enchaînés ----------------------------------------------------------------------------------
## Parcours de la chaîne : montée de chaque tronçon (de la sortie de sa gare aval à celle de sa gare amont), tour entier du
## dernier, puis les descentes. L'échange se fait à la sortie de la gare intermédiaire, comme LigneRemontee.synchroniser.
func _decouper() -> void:
	_segs = []
	var bas: Array = []
	for q in _ch.size():
		var l: LigneRemontee = _ch[q]
		var tour: float = (l._tab_s.size() - 1) * 0.05
		var ta: float = l._t_de_s(float(l._zones[0][1]))
		var tb: float = l._t_de_s(float(l._zones[1][1]))
		var m: float = fposmod(tb - ta, tour)
		var dernier: bool = q == _ch.size() - 1
		_segs.append([q, ta, tour if dernier else m])
		if not dernier:
			bas.push_front([q, tb, tour - m])
	_segs.append_array(bas)


func _tour_de(q: int) -> float:
	return (_ch[q]._tab_s.size() - 1) * 0.05


## Place `t` du tronçon q, comptée sur le parcours de la chaîne.
func _vers_chaine(q: int, t: float) -> float:
	var a: float = 0.0
	for sg in _segs:
		if int(sg[0]) == q:
			var x: float = fposmod(t - float(sg[1]), _tour_de(q))
			if x < float(sg[2]):
				return a + x
		a += float(sg[2])
	return 0.0


func _de_chaine(u: float) -> Array:
	var x: float = fposmod(u, c.T)
	for sg in _segs:
		if x < float(sg[2]):
			return [int(sg[0]), fposmod(float(sg[1]) + x, _tour_de(int(sg[0])))]
		x -= float(sg[2])
	return [int(_segs[0][0]), float(_segs[0][1])]


func _place_lue(q: int, i: int) -> float:
	return _vers_chaine(q, _ch[q]._t_de_s(float(_ch[q]._vehicules[i][1])))


## Chaque véhicule visible a un siège dessiné sur le tronçon où il est ; à l'échange, celui qui monte et celui qui descend
## échangent les leurs.
func _poser_chaine() -> void:
	var libres: Array = []
	_nb = []
	for q in _veh.size():
		_nb.append(0)
		var l: Array = []
		for i in _veh[q].size():
			if _veh[q][i] < 0:
				l.append(i)
		libres.append(l)
	var bouge: Array = []                     # [véhicule, tronçon où il va, place]
	for k in c.dents.size():
		if c.sur_dent[k] >= 0:
			_situer(c.sur_dent[k], c.place(c.sur_dent[k]) if c._elan.has(c.sur_dent[k]) else c.dents[k], bouge)
	for f in c.files:
		for v in f:
			_situer(v, c._pos[v], bouge)
	# (les passagers suivent leur véhicule : sinon le siège dessiné pris au tronçon suivant rendait ceux de son dernier
	# voyage, et la ligne fermée se remplissait de nouveau à chaque gare intermédiaire)
	_pax.clear()
	for e in bouge:
		var o: Array = _obj[e[0]]
		if not o.is_empty() and _ch[o[0]]._pax_veh.has(o[1]):
			_pax[e[0]] = _ch[o[0]]._pax_veh[o[1]]
	for n in bouge.size():
		var e: Array = bouge[n]
		if e.is_empty():
			continue
		var de_ici: Array = _obj[e[0]]
		if not (libres[e[1]] as Array).is_empty():
			var i: int = libres[e[1]].pop_back()
			if not de_ici.is_empty():
				_veh[de_ici[0]][de_ici[1]] = -1
				libres[de_ici[0]].append(de_ici[1])
				_a_la_sortie(de_ici, 20.0)     # (caché, hors des gares)
			_donner(e[0], e[1], i, e[2])
			_suivre_joueur([[de_ici, _obj[e[0]]]])
			continue
		if de_ici.is_empty():
			continue
		for n2 in range(n + 1, bouge.size()):
			var e2: Array = bouge[n2]
			if not e2.is_empty() and e2[1] == de_ici[0] and not _obj[e2[0]].is_empty() and _obj[e2[0]][0] == e[1]:
				var la: Array = _obj[e2[0]]
				_donner(e[0], la[0], la[1], e[2])
				_donner(e2[0], de_ici[0], de_ici[1], e2[2])
				_suivre_joueur([[de_ici, la], [la, de_ici]])
				bouge[n2] = []
				de_ici = []
				break
		# (l'autre n'est pas encore à la sortie, à un pas de temps près : il attend au bout du rail)
		if not de_ici.is_empty():
			_a_la_sortie(de_ici, 0.0)


## Le joueur suit son véhicule quand celui-ci change de siège dessiné (RemonteesDomaine._relais_jumele le fait quand la
## ligne tourne comme d'habitude). changes : [avant, après].
func _suivre_joueur(changes: Array) -> void:
	var r: RemonteesDomaine = rd()
	if r == null:
		return
	for quoi in ["a_bord", "_reste_cabine"]:
		var b: Array = r.get(quoi)
		if b.size() < 2:
			continue
		for ch in changes:
			if not ch[0].is_empty() and b[0] is LigneRemontee and b[0] == _ch[ch[0][0]] and int(b[1]) == ch[0][1]:
				b[0] = _ch[ch[1][0]]
				b[1] = ch[1][1]
				r._inter_embarque = []
				b[0]._placer(b[1])
				break


func _situer(v: int, u: float, bouge: Array) -> void:
	var ici: Array = _de_chaine(u)
	_nb[ici[0]] += 1
	var o: Array = _obj[v]
	if o.is_empty() or o[0] != ici[0]:
		bouge.append([v, ici[0], ici[1]])
	else:
		_ch[o[0]]._vehicules[o[1]][1] = _ch[o[0]]._s_de_t(ici[1])


func _donner(v: int, q: int, i: int, t: float) -> void:
	_obj[v] = [q, i]
	_veh[q][i] = v
	_ch[q]._vehicules[i][1] = _ch[q]._s_de_t(t)
	if _pax.has(v):
		_ch[q]._pax_veh[i] = _pax[v]
	else:
		_ch[q]._pax_veh.erase(i)
	# (posé tout de suite : un siège qui était caché restait à sa cachette, 2 km plus bas, jusqu'au prochain pas de son
	# tronçon — une image sur 2 à 4 au loin)
	if _ch[q].roule:
		_ch[q]._placer(i)


## Siège dessiné posé `plus` mètres après la sortie de la gare intermédiaire qu'il vient de passer.
func _a_la_sortie(o: Array, plus: float) -> void:
	var l: LigneRemontee = _ch[o[0]]
	var s: float = float(l._vehicules[o[1]][1])
	var a: float = float(l._zones[0][1])
	var b: float = float(l._zones[1][1])
	var t: float = l.longueur_boucle
	l._vehicules[o[1]][1] = a if absf(wrapf(s - a, -t * 0.5, t * 0.5)) < absf(wrapf(s - b, -t * 0.5, t * 0.5)) else b
	l._vehicules[o[1]][1] = fposmod(float(l._vehicules[o[1]][1]) + plus, t)


## Tronçon dont les pas font avancer la chaîne : celui qui tourne le plus souvent (le plus proche du joueur).
func _meneur() -> LigneRemontee:
	var m: LigneRemontee = null
	for l in _ch:
		if l.is_processing() and (m == null or l.pas_lod <= m.pas_lod):
			m = l
	return m


## `garder` : mêmes garages dessinés, pas reconstruits (marche_changee).
func _geometrie(garder: bool = false) -> void:
	var ls: Array = lignes()
	var type: String = "aucun"
	var tout: bool = true
	var nombre: int = 0
	var ou: Array = []                        # [tronçon, en bas, aiguillage 0 ou 1, ou −1 à l'intermédiaire]
	for q in ls.size():
		var d: Dictionary = _donnees(ls[q])
		var ty: String = String(d.get("type", "aucun"))
		if ty == "aucun":
			continue
		if type == "aucun":
			type = ty
			# (« tout » : le reportage dit que rien ne reste dehors ; le jeu n'a pas toujours le même nombre de véhicules)
			tout = String(d.get("part", "tout")) == "tout"
			nombre = clampi(int(d.get("nombre", 0)), 0, 299)
		var cotes: Array = d.get("ou", [])
		for aval in [true, false]:
			if not ("aval" if aval else "amont") in cotes:
				continue
			if aval and q == 0:
				ou.append([0, true, 0])
			elif not aval and q == ls.size() - 1:
				ou.append([q, false, 1])
			elif not [q if not aval else q - 1, false, -1] in ou:
				ou.append([q if not aval else q - 1, false, -1])
	var n: int = c.nombre()
	var cabine: bool = lg.famille.begins_with("cabine") or lg.tricable()
	var enc: Array = [1.4 if (lg._vehicules[0][0] as VehiculeRemontee)._bulle != null else 1.1, 0.5 * lg.places_vehicule() + 0.5]
	if cabine:
		for e in CABINES:
			if lg.places_vehicule() <= int(e[0]):
				enc = [e[1], e[2]]
				break
		if lg.trainage != null:
			enc = [2.24, 1.90]             # (cabine de 1974, pare-chocs compris, comme au garage ; à 1,90 m elles se télescopaient au contour)
	# (répartition lue dans un reportage : places du garage du bas et du haut, véhicules laissés dans chaque contour)
	var repart: Array = donnees.get("repartition", [])
	var laisses: Array = donnees.get("contour", [])
	c.t_aig = [0.0, 0.0]
	c.t_sortie = [-1.0, -1.0]
	c.sortie_prete = [true, true]
	c.garde = [1, 1]
	c.garage = [0, 0]
	c.contour = [0, 0]
	# (télécabine de 1974 : en haut une cabine sur deux, jusqu'à ce que ce garage soit plein ; tout le reste en bas)
	c.une_sur_deux = [false, lg.trainage != null]
	c.tout_en_gare = type == "contour" and lg.trainage == null
	c.t_charges = T_CHARGES
	c.cabines = cabine
	var voies: Array = [[], []]
	for g in 2:
		var li: LigneRemontee = ls[0 if g == 0 else ls.size() - 1]
		var l: float = li.longueur_zone(g == 0)
		var pas_geo: float = Calcul.PAS_GEO
		var tz: Array = []
		for k in int(l / pas_geo) + 1:
			var tk: float = _temps(0 if g == 0 else ls.size() - 1, li.s_gare(g == 0, k * pas_geo))
			tz.append(tk if k == 0 else float(tz[0]) + fposmod(tk - float(tz[0]), c.T))
		c.geo[g] = tz
		c.vq[g] = li.v_min_zone("gare_aval" if g == 0 else "gare_amont")
		c.v_cable = li.vitesse
		c.x_libre[g] = _frein(li)
		c.x_depart[g] = INF
		c.au_quai[g] = 999
		if c.tout_en_gare and ou.any(func(e: Array) -> bool: return e[2] == g):
			# (d'un bout à l'autre du rail, hors de la prise du câble : le premier arrêté juste avant la came d'embrayage du
			# lanceur, le dernier dans le ralentisseur — reportages 5302, 8398, 8721)
			var court: float = li.vitesse * li.vitesse / (2.0 * Calcul.A_LANCEUR) + 0.3
			var x: float = l - BOUT_LANCEUR
			while x >= court:
				voies[g].append(x)
				x -= _pas_au_rail(li, l, x, enc, g == 0)
			c.x_depart[g] = l - court
			c.au_quai[g] = voies[g].filter(func(y: float) -> bool: return y > _frein(li) + 1.0).size()
	if c.tout_en_gare:
		var v2: Array = voies.filter(func(v: Array) -> bool: return not v.is_empty())
		c.tout_en_gare = not v2.is_empty() and v2.all(func(v: Array) -> bool: return v.size() >= ceili(float(n) / v2.size()) + (1 if v2.size() == 2 else 0))
	for g in 2:
		var aval: bool = g == 0
		var q: int = 0 if aval else ls.size() - 1
		var li: LigneRemontee = ls[q]
		var l: float = li.longueur_zone(aval)
		var x0: float = _frein(li) + 2.5
		var x1: float = l - _frein(li) - 2.5
		var t := func(x: float) -> float: return _temps(q, li.s_gare(aval, x))
		c.t_aig[g] = t.call(minf(_frein(li) + 6.0, lerpf(x0, x1, 0.3)))
		var duree: float = fposmod(t.call(x1) - t.call(x0), c.T)
		c.quai[g] = [fposmod(t.call(x0) + duree * 0.5, c.T), duree * 0.5]
		var f: Array = []
		var n_laisses: int = clampi(int(laisses[g]), 0, 40) if laisses.size() == 2 else 0
		var x: float = x1 if cabine == false or type == "contour" or n_laisses > 1 else l * 0.5
		var x_min: float = x0 if type == "contour" else _frein(li) + 6.5
		while x >= x_min:
			f.append(t.call(x))
			# (jamais plus large que l'intervalle d'exploitation : le suivant, déjà plus près, ne pourrait pas s'arrêter)
			x -= maxf(minf(_pas_au_rail(li, l, x, enc, g == 0), c.pas * float(c.vq[g]) * 0.97), minf(enc[0], c.pas * float(c.vq[g]) * 0.97))
		if f.is_empty():
			f.append(t.call(l * 0.5))
		if c.tout_en_gare and not voies[g].is_empty():
			f = voies[g].map(t)
		c.fente[g] = f
		c.garde[g] = clampi(n_laisses, 1, f.size())
		if ou.any(func(e: Array) -> bool: return e[2] == g) and type == "contour":
			var part_c: int = ceili(float(nombre) / ou.size()) if nombre > 0 else 0
			c.contour[g] = f.size() if c.tout_en_gare else mini(f.size() - 1, part_c if part_c > 0 else 9999)
	if not type in ["accole", "souterrain", "mixte"] or ou.is_empty():
		c._vider_garages()
		return
	# (part inconnue : la moitié des véhicules — ESTIMÉ)
	var part: int = 9999 if tout else ceili(float(nombre if nombre > 0 else ceili(0.5 * n)) / ou.size())
	for e in ou:
		if e[2] >= 0:
			c.garage[e[2]] = part
			continue
		# (garage de gare intermédiaire : on y entre à la montée et à la descente)
		var q: int = e[0]
		c.t_aig.append(_temps(q, ls[q].s_gare(false, _frein(ls[q]) + 6.0)))
		c.t_aig.append(_temps(q + 1, ls[q + 1].s_gare(true, _frein(ls[q + 1]) + 6.0)))
		c.garage.append(part if tout else ceili(part * 0.5))
		c.garage.append(part if tout else part / 2)
	if repart.size() == 2 and _ch.is_empty():
		# (le haut a les places du reportage ; le bas prend le reste, le jeu n'ayant pas toujours le même nombre de cabines)
		c.garage[0] = 9999 if int(repart[0]) > 0 else 0
		c.garage[1] = clampi(int(repart[1]), 0, 299)
	c._vider_garages()
	# (garages dessinés : essai, clé « dessin » du réglage ; rien sans elle)
	if garder:
		_garages_des_ailes(enc, _dessins.duplicate())
		return
	for g in _dessins:
		if is_instance_valid(g):
			g.name = "GarageAncien"          # (le nouveau garde le nom attendu par les gares)
			g.queue_free()
	_dessins = []
	if _ch.is_empty():
		_garages_des_ailes(enc)
	_garages_enterres(ls, enc)
	_garages_hangars(ls, enc)
	for l2 in ls:
		var de: Dictionary = _donnees(l2).get("dessin", {})
		for b in de:
			_dessins.append(load("res://scripts/garage_remontee.gd").poser(l2, c, de[b], b == "aval", Vector2(enc[0], enc[1])))


## Garage dans une aile de la gare, avec son rail continu (GareGarage.chemin) : les véhicules y entrent par un aiguillage, en
## ressortent par l'autre, et on les y voit. Les deux aiguillages du calcul sont ceux du dessin.
func _garages_des_ailes(enc: Array, deja: Array = []) -> void:
	for g in 2:
		var aval: bool = g == 0
		if int(c.garage[g]) <= 0 or lg.vaetvient() or lg.navette():
			continue
		for a in GareFunitel.fiche(lg, aval).get("ailes", []):
			if not a.has("garage"):
				continue
			var ch: Dictionary = GareGarage.chemin(a)
			var t: Transform3D = Transform3D(Basis.IDENTITY if aval else Basis(Vector3.UP, PI), Vector3(0, lg.terrain(0.0 if aval else lg.longueur_h()), 0.0 if aval else -lg.longueur_h())) * GareFunitel._repere_aile(a)
			var pts: PackedVector3Array = PackedVector3Array()
			for p in ch["pts"]:
				pts.append(t * (p as Vector3))
			ch["pts"] = pts
			var x_e: float = _x_pres(aval, pts[0])
			var x_s: float = _x_pres(aval, pts[-1])
			c.t_aig[g] = _temps(0, lg.s_gare(aval, x_e))
			c.t_sortie[g] = _temps(0, lg.s_gare(aval, x_s))
			var la: Array = deja.filter(func(d: Node3D) -> bool: return d.g == g)
			var n: Node3D = la[0] if not la.is_empty() else load("res://scripts/garage_rail.gd").poser(lg, c, g, aval, ch, Vector2(2.24, 1.90))
			if la.is_empty():
				n.set_meta("aile", true)
				_dessins.append(n)
			# (l'autre garage prend le reste ; jamais plus que ce qui tient sur le rail)
			c.garage[g] = mini(int(c.garage[g]), n.places.size())
			break
	# (ce qui ne tient pas sur les rails reste au contour, le haut d'abord : aucune cabine sans place)
	for g in [1, 0]:
		var reste: int = c.nombre() - c.places_garage() - int(c.garde[0]) - int(c.garde[1])
		if reste > 0 and not _dessins.is_empty():
			c.garde[g] = mini(int(c.garde[g]) + reste, (c.fente[g] as Array).size())
	if not _dessins.is_empty():
		print("[Rangement] %s : %d véhicules, %s places au garage, %s au contour" % [lg.name, c.nombre(), c.garage, c.garde])


## Garage derrière une gare enterrée (GareEnterree, table GARAGES) : même rail continu, tronçons enchaînés compris.
func _garages_enterres(ls: Array, enc: Array) -> void:
	for g in 2:
		var aval: bool = g == 0
		var q: int = 0 if aval else ls.size() - 1
		var li: LigneRemontee = ls[q]
		if int(c.garage[g]) <= 0 or LigneRemontee.GareEnterree.fiche(li, aval).is_empty():
			continue
		var x: float = LigneRemontee.GareEnterree.D_AIG
		c.t_aig[g] = _temps(q, li.s_gare(aval, x))
		c.t_sortie[g] = _temps(q, li.s_gare(aval, li.longueur_zone(aval) - x))
		var n: Node3D = load("res://scripts/garage_rail.gd").poser(li, c, g, aval, LigneRemontee.GareEnterree.chemin(li, aval), Vector2(enc[0], enc[1]))
		_dessins.append(n)
		c.garage[g] = mini(int(c.garage[g]), n.places.size())
		for ge in li.get_children():
			if ge.get_script() == LigneRemontee.GareEnterree and ge.aval == aval:
				ge.calcul = c


## Garages accolés ou enterrés sur l'emprise réelle d'un bâtiment (GarageHangar, table GARAGES) : même rail continu. Emprise
## trop petite ou sans passage : rien n'est bâti, et ce garage du calcul ne prend personne (les véhicules restent sur le câble).
func _garages_hangars(ls: Array, enc: Array) -> void:
	var hangar: GDScript = load("res://scripts/garage_hangar.gd")
	for g in 2:
		var aval: bool = g == 0
		var q: int = 0 if aval else ls.size() - 1
		var li: LigneRemontee = ls[q]
		if int(c.garage[g]) <= 0 or hangar.fiche(li, aval).is_empty():
			continue
		var t: Dictionary = hangar.tracer(li, aval, Vector2(enc[0], enc[1]), mini(int(c.garage[g]), c.nombre()))
		if t.has("refus"):
			print("[Rangement] %s %s : pas de garage dessiné (%s)" % [li.name, "aval" if aval else "amont", t["refus"]])
			c.garage[g] = 0
			continue
		c.t_aig[g] = _temps(q, li.s_gare(aval, float(t["entree"])))
		c.t_sortie[g] = _temps(q, li.s_gare(aval, float(t["sortie"])))
		_dessins.append(hangar.construire(li, c, aval, Vector2(enc[0], enc[1]), t))
		var n: Node3D = load("res://scripts/garage_rail.gd").poser(li, c, g, aval, hangar.chemin(li, aval, t), Vector2(enc[0], enc[1]))
		_dessins.append(n)
		c.garage[g] = mini(int(c.garage[g]), n.places.size())


## Garage dessiné qui tient ce véhicule sur son rail, ou null.
func garage_de(l: LigneRemontee, i: int) -> Node3D:
	for d in _dessins:
		if is_instance_valid(d) and d.has_method("porte") and d.lg == l and d.porte(i):
			return d
	return null


## Place (m depuis l'entrée de la gare) du point du rail de la gare le plus proche de p, repère de la ligne.
func _x_pres(aval: bool, p: Vector3) -> float:
	var m: float = INF
	var o: float = 0.0
	var x: float = 0.0
	var l: float = lg.longueur_zone(aval)
	while x < l:
		var q: Vector3 = lg.point(lg.s_gare(aval, x))[0]
		var d: float = Vector2(q.x - p.x, q.z - p.z).length_squared()
		if d < m:
			m = d
			o = x
		x += 0.1
	return o


## Mètres de rail entre deux véhicules qui se touchent : leur encombrement, davantage dans le demi-tour, où ils se serrent
## du côté de la poulie.
func _pas_au_rail(li: LigneRemontee, l: float, x: float, enc: Array, aval: bool) -> float:
	if li.trainage != null:
		# (à l'entrée et à la sortie du virage aussi : l'une droite, l'autre tournée, leurs coins se prenaient)
		var p: float = enc[0]
		while p < 4.0 and load("res://scripts/garage_rail.gd").touchent(_vu_de_dessus(li, aval, x), _vu_de_dessus(li, aval, x - p), Vector2(enc[0], enc[1]) - COINS_1974, 0.0):
			p += 0.02
		return p
	var r: float = maxf(li.voie * 0.5, 0.5)
	if absf(x - l * 0.5) >= PI * r * 0.5:
		return enc[0]
	return float(enc[0]) * r / maxf(r - float(enc[1]) * 0.5, 0.35)


const COINS_1974: Vector2 = Vector2(0.08, 0.08)   # (coins arrondis des pare-chocs)


func _vu_de_dessus(li: LigneRemontee, aval: bool, x: float) -> Transform3D:
	var q: Array = li.point(li.s_gare(aval, x))
	return Transform3D(Basis.looking_at(Vector3((q[1] as Vector3).x, 0.0, (q[1] as Vector3).z).normalized()), q[0])


func _temps(q: int, s: float) -> float:
	return lg._t_de_s(s) if _ch.is_empty() else _vers_chaine(q, _ch[q]._t_de_s(s))


## Longueur du lanceur (m) : celle de la ligne quand elle a la sienne (gares à tapis de 1974).
func _frein(l: LigneRemontee) -> float:
	return float(l.call("l_frein")) if l.has_method("l_frein") else LigneRemontee.L_FREIN


# --- ordres ----------------------------------------------------------------------------------------------
## Appareil à deux marches : la bascule refait les temps de parcours, donc tout est sur le câble, ou tout est rangé.
func peut_changer_marche() -> bool:
	return c.etat in [Calcul.OUVERTE, Calcul.ARRETEE] or c.ranges() == 0 and c._tenir.is_empty() and c._elan.is_empty()


func marche_changee() -> void:
	if not fine:
		return
	if c.etat == Calcul.ARRETEE and _ch.is_empty() and not _dessins.is_empty() and _dessins.all(func(d: Variant) -> bool: return is_instance_valid(d) and d.has_meta("aile")):
		# (tout est rangé et se voit : les véhicules gardent leur numéro, leur rail et leur place, seuls les temps de parcours
		# changent ; repartir de zéro les faisait tous disparaître puis revenir, mélangés)
		var au_garage: Array = c.au_garage.duplicate(true)
		var files: Array = c.files.duplicate(true)
		var px: Dictionary = c._px.duplicate()
		_relever()
		_geometrie(true)
		c.garder_places(au_garage, files, px)
		for i in lg._vehicules.size():
			if not c.cache(i):
				lg._vehicules[i][1] = lg._s_de_t(float(c.place(i)))
		return
	_relever()
	_geometrie()
	if c.etat == Calcul.ARRETEE:
		poser_d_un_coup(true)


## Grande vitesse le temps de découpler les cabines (texte d'époque), puis la marche d'avant.
func _marche_de_rangement(debut: bool) -> void:
	if lg.marches.is_empty() or lg.exploitation().miroir:
		return
	if debut and _cran_avant < 0:
		_cran_avant = lg.cran
		lg.regler_cran(2)
	elif not debut and _cran_avant >= 0:
		var k: int = _cran_avant
		_cran_avant = -1
		lg.regler_cran(k)


func fermer() -> void:
	if c.etat in [Calcul.OUVERTE, Calcul.REMET, Calcul.SORT_UN]:
		_marche_de_rangement(true)
		c.fermer()
		c.plus_personne = false
		_t_compte = 0.0
		_compte_dit = ""
		_admis = _joueur_dans_la_file()
		_vider_les_quais()
		_voyages = 0
		for l in lignes():
			if l.etat == "arret" and not l.exploitation()._arret_panne:
				l.demarrer()              # (arrêtée à la main, avec du monde peut-être : elle se vide d'abord)
		_changer()


## Départ demandé (bouton, pupitre, autre joueur, ancienne version) : la ligne rouvre, ou sort une seule cabine.
func ordre_demarrer(une: bool, a_vide: bool = false) -> void:
	# (RALLUMER ou MARCHE pendant qu'elle tourne à vide : elle rouvre)
	vide = a_vide and c.etat == Calcul.ARRETEE
	if vide:
		if lg.jumele():
			for l in lignes():
				if l.etat == "arret" and not l.exploitation().miroir and l.exploitation().refus_depart() == "":
					l.demarrer()
		return
	if une and c.etat == Calcul.ARRETEE:
		c.sortir_un()
	elif not une:
		_rallumer()
	if not ouverte() and lg.jumele():
		for l in lignes():                    # (tronçons enchaînés : un seul bouton pour tous)
			if l.etat == "arret" and not l.exploitation().miroir and l.exploitation().refus_depart() == "":
				l.demarrer()
	_changer()


## Fermée et rangée, le câble tourne sans ressortir les véhicules (entretien, dégivrage) : demande d'utilisateur du
## 01/01/2027. Toutes les lignes sauf les va-et-vient, dont les cabines tiennent au câble ; à pinces fixes, les sièges vides
## tournent avec lui. Elle reste fermée au public.
var vide: bool = false


func sait_tourner_a_vide() -> bool:
	return not lg.vaetvient() and not lg.navette() and not lg.pulsee()


func tourner_a_vide(oui: bool) -> void:
	if c.etat != Calcul.ARRETEE or not sait_tourner_a_vide():
		return
	for l in lignes():
		var ex: ExploitationRemontee = l.exploitation()
		var auto: bool = ex.mode == "auto"
		if oui:
			ex.commande("demarrer", "vide")
		else:
			ex.commande("arreter")
		if auto and oui:
			ex._regler_mode("auto")


func allumer(une: bool = false) -> void:
	for l in lignes():
		var ex: ExploitationRemontee = l.exploitation()
		var auto: bool = ex.mode == "auto"
		if l.vaetvient() and auto:
			# (au poste, le départ est refusé portes ouvertes : en automatique, le va-et-vient les ferme lui-même)
			if LigneRemontee.sur_geste.is_valid():
				LigneRemontee.sur_geste.call(l, "", null)
			if ex.refus_depart() == "":
				l.demarrer()
				ordre_demarrer(une)
			continue
		ex.commande("demarrer", "une" if une else null)
		if auto:
			ex._regler_mode("auto")


## Portillons, tableaux, plan des pistes et tirage des passagers lisent OccupationRemontees.closes.
func _changer() -> void:
	_maj_attente()
	if c.etat == Calcul.ARRETEE:              # (tout le monde est descendu : les tirages de la dernière montée s'effacent)
		for l in lignes():
			for i in l._pax_veh:
				l._pax_veh[i][2] = 0
	annoncer_au_public(c.etat in [Calcul.OUVERTE, Calcul.REMET])


## `ouvre` faux : fermée au public dès maintenant, même si la ligne n'a pas encore changé d'état (menée par un autre joueur).
func annoncer_au_public(ouvre: bool) -> void:
	for l in lignes():
		if ouvre:
			OccupationRemontees.closes.erase(String(l.name))
		else:
			OccupationRemontees.closes[String(l.name)] = OccupationRemontees.FERMEE if c.etat in [Calcul.ARRETEE, Calcul.SORT_UN] \
				else OccupationRemontees.EN_FERMETURE


## La banderole barre-t-elle l'entrée ? (Pas quand la ligne tourne pour le joueur qui l'a rallumée.)
func barree() -> bool:
	return c.etat != Calcul.SORT_UN and OccupationRemontees.closes.has(String(lg.name))


# --- l'ordre de fermer : qui est déjà entré -------------------------------------------------------------------
var t_voeu: float = -1e9                 # s : dernier ordre de fermer la station
var _admis: bool = false                 # notre joueur était dans la file quand la banderole a été tendue


## Un joueur entre la banderole et la ligne d'arrêt.
func _dans_la_file(p: Vector3) -> bool:
	for a in [[lignes()[0], true], [lignes()[-1], false]]:
		var l: LigneRemontee = a[0]
		if not l.is_inside_tree() or l is Funival:
			continue
		var e: Array = Banderole.entree(l, a[1])
		if e.is_empty():
			continue
		var q: Vector3 = l.global_transform.affine_inverse() * p
		var fond: float = Banderole.quai(l, a[1])
		var z: float = (q.z - fond) * float(e[2])
		if (absf(q.x - (e[0] as Vector3).x) < float(e[1]) * 0.5 + 1.5 or l.vaetvient() and absf(q.x) < absf((e[0] as Vector3).x)) and z > -3.0 and z < ((e[0] as Vector3).z - fond) * float(e[2]) \
				and absf(q.y - l.terrain(0.0 if a[1] else l.longueur_h())) < 6.0:
			return true
	return false


func _joueur_dans_la_file() -> bool:
	var r: RemonteesDomaine = rd()
	return r != null and r.skieur != null and r.skieur.actif and _dans_la_file(r.skieur.global_position)


func _un_joueur_dans_la_file() -> bool:
	if _admis and _joueur_dans_la_file():
		return true
	if RemonteesDomaine.autres_joueurs.is_valid():
		for j in RemonteesDomaine.autres_joueurs.call():
			if _dans_la_file(j[0]):
				return true
	return false


## Les places déjà tirées au sort d'un véhicule qui n'a encore personne à bord : il partira vide. Celui où l'on est en train
## de monter part avec son monde.
func _vider_les_quais() -> void:
	if lg.vaetvient():
		var tph: Telepherique = lg as Telepherique
		if tph == null or String(tph._phase) != "quai":
			return
		var arret: float = float((tph as FuniAirLibre)._t_arret) if tph is FuniAirLibre else Telepherique.T_QUAI
		if arret - tph._t_quai < Telepherique.T_QUAI * 0.48:
			tph._pax_cab = [0, 0]
		elif arret > Telepherique.T_QUAI + 0.5:
			# (long arrêt à l'horaire, on y monte peu à peu : ceux qui sont à bord partent, sans attendre l'heure)
			tph._pax_cab = [tph.passagers_vus(0), tph.passagers_vus(1)]
			tph._t_quai = minf(tph._t_quai, Telepherique.T_QUAI * 0.5)
		return
	for l in lignes():
		if not l.pret or l._zones.size() < 2:
			continue
		var cabine: bool = l.famille.begins_with("cabine")
		for i in l._vehicules.size():
			var z: Array = l.zone(float(l._vehicules[i][1]))
			var e: Array = l._pax_veh.get(i, [])
			if z[0] == "ligne" or e.is_empty() or int(e[2]) == 0:
				continue
			var aval: bool = z[0] == "gare_aval"
			if l.lien(aval) != null and l.traverse(i):
				continue
			if bool(e[0]) == aval and float(z[1]) < (l.x_montee_cabine(float(z[2])).x if cabine else l.x_arret(float(z[2]))):
				e[2] = 0


## Perches qui restent à rentrer, au magasin (débrayables) ou dans leur enrouleur.
func perches_dehors() -> int:
	var n: int = 0
	for l in lignes():
		if not l.teleski() or not l.pret:
			continue
		if not l._au_magasin.is_empty():
			n += l.perches_a_rentrer()        # (le parc peut dépasser le magasin : le reste passe la nuit sur le câble)
			continue
		for e in l._vehicules:
			var v: VehiculeRemontee = e[0]
			if is_instance_valid(v) and v.meca_perche != null and v._corde != null and -v._perche_tige.position.y > VehiculeRemontee.TKE_REPOS + 0.05:
				n += 1
	return n


## Embarquement refusé dès l'ordre de fermer, sauf à celui qui était déjà dans la file ; pique au portillon.
func refuse(p: Vector3) -> bool:
	if _cache_tout() and c.etat != Calcul.ARRETEE:
		return true                           # (les véhicules ne sont pas encore ressortis)
	if c.etat == Calcul.OUVERTE:
		return OccupationRemontees.closes.has(String(lg.name))      # (fermée par l'hôte, son état n'est pas encore arrivé)
	if c.etat == Calcul.DERNIERE and _admis or not (c.etat in [Calcul.DERNIERE, Calcul.SE_VIDE, Calcul.RANGE]):
		return false
	for l in ([] if lg.vaetvient() else lignes()):
		for aval in [true, false]:
			if l.pret and p.distance_to(l.global_transform * l.point_embarquement(aval)) < 5.0 and _a_bord().is_empty():
				_une_fois("ratee", "RANG_DERNIERE_MONTEE_RATEE", 60.0)
	return true


# --- marche ----------------------------------------------------------------------------------------------
## À la fin de chaque pas de la ligne (LigneRemontee._process_corps) ; les lignes simples, par rangement_station.gd.
func avancer(delta: float, simple: bool = false, par: LigneRemontee = null) -> void:
	if delta <= 0.0 or fine == simple or not _ch.is_empty() and par != _meneur():
		return
	if c.etat == Calcul.OUVERTE and not _masque:
		return                                # (tout est ressorti, mais un échange entre tronçons finit)
	if _patienter(delta):
		return
	var etat0: int = c.etat
	var miroir: bool = lg.exploitation().miroir
	if fine and c.ranges() == 0 and c._tenir.is_empty() and c._elan.is_empty() and c.etat != Calcul.ARRETEE and (_ch.is_empty() or not _masque):
		for k in c.dents.size():              # (tout est sur le câble : la ligne donne les places exactes)
			if _ch.is_empty():
				c.dents[k] = lg._t_de_s(float(lg._vehicules[c.sur_dent[k]][1])) - lg.regime() * delta
			else:
				var o: Array = _obj[c.sur_dent[k]]
				c.dents[k] = fposmod(_place_lue(o[0], o[1]) - lg.regime() * delta, c.T)
	var bord: Array = _a_bord()
	_t_monde -= delta
	if _t_monde <= 0.0 or not bord.is_empty():
		_t_monde = 1.0 if fine else 0.0
		if c.etat == Calcul.REMET:
			_autres_venus.clear()
		_monde = _quelqu_un(bord)
		if fine and c.etat in [Calcul.SE_VIDE, Calcul.RANGE]:
			_compter_pleins(bord)
	if c.etat == Calcul.DERNIERE and not miroir:
		c.plus_personne = not _un_joueur_dans_la_file()
	var v: float = maxf(lg.vitesse_reelle, 0.0)
	var frein: float = v * v / (2.0 * maxf(lg.a_arret(), 0.05) * maxf(lg.vitesse, 0.1)) if fine else 0.0
	if c.etat != Calcul.ARRETEE or vide and lg.etat == "arret" and lg.sonnerie_t < 0.0 and lg.vitesse_reelle <= 0.0:
		vide = false
	elif miroir and lg.etat == "marche":
		vide = true                           # (un autre joueur la fait tourner à vide : elle le reste si la main nous revient)
	if not miroir and c.etat == Calcul.ARRETEE and lg.etat == "marche" and not vide:
		_rallumer()                           # (remise en marche au poste, ou par une version sans rangement)
	# (réseau : un autre joueur mène la ligne, les changements d'état viennent de lui — recevoir)
	# (va-et-vient : regime() y vaut toujours 1)
	if c.avancer(maxf(lg.regime(), 0.0) * delta if fine else v * delta, delta, frein, _monde or miroir, bord, miroir or _joueur_pres(), _pleins):
		for l in lignes():
			l.arreter()
			l.exploitation()._arret_panne = false
			if l.vaetvient() and l.etat == "arret_normal":
				l.etat = "arret"                 # (déjà immobile à quai)
	if fine:
		_poser()
	if c.etat != etat0:
		_changer()
	if _cran_avant >= 0 and (c.etat == Calcul.OUVERTE or c.etat == Calcul.ARRETEE and lg.vitesse_reelle <= 0.0):
		_marche_de_rangement(false)
	_prevenir(bord, delta)


func _poser() -> void:
	if not _ch.is_empty():
		for ev in c.evts:
			if String(ev[0]) == "rentre" and not _obj[ev[1]].is_empty():
				var o: Array = _obj[ev[1]]
				_obj[ev[1]] = []
				_veh[o[0]][o[1]] = -1
				_maj_masque()
				_cacher_net(_ch[o[0]], o[1])
		if _masque or c.ranges() > 0:
			_poser_chaine()
		_maj_masque()
		return
	for ev in c.evts:
		if String(ev[0]) in ["part", "ressort"]:
			lg._vehicules[ev[1]][1] = lg._s_de_t(c.place(ev[1]))
		elif String(ev[0]) == "rentre":
			lg._vehicules[ev[1]][1] = lg._s_de_t(float(c.t_aig[c.aiguillage_de(ev[1])]))
			_maj_masque()
			_cacher_net(lg, ev[1])
		elif String(ev[0]) == "lance":
			lg._vehicules[ev[1]][1] = lg._s_de_t(c.place(ev[1]))
	for i in c._elan:
		lg._vehicules[i][1] = lg._s_de_t(c.place(i))
	for f in c.files:
		for i in f:
			lg._vehicules[i][1] = lg._s_de_t(c.place(i))
	_maj_masque()


## Caché tout de suite, sans attendre la prochaine étape de la ligne (version allégée : ses instances sont posées en lot
## à l'étape suivante).
func _cacher_net(l: LigneRemontee, i: int) -> void:
	if l._lod_mm.size() != 2:
		cacher(l, i)


## Ligne l tout juste construite, pas encore montrée : ses véhicules vont à leur place avant la première image.
func construite(l: LigneRemontee) -> void:
	if not ouverte():
		preparer()
		for i in l._vehicules.size():
			if cache(l, i):
				cacher(l, i)
			elif not tient(l, i) and not l.vaetvient():
				l._placer(i)


## Module C++ de la ligne l créé après la pose des véhicules : mêmes véhicules lointains éteints que dans _maj_masque.
func module_pret(l: LigneRemontee) -> void:
	if _masque and l._noyau != null and not l._rids_loin.is_empty():
		for rid in l._rids_loin:
			RenderingServer.multimesh_set_visible_instances(rid, 0)


## Le module C++ avance et montre tous les véhicules : tant que certains sont tenus, la ligne passe par GDScript.
func masque() -> bool:
	return _masque


func _maj_masque() -> void:
	var m: bool = fine and (c.ranges() > 0 or not c._tenir.is_empty() or not c._elan.is_empty()) or _cache_tout()
	if not m and _masque and not _ch.is_empty():
		for q in _ch.size():                   # (un échange en cours : au pas suivant)
			m = m or _nb.size() > q and int(_nb[q]) != _ch[q]._vehicules.size()
		m = m or _obj.has([])
	if m == _masque:
		return
	_masque = m
	for l in lignes():
		if l._noyau == null:
			continue
		if m:
			if not l._rids_loin.is_empty():
				# (le module remontre ses véhicules lointains là où il les avait cachés : reposés tout de suite, sinon des
				# cabines fantômes se voyaient une image, à côté du câble)
				var caches: Array = range(l._vehicules.size()).filter(func(i: int) -> bool: return not (l._vehicules[i][0] as Node3D).visible)
				l._noyau.set_lointains(l._rids_loin, l._rels_loin, LigneRemontee.LOINTAINS_DES, l._vehicules_jusqua)
				for rid in l._rids_loin:
					RenderingServer.multimesh_set_visible_instances(rid, 0)
				for i in caches:
					if not tient(l, i) and not cache(l, i):
						l._placer(i)
			l._caches_loin.clear()
		else:
			l._noyau_vehicules(l._noyau)


## La ligne n'avance pas elle-même ce véhicule.
func tient(l: LigneRemontee, i: int) -> bool:
	return _masque and (_cache_tout() or not _ch.is_empty() or l == lg and c.tenu(i))


func cache(l: LigneRemontee, i: int) -> bool:
	if not _masque:
		return false
	if _cache_tout():
		return not i in _a_quai_vu.get(l.name, [])
	var v: int = vehicule(l, i)
	return v < 0 or c.cache(v)


## Véhicule du calcul que montre le siège dessiné i du tronçon l ; −1 : aucun.
func vehicule(l: LigneRemontee, i: int) -> int:
	if _ch.is_empty():
		return i
	var q: int = _ch.find(l)
	return int(_veh[q][i]) if q >= 0 and i < _veh[q].size() else -1


## Arrêté à quai, dans une file ou au garage.
func a_l_arret(l: LigneRemontee, i: int) -> bool:
	if not _masque:
		return false
	if _cache_tout():
		return true
	var v: int = vehicule(l, i)
	return v < 0 or c.tenu(v)


## Véhicule au garage : ni dessiné, ni solide, hors de portée. Rend vrai si les instances allégées ont changé.
func cacher(l: LigneRemontee, i: int) -> bool:
	if _ch.is_empty() and garage_de(l, i) != null:
		return false                          # (posé par GarageRail, sur son rail)
	(l._vehicules[i][0] as Node3D).position = Vector3(0.0, -2000.0, 0.0)
	if i < l._corps.size():
		l._corps_actif(i, false)
	if l._lod_mm.size() == 2:
		return l._lod_niveau(i, 3, 0.0)
	l._cacher_loin(i, true)
	return false


func part_en_ligne(l: LigneRemontee) -> float:
	if not _masque:
		return 1.0
	if _cache_tout():
		return 0.0
	if _ch.is_empty():
		return float(c.en_ligne()) / maxf(c.nombre(), 1.0)
	var q: int = _ch.find(l)
	return float(_nb[q]) / maxf(l._vehicules.size(), 1.0) if q >= 0 and q < _nb.size() else 1.0


## Places décalées d'un coup par le réseau (LigneRemontee.decaler_phase, decaler_jumelees).
func decaler(dt: float) -> void:
	for k in c.dents.size():
		c.dents[k] = fposmod(c.dents[k] + dt, c.T)
		if _ch.is_empty() and c.sur_dent[k] >= 0:
			lg._vehicules[c.sur_dent[k]][1] = lg._s_de_t(c.dents[k])
	if not _ch.is_empty():
		_poser_chaine()


# --- qui est là ------------------------------------------------------------------------------------------
## Véhicule où se trouve notre joueur : [ligne, numéro dessiné] ou [].
func _bord() -> Array:
	var r: RemonteesDomaine = rd()
	if r == null:
		return []
	var v: Array = r.vehicule_du_skieur()
	return [v[0], int(v[1])] if not v.is_empty() and v[0] in lignes() and int(v[1]) >= 0 else []


## Le même, en véhicule du calcul : [i] ou [].
func _a_bord() -> Array:
	var b: Array = _bord()
	return [vehicule(b[0], b[1])] if not b.is_empty() and (_ch.is_empty() or vehicule(b[0], b[1]) >= 0) else []


## En gare, encore assis ou dans la cabine : le câble s'arrêtait dès l'entrée en gare du dernier siège, son passager à
## quelques mètres du point où l'on se lève.
func assis_en_gare(l: LigneRemontee, i: int) -> bool:
	if l.teleski():
		return false
	if l.famille.begins_with("cabine"):
		return l.a_bord_cabine(i) > 0
	var z: Array = l.zone(float(l._vehicules[i][1]))
	var assis: bool = float(z[1]) < l.x_debarquement(false) if z[0] == "gare_amont" else float(z[1]) >= l.x_arret(float(z[2]))
	return assis and l.passagers(i, true) > 0


## Un autre joueur du salon, resté dans son véhicule après l'arrivée en gare : il n'est plus « en ligne » (sa cabine va au
## garage avec les autres). Celui qui vient de monter pour un dernier départ, lui, est encore attendu.
func _autre_arrive(l: LigneRemontee, p: Vector3) -> bool:
	var v: int = -1
	var m: float = 5.0
	for i in l._vehicules.size():
		var e: float = (l._vehicules[i][0] as Node3D).global_position.distance_to(p)
		if e < m:
			m = e
			v = i
	if v < 0:
		return false
	var k: String = "%s/%d" % [l.name, v]
	if l.zone_vehicule(v) == "ligne" and not a_l_arret(l, v):
		_autres_venus[k] = true
		return false
	return a_l_arret(l, v) or _autres_venus.has(k)


func _quelqu_un(bord: Array) -> bool:
	var r: RemonteesDomaine = rd()
	if RemonteesDomaine.autres_joueurs.is_valid():
		var attendu: bool = false
		for j in RemonteesDomaine.autres_joueurs.call():      # (tous relevés : chacun est noté pendant qu'il est en ligne)
			for l in lignes():
				if String(j[1]) == String(l.name) and not _autre_arrive(l, j[0]):
					attendu = true
		if attendu:
			return true
	if lg.vaetvient() or lg.navette():
		# (à quai après un voyage entier sans embarquement : les cabines sont vides ; un joueur resté dedans
		# peut en sortir, portes ouvertes)
		var a_quai: bool = LigneRemontee.FunitelMarche.a_quai(lg) if lg.navette() else String(lg.get("_phase")) == "quai"
		if a_quai and not _quai_vu:
			_voyages += 1
		_quai_vu = a_quai
		return not (a_quai and _voyages >= 2)
	if r != null and not bord.is_empty():
		var b: Array = _bord()
		var gare: bool = b[0].zone_vehicule(b[1]) != "ligne"
		# (assis en gare : il part, sauf s'il est déjà tenu à quai ou resté dans la cabine à l'arrivée)
		if not gare or not r.a_bord.is_empty() and not a_l_arret(b[0], b[1]):
			return true
	for l in lignes():
		if r != null and l.pret:
			for i in l._vehicules.size():
				if not (l._au_magasin.is_empty() or l._au_magasin[i] < 0.0) or a_l_arret(l, i):
					continue
				if l.passagers(i, r._brin_montant(l, i)) > 0 if l.zone_vehicule(i) == "ligne" else assis_en_gare(l, i):
					return true
	# (téléski : le câble tourne jusqu'à la dernière perche rentrée)
	return lg.pulsee() and lg._pulse_attente <= 0.0 or lg.teleski() and perches_dehors() > 0


## Qui est encore à bord : relevé en ligne, gardé pendant la traversée d'une gare (on descend, ou on continue).
func _compter_pleins(bord: Array) -> void:
	var r: RemonteesDomaine = rd()
	var p: Dictionary = {}
	for l in lignes():
		for i in l._vehicules.size():
			var v: int = i if _ch.is_empty() else vehicule(l, i)
			if v < 0 or c.tenu(v) or r == null:
				continue
			if l.zone_vehicule(i) != "ligne":
				if _pleins.has(v):
					p[v] = true
			elif l.passagers(i, r._brin_montant(l, i)) > 0:
				p[v] = true
	for v in bord:
		p[v] = true
	_pleins = p


func _joueur_pres() -> bool:
	var r: RemonteesDomaine = rd()
	if r == null:
		return false
	var pts: Array = []
	if r.skieur != null and r.skieur.actif:
		pts.append(r.skieur.global_position)
	if RemonteesDomaine.autres_joueurs.is_valid():
		for j in RemonteesDomaine.autres_joueurs.call():
			pts.append(j[0])
	for p in pts:
		for l in lignes():
			if r._pres_des_gares(l, p, 40.0):
				return true
	return not _a_bord().is_empty()


# --- messages --------------------------------------------------------------------------------------------
func _dire(fr: String, en: String) -> void:
	var t: String = lg.exploitation()._tr([fr, en])
	lg.exploitation()._evt("info", t)
	if rd() != null and _joueur_pres():
		rd().message.emit(t + " — " + lg.nom_ligne)


func _une_fois(cle: String, evt: String, repos: float) -> void:
	var t: float = Time.get_ticks_msec() * 0.001
	if t - float(_dit.get(cle, -1e9)) < repos or rd() == null:
		return
	_dit[cle] = t
	rd()._piquer(evt, lg)


func _prevenir(bord: Array, delta: float) -> void:
	for ev in c.evts:
		match String(ev[0]):
			"derniere_montee":
				_dire("Remontée fermée", "Lift closed")
			"se_vide":
				if lg.teleski():
					_dire("En fermeture : dernières perches", "Closing: last tows coming in")
				else:
					_dire("En fermeture : la remontée se vide", "Closing: the lift is emptying")
			"arretee":
				if sans_garage():
					_dire("Remontée arrêtée. Pas de garage connu : les véhicules restent en ligne", "Lift stopped. No known garage: the vehicles stay on the line")
				else:
					_dire("Remontée arrêtée", "Lift stopped")
			"ouverte":
				_dire("Remontée ouverte", "Lift open")
	_dire_compte(delta)
	var b: Array = _bord()
	var dedans: bool = not b.is_empty() and b[0].zone_vehicule(b[1]) != "ligne"
	if c.etat == Calcul.SORT_UN and not bord.is_empty():
		var vent: bool = lg.exploitation().a_panne("vent_fort") or lg.exploitation().a_panne("tempete")
		_une_fois("nuit", "RANG_SIEGE_SORTI_EN_PLEINE_TEMPETE" if vent and not lg.famille.begins_with("cabine")
			else "RANG_CABINE_UNIQUE_LA_NUIT", 600.0)
	# (dès que ses portes s'ouvrent dans une ligne qui se vide, sans attendre que tout soit rangé ; pas celui qui vient de
	# s'asseoir pour le dernier départ)
	var descend: bool = dedans and c.etat == Calcul.SE_VIDE and (rd().a_bord.is_empty() or a_l_arret(b[0], b[1])) \
			and float(b[0].zone(b[0]._vehicules[b[1]][1])[1]) > _frein(b[0]) + 1.0
	if not dedans or not (descend or c.etat in [Calcul.RANGE, Calcul.ARRETEE]):
		_t_bord = 0.0
		return
	if _t_bord == 0.0:
		_dire("Terminus : la remontée ferme, descendez", "End of the line: the lift is closing, please get off")
	_t_bord += delta
	if _t_bord > T_REFUS:
		_une_fois("refus", "RANG_TASSE_DANS_LE_CONTOUR" if c.range_au_contour() and c.etat == Calcul.ARRETEE
			else "RANG_REFUS_DE_DESCENDRE", 300.0)


## Le joueur pousse contre la banderole de l'entrée.
func banderole_forcee() -> void:
	_une_fois("banderole", "RANG_BANDEROLE_FORCEE", 40.0)


## « 41 cabines sur 111 au garage », ou rangées dans les gares quand la ligne n'a que ses voies de gare ; « » : rien à compter.
func compte() -> String:
	if not fine or not c.sait_ranger():
		return ""
	var en: bool = "--langue=en" in OS.get_cmdline_user_args()
	var cabine: bool = lg.famille.begins_with("cabine")
	var au_garage: bool = c.places_garage() > 0
	var n: int = c.ranges() - ((c.files[0] as Array).size() + (c.files[1] as Array).size() if au_garage else 0)
	var pl: bool = n > 1
	if en:
		return "%d of %d %s %s" % [n, c.nombre(), "cabins" if cabine else "chairs", "in the garage" if au_garage else "parked in the stations"]
	var quoi: String = ("cabine" if cabine else "siège") + ("s" if pl else "")
	var ou: String = "au garage" if au_garage else ("rangé" + ("e" if cabine else "") + ("s" if pl else "") + " dans les gares")
	return "%d %s sur %d %s" % [n, quoi, c.nombre(), ou]


var _t_compte: float = 0.0
var _compte_dit: String = ""


## Le compte, au premier véhicule rangé puis toutes les T_COMPTE s, au joueur près de la ligne.
func _dire_compte(delta: float) -> void:
	_t_compte -= delta
	if _t_compte > 0.0 or not c.etat in [Calcul.SE_VIDE, Calcul.RANGE] or c.ranges() == 0:
		return
	_t_compte = T_COMPTE
	var t: String = compte()
	if t != "" and t != _compte_dit and not t.begins_with("0 "):
		_compte_dit = t
		if rd() != null and _joueur_pres():
			rd().message.emit(t + " — " + lg.nom_ligne)


## Débrayable dont on ne connaît pas le garage : rien ne se range, et on le dit (retour d'essai du 30/12/2026).
func sans_garage() -> bool:
	return not (lg.fixe() or lg.teleski() or lg.vaetvient() or lg.navette() or lg.pulsee()) \
			and lignes().all(func(l: LigneRemontee) -> bool: return String(_donnees(l).get("type", "aucun")) == "aucun")


## Rallumée la nuit et oubliée : une pique, pas d'arrêt.
func surveiller_oubli(delta: float) -> void:
	_t_seule = 0.0 if _joueur_pres() else _t_seule + delta
	if _t_seule > T_OUBLI:
		_t_seule = -1e9
		if rd() != null:
			rd().pique.emit("RANG_REMONTEE_OUBLIEE_ALLUMEE", lg)


# --- d'un coup, loin du joueur ---------------------------------------------------------------------------
func poser_d_un_coup(ferme: bool) -> void:
	c.poser_final(ferme)
	if ferme:
		_vider_d_un_coup()
	for l in lignes():
		l.sonnerie_t = -1.0
		l.etat = "arret" if ferme else "marche"
		l.vitesse_reelle = 0.0 if ferme else l.vitesse_cran(l.cran)
	_appliquer_places()
	_changer()


## Personne ne reste assis ni tiré sur une ligne arrêtée loin des yeux ; les perches débrayables rentrent au magasin.
func _vider_d_un_coup() -> void:
	for l in lignes():
		for i in l._pax_veh:
			l._pax_veh[i][2] = 0
		if l.pret and not l._au_magasin.is_empty():
			_rentrer_perches(l)


func _rentrer_perches(l: LigneRemontee) -> void:
	var sl: float = l.s_lancement()
	var k: int = l._nb_au_magasin()
	for i in l._vehicules.size():
		if l._au_magasin[i] >= 0.0:
			continue
		if l.perches_a_rentrer() <= 0:
			break
		var s: float = maxf(sl - TeleskiGare.ECART_PREMIERE - (k - 1) * TeleskiGare.PAS_MAGASIN, l.s_debrayage())
		l._au_magasin[i] = s
		l._vehicules[i][1] = s
		if l.roule:
			l._placer(i)
		k += 1


func _appliquer_places() -> void:
	if not fine or not lg.roule:
		return
	if _ch.is_empty():
		for i in lg._vehicules.size():
			lg._vehicules[i][1] = lg._s_de_t(float(c.t_aig[c.aiguillage_de(i)]) if c.cache(i) else c.place(i))
	else:
		for v in _obj.size():
			_obj[v] = []
		for q in _veh.size():
			(_veh[q] as Array).fill(-1)
		_poser_chaine()
	_masque = not (c.ranges() > 0)            # (bascule refaite dans tous les cas)
	_maj_masque()
	for l in lignes():
		for i in l._vehicules.size():
			if cache(l, i):
				_cacher_net(l, i)
		# (posés tout de suite : une ligne lointaine attendait son tour, et l'on voyait en arrivant les anciennes places)
		if _masque and l.roule:
			l._etape_gdscript(0.0)


# --- réseau ----------------------------------------------------------------------------------------------
## Huit nombres au plus (relais) : [état, files aval × 1000 + amont, première dent (s), suites deux par deux × 300] ;
## trop de suites (une cabine sur deux au garage) : files + garage du haut en millièmes, et les places une par une (négatifs).
func etat_reseau() -> Array:
	var x: Array = [float(c.etat)]
	if not fine:
		return x
	var s: Array = c.suites()
	if s.size() > 11 and c.nombre() <= 5 * Calcul.PAR_NOMBRE and c.garage.size() == 2:
		x.append(float((c.files[0] as Array).size() * 1000 + (c.files[1] as Array).size())
			+ float((c.au_garage[1] as Array).size() * 2 + int(c._laisse[1])) / 1000.0)
		x.append(snappedf(float(s[0]), 0.001))
		return x + c.places()
	if s.size() > 11 or c.nombre() > 299:
		return x
	x.append(float((c.files[0] as Array).size() * 1000 + (c.files[1] as Array).size()))
	x.append(snappedf(float(s[0]), 0.001))
	for j in range(1, s.size(), 2):
		x.append(float(int(s[j]) * 300 + (int(s[j + 1]) if j + 1 < s.size() else 0)))
	return x


func recevoir(x: Array, regime: float, age: float) -> void:
	if x.is_empty():
		return
	preparer()
	var e: int = clampi(int(x[0]), 0, Calcul.REMET)
	var change: bool = e != c.etat
	if change:
		c.aller(e)
	if fine and x.size() >= 4 and _a_bord().is_empty():
		var s: Array = [float(x[2]) + regime * age]
		var pris: int = 0
		var haut: int = -1
		if float(x[3]) < 0.0:
			haut = roundi(fposmod(float(x[1]), 1.0) * 1000.0)
			s.append_array(c.suites_de_places(x.slice(3)))
			for j in range(1, s.size(), 2):
				pris += int(s[j])
		for j in range(3, x.size() if haut < 0 else 0):
			s.append(int(x[j]) / 300)
			s.append(int(x[j]) % 300)
			pris += int(x[j]) / 300
		var ecart: int = absi(pris - c.en_ligne())
		if ecart > (0 if e == Calcul.ARRETEE and lg.vitesse_reelle <= 0.0 else 2):
			if c.reprendre(e, s, [int(x[1]) / 1000, int(x[1]) % 1000], haut):
				_appliquer_places()
	if change:
		if e == Calcul.ARRETEE:
			_vider_d_un_coup()               # (arrivé après coup : personne à bord, perches au magasin)
		_changer()
	elif e == Calcul.OUVERTE and OccupationRemontees.closes.has(String(lg.name)) and Time.get_ticks_msec() * 0.001 - t_voeu > 8.0:
		annoncer_au_public(true)              # (station fermée, mais celle-ci rallumée avant notre arrivée)
