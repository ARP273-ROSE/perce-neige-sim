## Banc de la fermeture d'une remontée et du rangement de ses véhicules, dans la vraie station (docs/FERMETURE_STATION.md).
##   godot --headless --fixed-fps 30 --path . -s bench_rangement_3d.gd -- --mode=normal --meteo=beau \
##       --depart=domaine --station=X.cimes --rangements=../outils/rangement_vehicules.json --lignes=clé,clé [--entiere] [--loin-seul]
## Par ligne : fermeture en durée réelle (jamais d'arrêt avec quelqu'un en ligne, compte, chocs, sauts, quais), une cabine
## seule, remise en ligne (cadence), joueur resté à bord, puis fermeture et réouverture loin du joueur.
## « RANGJSON » : entrées réseau, relues par tests/test_rangement.py. Sortie : BANC_RANGEMENT OK / ECHEC (code 1).
extends SceneTree

const Calcul = preload("res://scripts/rangement_calcul.gd")
var _main: Node = null
var _f: int = 0
var _pret: int = 0
var _depart: int = 0
var _ok: bool = true
var _seules: PackedStringArray = PackedStringArray()
var _lignes: Array = []
var _lg: LigneRemontee = null
var _st: Node = null
var _r: RefCounted = null
var _phase: String = ""
var _t: float = 0.0
var _defauts: Dictionary = {}
var _avant: Dictionary = {}
var _i: int = -1
var _la: LigneRemontee = null            # tronçon où est le joueur
var _messages: Array = []
var _vus: Dictionary = {}
var _tour: int = 0
var _visible: Dictionary = {}          # [ligne, siège] → images de suite où un véhicule rangé reste visible
var _visible_max: int = 0
var _echange: Dictionary = {}            # véhicule → siège dessiné ; siège dessiné → image du dernier échange


func _initialize() -> void:
	_depart = Time.get_ticks_msec()
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--lignes="):
			_seules = a.trim_prefix("--lignes=").split(",", false)
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--rangements=") and not JSON.parse_string(FileAccess.get_file_as_string(a.trim_prefix("--rangements="))) is Dictionary:
			print("BANC_RANGEMENT ECHEC fichier --rangements absent ou illisible : ", a.trim_prefix("--rangements="))
			quit(1)
			return
	OccupationRemontees.heure_forcee = 11.0
	load("res://scripts/rangement_station.gd").autorise = true
	_main = load("res://scenes/main.tscn").instantiate()
	get_root().add_child(_main)
	process_frame.connect(_tick)


func _verif(label: String, cond: bool, detail: String = "") -> void:
	print("RANG %s %s%s" % ["[OK]  " if cond else "[ECHEC]", label, (" — " + detail) if detail != "" else ""])
	_ok = _ok and cond


func _fin() -> void:
	print("BANC_RANGEMENT %s" % ("OK" if _ok else "ECHEC"))
	process_frame.disconnect(_tick)
	FinBanc.quitter(self, _main, 0 if _ok else 1)


func _aller(p: String) -> void:
	_phase = p
	_t = 0.0
	_defauts = {}
	_avant = {}


func _suivante() -> void:
	if _lignes.is_empty():
		if "--entiere" in OS.get_cmdline_user_args() and not _vus.has("entiere"):
			_r = null
			_vus = {"entiere": true, "ordre": []}
			for r in _st.toutes():
				_st.rallumer(r.lg) if not r.ouverte() else null
			_aller("entiere")
			return
		_fin()
		return
	_lg = _lignes.pop_front()
	print("RANG ===== %s" % _lg.name)
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--intervalle=%s:" % _lg.name):      # (débit d'un reportage, avant qu'un paquet le porte)
			_lg.espacement = float(a.get_slice(":", 1)) * _lg.vitesse
	_main.aller_a_remontee(_lg)
	_aller("construction")


func _tick() -> void:
	_f += 1
	var relief = _main.get("relief")
	if relief == null or not relief.pret or _f < 30:
		if Time.get_ticks_msec() - _depart > 300000:
			_verif("station chargée", false)
			_fin()
		return
	if not _main.mode_skieur:
		_main.basculer_skieur()
		return
	_pret += 1
	if _pret < 60 or _main.remontees == null or not _main.remontees.pret:
		return
	if _st == null:
		_st = load("res://scripts/rangement_station.gd").actif
		_verif("option posée", _st != null)
		for e in _main.remontees.lignes:
			if String(e[0].name) in _seules:
				_lignes.append(e[0])
		_verif("lignes trouvées", _lignes.size() == _seules.size(), "%d sur %d" % [_lignes.size(), _seules.size()])
		_main.remontees.message.connect(func(t: String) -> void: _messages.append(t))
		_main.remontees.pique.connect(func(e: String, _l: LigneRemontee) -> void: _messages.append(e))
		if not _ok:
			_fin()
			return
		_suivante()
		return
	var dt: float = 1.0 / 30.0
	_t += dt
	_tour += 1
	if _r != null and _phase != "construction":
		_surveiller(dt)
		_skieurs(dt)
	call("_ph_" + _phase)


