## Joueur du banc REJOINDRE (lancé par bench_reseau_rejoindre_3d.gd, pas seul) :
##   godot --headless --path . -s reseau_banc_rejoindre.gd -- --role=A|B --url=ws://… --sortie=DOSSIER [--code=…]
## A crée le salon et se tient tour à tour : sur la neige au pied de Grattalu, assis sur un siège de Grattalu parti de
## la gare aval, assis dans une cabine de la Daille en ligne. À chaque étape, B (Rejoindre.rejoindre, le geste de
## la touche P) le rejoint, puis relève 8 s durant : distance à A tel qu'il le dessine, même véhicule, chutes, au sol
## et chaussé (neige). B écrit etape_N.txt à la fin de chaque étape : A passe alors à la suivante.
extends SceneTree

const Rejoindre = preload("res://scripts/rejoindre_joueur.gd")
const SIEGE: String = "tsd6_grattalu"
const CABINE: String = "tcd10_daille"
const MESURE_S: float = 8.0
const POSE_S: float = 1.5                # (le temps de se poser, avant de mesurer)

var _main: Node = null
var _f: int = 0
var _role: String = "A"
var _url: String = ""
var _sortie: String = "/tmp/reseau_rejoindre"
var _code: String = ""
var _rc: ReseauClient = null
var _phase: String = "charge"
var _etape: int = 0
var _t: float = 0.0
var _t_total: float = 0.0
var _id_a: int = -1
var _mesures: Array = []                 # (B) une par étape
var _cur: Dictionary = {}
var _chutes: int = 0
var _evts: Array = []


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--role="):
			_role = a.trim_prefix("--role=")
		elif a.begins_with("--url="):
			_url = a.trim_prefix("--url=")
		elif a.begins_with("--sortie="):
			_sortie = a.trim_prefix("--sortie=")
		elif a.begins_with("--code="):
			_code = a.trim_prefix("--code=")
		elif a == "--sans-noyau":
			LigneRemontee.noyau_desactive = true
	HeureJeu.regler(2026, 2, 15, 12, 0, 1.0, false)
	RemonteesDomaine.forcees = PackedStringArray([SIEGE, CABINE])
	_main = load("res://scenes/main.tscn").instantiate()
	get_root().add_child(_main)
	process_frame.connect(_tick)


func _ecrire(nom: String, contenu: String) -> void:
	# (écrit à côté puis renommé : le banc lisait parfois un fichier à moitié écrit — « Parse JSON failed »)
	var f := FileAccess.open(_sortie.path_join(nom + ".part"), FileAccess.WRITE)
	if f != null:
		f.store_string(contenu)
		f.close()
		DirAccess.rename_absolute(_sortie.path_join(nom + ".part"), _sortie.path_join(nom))


func _fin(ok: bool) -> void:
	_ecrire("%s.json" % _role, JSON.stringify({"ok": ok, "mesures": _mesures, "evts": _evts,
		"id": _rc.mon_id if _rc != null else -1}))
	print("REJOINDRE_JOUEUR %s fini (%d étapes mesurées) %s" % [_role, _mesures.size(), "; ".join(_evts)])
	if _rc != null:
		_rc.quitter()
	quit(0)


func _tick() -> void:
	_f += 1
	var dt: float = get_root().get_process_delta_time() if get_root() != null else 0.016
	_t_total += dt
	if _t_total > 900.0:
		_evts.append("délai total dépassé (phase %s, étape %d)" % [_phase, _etape])
		_fin(false)
		return
	var relief = _main.get("relief")
	if relief == null or not relief.pret or _f < 30:
		return
	if not _main.mode_skieur:
		_main.basculer_skieur()
		return
	var rd: RemonteesDomaine = _main.remontees
	if rd == null or not rd.pret:
		return
	var l1: LigneRemontee = rd._ligne_nommee(SIEGE)
	var l2: LigneRemontee = rd._ligne_nommee(CABINE)
	if l1 == null or l2 == null:
		_fin(false)
		return
	if not l1.pret or not l2.pret:
		return
	var sk: SkieurJoueur = _main.skieur
	match _phase:
		"charge":
			if not sk.chute.is_connected(_noter_chute):
				sk.chute.connect(_noter_chute)
			_rc = _main.reseau_client()
			_rc.url = _url
			_rc.nom = "Banc" + _role
			_rc.change.connect(func(st: String) -> void: print("REJOINDRE_JOUEUR %s statut : %s" % [_role, st]))
			if _role == "A":
				_main.aller_a_remontee(l1)
				_rc.creer()
			else:
				_rc.rejoindre(_code)
			_phase = "salon"
		"salon":
			if not _rc.connecte:
				return
			if _role == "A":
				_ecrire("code.txt", _rc.code)
			if _rc.pairs.is_empty():
				return
			_t = 0.0
			_phase = "jeu"
		"jeu":
			_t += dt
			if _role == "A":
				_jouer_a(sk, rd, l1, l2)
			else:
				_jouer_b(sk, rd)


func _noter_chute() -> void:
	_chutes += 1