var _t_prete: float = 0.0               # moment où la ligne, reconstruite au retour, s'est remise à avancer
var _sp: SkieursPistes = null
var _sk: Dictionary = {"t": -1.0, "file": 0, "file_max": 0, "revenus": 0, "effaces": 0, "partis": 0}
var _sauts: int = 0
var _dernier_j: Array = []
var _sk_dit: Dictionary = {}
var _sk_vus: Dictionary = {}            # skieurs à l'image à l'instant d'avant : numéro → place


## Skieurs du décor : dès l'ordre de fermer, personne ne vient ni ne reste dans la gare ; nul ne s'efface devant le joueur.
func _skieurs(dt: float) -> void:
	if _sp == null:
		_sp = _main.find_children("*", "SkieursPistes", true, false)[0]
	var pc: Vector3 = _main.get_viewport().get_camera_3d().global_position
	var c: Vector2 = Vector2(pc.x, pc.z)
	var nf: int = 0
	for k in _sp._files:
		if int(k[0]) == _lg.get_instance_id():
			nf += (_sp._files[k] as Array).size()
	if OccupationRemontees.accueille(_lg):
		if float(_sk["t"]) >= 0.0:
			_sk["t"] = -1.0
			_sk["revenus"] = 0
		_sk["file"] = nf
		_sk["file_max"] = maxi(_sk["file_max"], nf)
		_sk["revenus"] = maxi(_sk["revenus"], nf)
		_sk_vus.clear()
		return
	if float(_sk["t"]) < 0.0:
		_sk["t"] = 0.0
		# (trois skieurs de plus, en attente au milieu de la gare aval)
		if _phase == "fermer" and not _sp._stations.is_empty():
			for st0 in _sp._stations:
				if st0["lg"] == _lg:
					for j in 3:
						var a: Vector3 = st0["aval"]
						_sp._n_ids += 1
						_sp._agents.append({"id": _sp._n_ids, "i": 0, "s": 0.0, "sens": 1.0, "v": 5.0, "amp": 3.0, "per": 20.0, "ph": 0.0, "dec": 0.0,
							"casque": true, "fille": false, "type": "normal", "ech": 1.0, "cible": a, "ligne": st0, "attente_q": 0.0, "q": Vector2(a.x + j, a.z)})
					break
	_sk["t"] = float(_sk["t"]) + dt
	if nf > 0 and float(_sk["t"]) > 0.2:
		_defauts["file encore là, remontée fermée (%d)" % nf] = true
	var vus: Dictionary = {}
	for l in [_sp._agents, _sp._descendus]:
		for ag in l:
			var q: Vector2 = ag["vu"] if ag.has("vu") else ag.get("q", Vector2.INF)
			vus[int(ag["id"])] = Vector2.INF if ag.has("cible") and ag["ligne"]["lg"] != _lg or ag.has("tph") else q     # (il embarque à une remontée voisine ouverte ; il passe la porte au fond du quai)
			_sk_dit[int(ag["id"])] = "%s t %.0f, %s e %.0f à %.0f s" % ["agent" if l == _sp._agents else "parti", float(ag.get("t", -1.0)), ["cible", "suit", "retirer", "but", "part", "pied", "type"].filter(func(c1: String) -> bool: return ag.has(c1)), float(ag.get("e", -1.0)), _sk["t"]] + (" but %s" % [ag["but"]] if ag.has("but") else "")
			if q == Vector2.INF or ag.has("suit") or float(_sk["t"]) < 30.0 or l == _sp._descendus and float(ag["t"]) < 30.0:
				continue
			for lg in _r.lignes():
				for aval in [true, false]:
					if _r.fine and _sp._rect_gare(lg, aval).grow(-2.0).has_point(SkieursPistes._local(lg, q)):
						if _sauts < 12:
							_sauts += 1
							print("RANG saut non, skieur : %s en %s de %s, phase %s" % [_sk_dit[int(ag["id"])], SkieursPistes._local(lg, q), _sp._rect_gare(lg, aval), _phase])
						_defauts["skieur dans la gare fermée (%s, %s, %s)" % [lg.name, "aval" if aval else "amont", "agent" if l == _sp._agents else "débarqué"]] = true
	for id in _sk_vus:
		if not vus.has(id):
			var q0: Vector2 = _sk_vus[id]
			if q0.distance_to(c) < 100.0 and not _sp._hors_champ(Vector3(q0.x, _sp._hauteur(q0), q0.y)):
				_sk["effaces"] = int(_sk["effaces"]) + 1
				if int(_sk["effaces"]) < 60:
					print("RANG effacé à %.0f m : %s, dernier relevé %s" % [q0.distance_to(c), _sk_dit.get(id), (q0 - c).snappedf(1.0)])
	_sk_vus = vus
	_sk["partis"] = maxi(_sk["partis"], _sp._descendus.filter(func(d: Dictionary) -> bool: return d.has("part")).size())


## À chaque image : arrêt avec du monde, saut d'un véhicule dessiné, choc ou perte.
func _surveiller(dt: float) -> void:
	var c: Calcul = _r.c
	if _phase != "retour" or not (_lg.pret and _lg.is_processing()):
		_t_prete = _t if _phase == "retour" else 0.0
	if _phase == "bord" and _sauts < 12:
		var pj: Vector3 = _main.skieur.global_position
		var ici_j: Array = _main.remontees.vehicule_du_skieur()
		if pj.y < _lg.global_position.y - 500.0 or not ici_j.is_empty() and ici_j[0]._vehicules[ici_j[1]][0].position.y < -500.0:
			_sauts += 1
			print("RANG saut joueur à %.2f s : %s, %s siège %s, véhicule %d, à bord %s, reste %s, position %s, s %.1f, _dernier %s" % [_t, pj, ici_j[0].name if not ici_j.is_empty() else "", ici_j.slice(1), _r.vehicule(ici_j[0], ici_j[1]) if not ici_j.is_empty() else -9,
				_main.remontees.a_bord.slice(1), _main.remontees._reste_cabine.slice(1), ici_j[0]._vehicules[ici_j[1]][0].position if not ici_j.is_empty() else Vector3.ZERO, float(ici_j[0]._vehicules[ici_j[1]][1]) if not ici_j.is_empty() else 0.0, _dernier_j])
		_dernier_j = [_t, ici_j[0].name, ici_j[1]] if not ici_j.is_empty() else []
	if _tour % 15 == 0:
		if _r.fine:
			var e: String = c.controle()
			if e != "":
				_defauts[e.substr(0, 40)] = true
		if _lg.etat != "marche" and _lg.exploitation().pannes.is_empty() and _phase in ["fermer", "bord"] and _monde() > 0:
			_defauts["arrêt demandé avec %d véhicules chargés en ligne" % _monde()] = true
	if not _r.fine or (_phase == "asseoir" or _phase == "bord" and _t < 3.0):
		return                              # (asseoir : posé d'un coup, son poids fait descendre le câble)
	# (tronçons enchaînés : un véhicule change de siège dessiné à la gare intermédiaire ; suivi par son numéro du calcul)
	var chaine: bool = not _r._ch.is_empty()
	if chaine and not _r.masque():
		_avant.clear()
		return
	for l in _r.lignes():
		for i in l._vehicules.size():
			var v: Node3D = l._vehicules[i][0]
			if _r.cache(l, i):
				# (une ligne éloignée n'avance qu'une image sur 2 à 4 : le siège quitté s'efface à son pas suivant)
				var vu: int = int(_visible.get([l.name, i], 0)) + 1 if v.visible and v.position.y > -1000.0 and v.position.distance_to(l.point_vue) < 400.0 \
						and _r.garage_de(l, i) == null else 0          # (sur le rail d'un garage dessiné : il s'y voit, c'est voulu)
				_visible[[l.name, i]] = vu
				_visible_max = maxi(_visible_max, vu)
				if vu > 4:
					_defauts["véhicule au garage visible (%s, siège %d, %s)" % [l.name, i, Calcul.NOMS[c.etat]]] = true
				if not chaine:
					_avant.erase(i)
				continue
			_visible.erase([l.name, i])
			var n: int = _r.vehicule(l, i)
			if chaine and _echange.get(n) != [l.name, i]:
				if _echange.has(n):
					_echange[_echange[n]] = _tour
				_echange[n] = [l.name, i]
				_echange[[l.name, i]] = _tour
			if v.position.distance_to(l.point_vue) > 100.0 or not v.visible:
				_avant.erase(n)
				continue
			if chaine and _tour - int(_echange[[l.name, i]]) < 3:
				continue
			var ici: Vector3 = l.global_transform * v.position
			if _avant.has(n):
				var d: float = ici.distance_to(_avant[n][0])
				if d > l.vitesse * dt * 1.6 * (_tour - _avant[n][1]) + 0.25:
					if _sauts < 12:
						_sauts += 1
						print("RANG saut à %.2f s : %s siège %d (véhicule %d), %s vers %s, vue %s, joueur %s à bord %s, échange il y a %d images, constructions %s, prêts %s" % [_t, l.name, i, n, _avant[n][0], ici, l.point_vue,
							_main.skieur.global_position, _main.remontees.vehicule_du_skieur().slice(1, 2), _tour - int(_echange.get([l.name, i], -1)), _r.lignes().map(func(k: LigneRemontee) -> int: return k.fois_pret),
							_r.lignes().map(func(k: LigneRemontee) -> bool: return k.pret)])
					_defauts["saut du véhicule %d de %.2f m (%s, %s, tenu %s, module %s, écart %s)" % [n, d, l.zone_vehicule(i), Calcul.NOMS[c.etat], c.tenu(n), l._noyau_valide(),
						(ici - _avant[n][0]).snappedf(0.01)]] = true
			_avant[n] = [ici, _tour]