## A : étape 0 sur la neige, 1 sur un siège de Grattalu, 2 dans une cabine de la Daille ; il passe à la suivante
## quand B a fini de mesurer la précédente (etape_N.txt).
func _jouer_a(sk: SkieurJoueur, rd: RemonteesDomaine, l1: LigneRemontee, l2: LigneRemontee) -> void:
	if _t > 400.0:
		_evts.append("A : délai de jeu dépassé (étape %d)" % _etape)
		_fin(false)
		return
	if FileAccess.file_exists(_sortie.path_join("etape_%d.txt" % _etape)):
		_etape += 1
		if _etape == 1:
			var i: int = _premier_en_ligne(l1)
			rd.a_bord = [l1, i, 0, true, false]
			sk.support = null
			sk.embarque = true
			if not sk.chausse:
				sk.basculer_ski(true)
			sk.asseoir(rd._cap(l1.vehicule(i)), true)
			_evts.append("A assis sur le siège %d de %s" % [i, SIEGE])
		elif _etape == 2:
			rd._muet = true
			rd.quitter()
			rd._muet = false
			sk.embarque = false
			_main.aller_a_remontee(l2)
			var j: int = _premier_en_ligne(l2)
			rd._asseoir_cabine(l2, j, 0, "ligne", false)
			rd.a_bord[3] = true
			_evts.append("A assis dans la cabine %d de %s" % [j, CABINE])
		else:
			_fin(true)
			return
		print("REJOINDRE_JOUEUR A étape %d" % _etape)
	elif _etape > 0 and rd.a_bord.is_empty():
		_evts.append("A descendu trop tôt (étape %d)" % _etape)
		_fin(false)


static func _premier_en_ligne(lg: LigneRemontee) -> int:
	var best: int = -1
	var smin: float = INF
	for i in range(lg._vehicules.size()):
		var s: float = fposmod(float(lg._vehicules[i][1]), lg.longueur_boucle)
		if lg.zone_vehicule(i) == "ligne" and s < smin and s > 20.0:
			smin = s
			best = i
	return best


## B : à chaque étape, attend que A y soit (son état publié : sur la neige, puis sur la ligne voulue), le rejoint, se
## pose 1,5 s puis mesure 8 s.
func _jouer_b(sk: SkieurJoueur, rd: RemonteesDomaine) -> void:
	if _t > 600.0:
		_evts.append("B : délai de jeu dépassé (étape %d)" % _etape)
		_fin(false)
		return
	if _id_a < 0:
		for id in _rc.pairs:
			_id_a = int(id)
	var sn: Array = _rc.pairs[_id_a]["snaps"] if _rc.pairs.has(_id_a) else []
	if sn.is_empty():
		return
	var der: Dictionary = sn[sn.size() - 1]
	var attendu: String = ["", SIEGE, CABINE][_etape]
	if _cur.is_empty():
		# (A à sa place depuis 3 s : son véhicule est calé chez nous)
		if String(der.get("l", "")) != attendu:
			_t = 0.0
			return
		if _t < 3.0 or (_etape == 0 and _t < 6.0):
			return
		var m: String = Rejoindre.rejoindre(_main, _rc, _id_a)
		_chutes = 0
		_cur = {"etape": ["piste", "siege", "cabine"][_etape], "msg": m, "t0": _t, "d": [], "meme": 0, "n": 0,
			"sol": 0, "chausse": 0, "lat": []}
		print("REJOINDRE_JOUEUR B étape %d : %s" % [_etape, m])
		return
	var dtc: float = _t - float(_cur["t0"])
	if dtc < POSE_S:
		return
	var e: Dictionary = _rc.pairs[_id_a]["rendu"]
	if not e.is_empty():
		var pa: Vector3 = e["p"]
		var p: Vector3 = sk.global_position
		_cur["n"] = int(_cur["n"]) + 1
		(_cur["d"] as Array).append(p.distance_to(pa))
		if _etape == 0:
			var rel: ReliefBuilder = _main.get("relief")
			if absf(p.y - rel.hauteur_sol(p.x, p.z)) < 0.6:
				_cur["sol"] = int(_cur["sol"]) + 1
			if sk.chausse:
				_cur["chausse"] = int(_cur["chausse"]) + 1
			(_cur["lat"] as Array).append(absf(wrapf(sk._visuel.global_rotation.y - float(_rc.pairs[_id_a]["snaps"].back()["cap"]), -PI, PI)))
		else:
			var lg: LigneRemontee = rd._ligne_nommee(attendu)
			if rd.a_bord.size() >= 2 and rd.a_bord[0] == lg:
				for c in rd.compagnons.call(lg):
					if int(c[3]) == _id_a and int(c[0]) == int(rd.a_bord[1]):
						_cur["meme"] = int(_cur["meme"]) + 1
	if dtc > POSE_S + MESURE_S:
		_cur["chutes"] = _chutes
		_cur["bord_fin"] = not rd.a_bord.is_empty()
		_cur.erase("t0")
		_mesures.append(_cur)
		_cur = {}
		_ecrire("etape_%d.txt" % _etape, "fini")
		_etape += 1
		_t = 0.0
		if _etape > 2:
			_fin(true)