func _monde() -> int:
	var n: int = 0
	for l in _r.lignes():
		for i in l._vehicules.size():
			if (l._au_magasin.is_empty() or l._au_magasin[i] < 0.0) and l.zone_vehicule(i) == "ligne" and not l.vaetvient() \
					and not _r.a_l_arret(l, i) and l.passagers(i, _main.remontees._brin_montant(l, i)) > 0:
				n += 1
	return n


func _bilan() -> String:
	return "défauts : " + (", ".join(_defauts.keys().slice(0, 4)) if not _defauts.is_empty() else "aucun") + (" ; siège quitté encore visible %d image(s) au plus" % _visible_max if _visible_max > 0 else "")


## Plus grand défaut d'écart entre deux places qui se suivent sur le câble (s).
func _irregularite() -> float:
	var c: Calcul = _r.c
	if not _r.fine or c.dents.is_empty():
		return 0.0
	var ts: Array = Array(c.dents)
	ts.sort()
	var pire: float = 0.0
	for k in ts.size():
		pire = maxf(pire, absf(fposmod(ts[(k + 1) % ts.size()] - ts[k], c.T) - c.pas))
	return pire


func _ph_construction() -> void:
	if not (_lg.pret and _lg.roule and _lg.is_processing()) or _t < 5.0 or _t < 200.0 and _lg.jumele() \
			and _lg.chaine().any(func(l: LigneRemontee) -> bool: return not l.pret):
		if Time.get_ticks_msec() - _depart > 2400000:
			_verif("%s construite" % _lg.name, false)
			_fin()
		return
	_r = _st.de(_lg)
	for l in _r.lignes():
		l.exploitation().hasard = false
	_echange.clear()
	_r.preparer()
	var c: Calcul = _r.c
	if not _r._ch.is_empty():
		print("RANG tronçons %s, parcours %s, aiguillages %s" % [_r.lignes().map(func(l: LigneRemontee) -> String: return l.name), _r._segs, c.t_aig])
	print("RANG type %s, calcul %s, module C++ %s, %d véhicules, tour %.0f s, écart %.1f s, contour %s (places %d/%d), garage %s, %d véhicules chargés" % [
		_r.donnees.get("type", "sans clé"), _r.fine, _lg._noyau != null, c.nombre(), c.T, c.pas, c.contour,
		(c.fente[0] as Array).size(), (c.fente[1] as Array).size(), c.garage, _monde()])
	_vus = {"n": c.nombre(), "noyau": _lg._noyau != null, "ecart0": _irregularite()}
	if "--places-seules" in OS.get_cmdline_user_args():
		var par_gare: Array = [0, 1].map(func(g: int) -> int: return c.contour[g])
		_verif("un véhicule toutes les %.1f s absorbé" % c.pas, not _r.fine or c.pas * minf(c.vq[0], c.vq[1]) > c._ecart_file(0, 1) * 1.15,
			"%.2f m entre deux au quai pour %.2f m l'un ; en gare %s, tout y tient : %s ; nombre réel %s" % [c.pas * minf(c.vq[0], c.vq[1]),
			c._ecart_file(0, 1), par_gare, c.tout_en_gare, _r.donnees.get("nombre", "inconnu")])
		_suivante()
		return
	if "--bord-seul" in OS.get_cmdline_user_args():
		_aller("asseoir")                   # (essai court : le joueur à bord pendant la fermeture)
		return
	if "--loin-seul" in OS.get_cmdline_user_args():
		_aller("loin")                      # (essai court : fermée loin du joueur, puis le retour)
		return
	_st.fermer(_lg)
	_aller("fermer")


func _ph_fermer() -> void:
	var c: Calcul = _r.c
	if c.etat == Calcul.SE_VIDE and not _vus.has("vide"):
		_vus["vide"] = _t
		_vus["v0"] = _lg.vitesse_reelle
	if c.etat in [Calcul.SE_VIDE, Calcul.RANGE] and not c.arret_demande and c.ranges() > 0 and _lg.vitesse_reelle < float(_vus.get("v0", 0.0)) - 0.05:
		_defauts["câble ralenti pendant le rangement (%.2f m/s)" % _lg.vitesse_reelle] = true
	if c.etat == Calcul.RANGE and not _vus.has("range"):
		_vus["range"] = _t
		_vus["prevu"] = c.duree_restante() if _r.fine else 0.0
	if c.etat == Calcul.ARRETEE and _lg.vitesse_reelle <= 0.0 and _t > float(_vus.get("arret", 1e9)) + 5.0:
		_verif("fermeture", _defauts.is_empty(), "%.0f s en tout, dont %.0f s d'annonce ; tour de câble %.0f s, %.2f m/s ; dernier passager descendu à %.0f s, fini %.0f s après (prévu %.0f + arrêt) ; %s" % [
			_vus["arret"], _vus.get("vide", 0.0), c.T, _vus.get("v0", 0.0), _vus.get("range", -1.0),
			float(_vus["arret"]) - float(_vus.get("range", 0.0)), _vus.get("prevu", 0.0), _bilan()])
		if _r.fine:
			_verif("arrêtée", c.nombre() == _vus["n"] and c.a_quai(0) >= 1 and c.a_quai(1) >= 1, "%d en ligne, %d + %d en file, %s au garage, à quai %d/%d" % [
				c.en_ligne(), c.files[0].size(), c.files[1].size(), c.au_garage.map(func(g: Array) -> int: return g.size()), c.a_quai(0), c.a_quai(1)])
		_verif("fermée aux passagers", not OccupationRemontees.embarque(_lg))
		_verif("skieurs du décor partis dès l'ordre", int(_sk["partis"]) >= 3 and int(_sk["effaces"]) <= 1, "%s ; débarqués ou partis restants %d" % [_sk, _sp._descendus.size()])
		_sk["effaces"] = 0
		_vus["entree"] = load("res://scripts/rangement_station.gd").entree_ligne(_lg)
		print("RANGJSON " + JSON.stringify(_vus["entree"]))
		_st.sortir_une(_lg)
		_aller("une")
	elif c.etat == Calcul.ARRETEE and not _vus.has("arret"):
		_vus["arret"] = _t
	elif _t > 5000.0:
		_verif("fermeture", false, "bloquée à %s, %d chargés, %s" % [Calcul.NOMS[c.etat], _monde(), _bilan()])
		_suivante()


func _ph_une() -> void:
	if _t < 100.0:
		return
	var c: Calcul = _r.c
	_verif("une cabine sortie", _defauts.is_empty() and _lg.etat == "marche" and (c.etat == Calcul.SORT_UN) and (not c.tout_rentre() or not _r.fine or c.en_ligne() == 2),
		"%d en ligne ; %s" % [c.en_ligne(), _bilan()])
	_st.rallumer(_lg)
	_aller("rouvrir")


func _ph_rouvrir() -> void:
	var c: Calcul = _r.c
	if c.etat == Calcul.OUVERTE and _t > float(_vus.get("rouvert", 1e9)) + 3.0:
		var ecart: float = 0.0
		if _r.fine:
			var ts: Array = []
			if _r._ch.is_empty():
				for e in _lg._vehicules:
					ts.append(_lg._t_de_s(float(e[1])))
			else:
				for q in _r._ch.size():
					for i in _r._ch[q]._vehicules.size():
						ts.append(_r._place_lue(q, i))
			ts.sort()
			for k in ts.size():
				ecart = maxf(ecart, absf(fposmod(ts[(k + 1) % ts.size()] - ts[k], c.T) - c.pas))
		if ecart >= 0.05 + 0.01 * c.pas:
			var ts2: Array = []
			for e in _lg._vehicules:
				ts2.append(_lg._t_de_s(float(e[1])))
			print("RANG écarts : vitesse %.2f, %s" % [_lg.vitesse_reelle, range(ts2.size()).map(func(i: int) -> String: return "%.2f/%.2f" % [ts2[i], c.place(i)])])
		print("RANG skieurs revenus : %s" % _sk)
		_verif("rouverte", _defauts.is_empty() and OccupationRemontees.embarque(_lg) and ecart < maxf(0.05 + 0.01 * c.pas, float(_vus["ecart0"]) + 0.05) and c.nombre() == _vus["n"]
			and _r.lignes().all(func(l: LigneRemontee) -> bool: return l._noyau == null or l._noyau_valide()), "en %.0f s, cadence à %.3f s près (%.3f avant la fermeture) ; %s" % [_vus["rouvert"], ecart, _vus["ecart0"], _bilan()])
		if _r.fine:
			_aller("reseau")
		elif _lg.vaetvient():
			_aller("asseoir")
		else:
			_aller("loin")
	elif c.etat == Calcul.OUVERTE and not _vus.has("rouvert"):
		_vus["rouvert"] = _t
	elif _t > 4000.0:
		_verif("rouverte", false, "bloquée à %s ; câble %s %.2f m/s, files %s à %s m, places %s, lancés %s, à lâcher %s, tenus %s, dents prises %d" % [Calcul.NOMS[c.etat], _lg.etat, _lg.vitesse_reelle,
			c.files, c._px, [c._place_file(0, 0), c._place_file(1, 0)], c._elan, c._a_lacher, c._tenir, c.en_ligne()])
		_aller("loin")


## L'état d'un autre joueur, tel que le relais le donne : repris d'un coup, puis rouvert de même ; la fermeture de la
## station n'est acceptée que de l'hôte, la réouverture de chacun.
func _ph_reseau() -> void:
	var st: GDScript = load("res://scripts/rangement_station.gd")
	var c: Calcul = _r.c
	var e: Array = JSON.parse_string(JSON.stringify(_vus["entree"]))
	var oui := func(_n: String) -> bool: return true
	for l in _r.lignes():
		l.appliquer_etat_reseau(2, l.cran, 1.0)
		l.vitesse_reelle = 0.0
	var pris: bool = st.recevoir(e, false, 0.2, oui)
	var n: int = 0
	for j in range(3, (e[7] as Array).size()):
		n += int(e[7][j]) / 300
	_verif("réseau : état repris", pris and c.etat == Calcul.ARRETEE and c.en_ligne() == n and c.controle() == ""
		and c.files[0].size() == int(e[7][1]) / 1000 and c.files[1].size() == int(e[7][1]) % 1000, "%d en ligne, %d + %d en file %s" % [
		c.en_ligne(), c.files[0].size(), c.files[1].size(), c.controle()])
	var s0: int = _st.seq
	st.recevoir([st.NOM_STATION, 0.0, 0.0, 0.0, 0, 0, 0.0, [1.0, s0 + 1.0]], false, 0.0, oui)
	_verif("réseau : seul l'hôte ferme la station", _st.seq == s0 and not _st.fermee)
	_verif("réseau : entrée des pannes laissée aux pannes", not st.recevoir(["x_pannes", 0.0, 0.0, 0.0, 0, 0, 0.0, []], true, 0.0, oui))
	for l in _r.lignes():
		l.cap_reseau = -1.0
	_r.poser_d_un_coup(false)
	_verif("réseau : rouverte", c.etat == Calcul.OUVERTE and c.en_ligne() == _vus["n"] and _lg.etat == "marche")
	_aller("asseoir")


## Le joueur est assis dans un véhicule qui descend vers le bas, et n'en sort pas de lui-même.
func _ph_asseoir() -> void:
	var rd: RemonteesDomaine = _main.remontees
	if _lg.vaetvient() and _lg.get("_phase") != "route":
		return
	var l: LigneRemontee = _r.lignes()[-1]
	for i in l._vehicules.size():
		if l.zone_vehicule(i) == "ligne" and (l.vaetvient() or not rd._brin_montant(l, i) and l.point(float(l._vehicules[i][1]))[0].z < -0.4 * l.longueur_h()):
			rd.quitter()
			rd.a_bord = [l, i, 0, false, true] if not rd._brin_montant(l, i) else [l, i, 0, true, false]
			_main.skieur.embarque = true
			# (siège lointain, encore à sa cachette 2 km plus bas : le joueur mis dedans d'office y restait, et tout ce qui
			# l'entourait paraissait sauter ; en jeu, on ne monte que dans un véhicule qu'on voit)
			l._placer(i)
			_main.skieur.global_position = l._vehicules[i][0].global_position
			_i = i
			_la = l
			_messages.clear()
			_vus["arrive"] = -1.0
			_st.fermer(_lg)
			_r.c.t_etat = 100.0
			_aller("bord")
			return


func _ph_bord() -> void:
	var c: Calcul = _r.c
	var rd: RemonteesDomaine = _main.remontees
	# (tronçons enchaînés : il part du haut du dernier, et change de siège dessiné aux gares intermédiaires)
	var b: Array = rd.vehicule_du_skieur()
	if not b.is_empty() and int(b[1]) >= 0:
		_la = b[0]
		_i = b[1]
	var en_ligne: bool = _la.zone_vehicule(_i) == "ligne" or _la != _r.lignes()[0] and not _r.a_l_arret(_la, _i)
	if float(_vus["arrive"]) < 0.0 and en_ligne and _la.zone_vehicule(_i) == "ligne" and _la.etat != "marche":
		_defauts["arrêt avec le joueur en ligne"] = true
	if float(_vus["arrive"]) < 0.0 and not en_ligne:
		_vus["arrive"] = _t
	# (garage dessiné, à rail : sa cabine l'y emmène avec les autres, il peut en descendre ; ailleurs, elle disparaîtrait avec lui)
	if _r.cache(_la, _i) and _r.garage_de(_la, _i) == null and not rd.vehicule_du_skieur().is_empty():
		_defauts["joueur au garage"] = true
	if c.etat == Calcul.ARRETEE and _t > float(_vus["arrive"]) + 40.0 and _lg.vitesse_reelle <= 0.0:
		var ici: Array = rd.vehicule_du_skieur()
		var p: Vector3 = _main.skieur.global_position
		_verif("joueur à bord pendant la fermeture", _defauts.is_empty(), "arrivé après %.0f s ; encore dans le véhicule : %s ; portes fermées %s ; %s ; dit : %s" % [
			_vus["arrive"], not ici.is_empty(), _la.portes_fermees(_i), _bilan(), _messages])
		if not ici.is_empty():
			_verif("il peut sortir", _la.vaetvient() or not _la.portes_fermees(_i))
			_verif("il est prévenu", _messages.any(func(m: String) -> bool: return m.begins_with("Terminus") or m.begins_with("End of the")))
		rd.quitter()
		_verif("« descendre » le libère", rd.a_bord.is_empty() and not _main.skieur.embarque and p.distance_to(_main.skieur.global_position) < 20.0)
		_st.rallumer(_lg)
		_aller("loin")
	elif _t > 5000.0:
		_verif("joueur à bord", false, "bloquée à %s ; %s" % [Calcul.NOMS[c.etat], _bilan()])
		_aller("loin")


## Loin de tous : fermée d'un coup, retrouvée fermée au retour.
func _ph_loin() -> void:
	if _t < 0.05:
		var p: Vector3 = _lg.global_position
		var loin: LigneRemontee = null
		for e in _main.remontees.lignes:
			if e[0] != _lg and (loin == null or e[0].global_position.distance_to(p) > loin.global_position.distance_to(p)):
				loin = e[0]
		_main.aller_a_remontee(loin)
		_vus["loin"] = loin.global_position.distance_to(p)
	elif _lg.is_processing() and _t < 600.0:
		return
	elif not _vus.has("ferme_loin"):
		_vus["ferme_loin"] = _t
		_st.rallumer(_lg) if not _r.ouverte() else null
		_vus["proche"] = _lg.is_processing()
		if _r.ouverte():
			_st.fermer(_lg)
		else:
			_vus.erase("ferme_loin")
	elif _t > float(_vus["ferme_loin"]) + 3.0:
		_verif("loin (%.0f m) : fermée d'un coup" % _vus["loin"], _vus["proche"] or _r.etat() == Calcul.ARRETEE and _lg.etat == "arret",
			"trop près, non essayé" if _vus["proche"] else "")
		if _vus["proche"]:
			_suivante()
			return
		_main.aller_a_remontee(_lg)
		_aller("retour")


func _ph_retour() -> void:
	if _r.lignes().size() > 1 and _r._garage_prend_tout():
		_retour_chaine()
		return
	if not (_lg.pret and _lg.is_processing()) or _t < 5.0 or _t - _t_prete < 5.0:
		if _t > 3000.0:
			_verif("retour", false, "ligne pas revenue")
			_suivante()
		return
	var c: Calcul = _r.c
	var caches: int = 0
	for l in _r.lignes():
		for i in l._vehicules.size():
			caches += int(_r.cache(l, i))
	_verif("retour : toujours fermée", c.etat == Calcul.ARRETEE and _lg.etat == "arret" and _defauts.is_empty() and _lg.vitesse_reelle <= 0.0,
		"%d en ligne, %d cachés, à quai %d/%d ; %s" % [c.en_ligne(), caches, c.a_quai(0) if _r.fine else -1, c.a_quai(1) if _r.fine else -1, _bilan()])
	if _lg.vaetvient():
		_st.rallumer(_lg)
	else:
		_lg.exploitation().commande("demarrer")     # (au pupitre, ou un joueur d'une version sans rangement)
	_aller("pupitre")


## Chaîne de tronçons : construits l'un après l'autre au retour du joueur. Premier retour : ses cabines ne doivent pas se
## voir sur le câble, puis tout est au garage. Second retour : rallumée avant que tous les tronçons soient là, elle attend,
## puis les cabines ressortent une à une.
func _retour_chaine() -> void:
	var c: Calcul = _r.c
	var n: int = int(_vus.get("retours", 0))
	if _r._attend:
		_vus["partiel"] = int(_vus.get("partiel", 0)) + 1
		var pires: int = 0
		for l in _r.lignes():
			if l.pret:
				for i in l._vehicules.size():
					var v: Node3D = l._vehicules[i][0]
					var k: Array = [l.name, i]
					var vu: bool = v.is_visible_in_tree() and v.position.y > -1000.0 and _r.cache(l, i) and v.position.distance_to(l.point_vue) < 700.0
					_visible[k] = int(_visible.get(k, 0)) + 1 if vu else 0
					pires = maxi(pires, _visible[k])
		if pires > 15:
			_defauts["cabine fermée visible pendant la construction (%d images)" % pires] = true
		var prets: Array = _r.lignes().filter(func(l: LigneRemontee) -> bool: return l.pret and l.roule)
		if n == 1 and not prets.is_empty() and not _vus.has("rallume"):
			_vus["rallume"] = _tour
			prets[0].exploitation().commande("demarrer")
		elif n == 1 and _vus.has("rallume") and _tour > int(_vus["rallume"]) + 2 and not _vus.has("tenue"):
			# (« sonnerie_t » : le départ est annoncé quelques secondes avant que le câble bouge)
			_vus["tenue"] = c.etat == Calcul.REMET and (prets[0].etat == "marche" or prets[0].sonnerie_t >= 0.0) and _r.refuse(_main.skieur.global_position)
			_vus["dit"] = "%s, %s, embarquement refusé : %s" % [Calcul.NOMS[c.etat], prets[0].etat, _r.refuse(_main.skieur.global_position)] + ", sonnerie %.1f s" % prets[0].sonnerie_t
	if _t > 3000.0:
		_verif("retour", false, "chaîne pas revenue")
		_suivante()
		return
	if not _r.fine or not _r.lignes().all(func(l: LigneRemontee) -> bool: return l.pret):
		_vus.erase("complete")
		return
	if not _vus.has("complete"):
		_vus["complete"] = _t
		_vus["ranges0"] = c.ranges()
	if _t < float(_vus["complete"]) + (5.0 if n == 0 else 60.0):
		return
	if n == 0:
		var caches: int = 0
		for l in _r.lignes():
			for i in l._vehicules.size():
				caches += int(_r.cache(l, i))
		_verif("retour, tronçon après tronçon : cabines jamais montrées, puis tout au garage", c.etat == Calcul.ARRETEE and _defauts.is_empty()
			and int(_vus.get("partiel", 0)) > 0 and c.ranges() == c.nombre() and _lg.etat == "arret" and c.a_quai(0) == 1 and c.a_quai(1) == 1,
			"%d images incomplètes, %d sièges cachés, à quai %d/%d ; %s" % [_vus.get("partiel", 0), caches, c.a_quai(0), c.a_quai(1), _bilan()])
		_vus["retours"] = 1
		_vus.erase("complete")
		_vus["partiel"] = 0
		_aller("loin2")
		return
	_verif("rallumée avant la fin de la construction : elle attend, puis les cabines ressortent une à une", _vus.get("tenue", false) and _defauts.is_empty()
		and int(_vus["ranges0"]) >= c.nombre() - 2 and c.etat == Calcul.REMET and c.ranges() < int(_vus["ranges0"]) and c.ranges() > 0 and _lg.etat == "marche",
		"attend : %s ; %d au garage à la fin de la construction, %d une minute après ; %s ; %s" % [_vus.get("dit", "pas vu"), _vus["ranges0"], c.ranges(), Calcul.NOMS[c.etat], _bilan()])
	_suivante()


func _ph_loin2() -> void:
	if _t < 0.05:
		var p: Vector3 = _lg.global_position
		var loin: LigneRemontee = null
		for e in _main.remontees.lignes:
			if e[0] != _lg and (loin == null or e[0].global_position.distance_to(p) > loin.global_position.distance_to(p)):
				loin = e[0]
		_main.aller_a_remontee(loin)
	elif _t > 5.0 and (_t > 60.0 or _r.lignes().all(func(l: LigneRemontee) -> bool: return not l.pret)):
		_main.aller_a_remontee(_lg)
		_aller("retour")


func _ph_pupitre() -> void:
	if _t < 15.0:
		return
	_verif("remise en marche au pupitre : la ligne rouvre", _r.etat() in [Calcul.REMET, Calcul.OUVERTE] and _lg.etat == "marche", Calcul.NOMS[_r.etat()])
	_suivante()


## Station entière : tout ferme, du haut vers le bas, puis tout se rallume.
func _ph_entiere() -> void:
	if _t < 60.0:
		return
	var l: Array = _st.toutes()
	if not _vus.has("t0"):
		_vus["t0"] = _t
		_verif("station entière : fermeture acceptée", _st.fermer_station())
	for r in l:
		if r.etat() == Calcul.ARRETEE and not r in _vus["ordre"]:
			_vus["ordre"].append(r)
	var reste: Array = l.filter(func(r: RefCounted) -> bool: return r.etat() != Calcul.ARRETEE)
	if reste.is_empty() or _t > 9000.0:
		_verif("station entière fermée", reste.is_empty(), "%d remontées en %.0f s ; restent %s ; ordre : %s" % [l.size(), _t - float(_vus["t0"]),
			reste.map(func(r: RefCounted) -> String: return "%s %s" % [r.lg.name, Calcul.NOMS[r.etat()]]),
			_vus["ordre"].map(func(r: RefCounted) -> String: return "%s %.0f m" % [r.lg.name, _st._haut(r).y])])
		_st.rallumer_tout()
		_aller("tout")


func _ph_tout() -> void:
	var reste: Array = _st.toutes().filter(func(r: RefCounted) -> bool: return not r.ouverte())
	if reste.is_empty() or _t > 1500.0:
		_verif("tout rallumé", reste.is_empty() and not _st.fermee and OccupationRemontees.closes.is_empty(), "en %.0f s ; restent %d ; fermées %s" % [
			_t, reste.size(), OccupationRemontees.closes.keys()])
		_fin()
