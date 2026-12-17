## Banc REJOINDRE (demande d'utilisateur du 16/12/2026 : « une touche qui place le joueur à côté d'un autre joueur du
## salon, où qu'il soit ») : relais local et deux jeux sans écran (reseau_banc_rejoindre.gd), A avec le module C++
## (hôte), B en GDScript seul comme la PWA. B rejoint A sur la neige, puis sur un siège de Grattalu, puis dans une
## cabine de la Daille ; à chaque fois : distance à A, même véhicule, aucune chute.
##   godot --headless --fixed-fps 60 --path moteur -s bench_reseau_rejoindre_3d.gd
extends SceneTree

const COTE_MIN: float = 1.5               # m : sur la neige, à côté (2,5 m visés)
const COTE_MAX: float = 3.6
const BORD_MAX: float = 2.5               # m : siège ou cabine, place voisine

var _port: int = 0
var _dos: String = ""
var _pids: Array = []
var _t0: int = 0
var _etape: int = 0
var _url: String = ""
var _tube: FileAccess = null


func _initialize() -> void:
	_port = 19900 + (Time.get_ticks_usec() % 300)
	var relais: String = ProjectSettings.globalize_path("res://").path_join("../reseau/relais/relais.py").simplify_path()
	_url = "ws://127.0.0.1:%d" % _port
	# (dossier d'échange et Python pris où ils sont : « /tmp » et « python3 » n'existent pas sous Windows — le banc lancé
	# sur la file du PC n'allait jamais plus loin que le lancement de A, 17/12/2026)
	_dos = OS.get_temp_dir().path_join("reseau_rejoindre_%d" % _port)
	DirAccess.make_dir_recursive_absolute(_dos)
	var py: String = _python() if FileAccess.file_exists(relais) else ""
	if py == "":
		# (pas de relais local — la file du PC ne recopie que moteur/ : seulement sur demande explicite
		# (-- --relais-public), le relais réglé du jeu, dans un salon à part ; son adresse n'est pas écrite)
		if not "--relais-public" in OS.get_cmdline_user_args():
			_fin(false, ["pas de relais local (%s, Python + websockets) ; -- --relais-public pour le relais réglé" % relais])
			return
		_url = Serveurs.adresse("relais")
		if _url == "":
			_fin(false, ["--relais-public : aucun relais réglé (serveurs.cfg)"])
			return
		_pids.append(-1)
		print("RESEAU relais réglé du jeu (--relais-public), dossier %s" % _dos)
	else:
		# (sortie du relais lue par un tube : sous Windows elle n'arrive pas dans celle du banc)
		var rel: Dictionary = OS.execute_with_pipe(py, ["-u", relais, "--hote", "127.0.0.1", "--port", str(_port)], false)
		_tube = rel.get("stdio")
		_pids.append(int(rel.get("pid", -1)))
		print("RESEAU relais pid %d port %d, dossier %s" % [_pids[0], _port, _dos])
	_t0 = Time.get_ticks_msec()
	process_frame.connect(_tick)


static func _python() -> String:
	for exe in ["python3", "python", "py"]:
		var sortie: Array = []
		var r: int = OS.execute(exe, ["-c", "import websockets, sys; print(sys.version)"], sortie, true)
		print("RESEAU essai de %s : code %d %s" % [exe, r, " ".join(sortie).strip_edges().left(200)])
		if r == 0:
			return exe
	return ""


func _lancer(role: String, extra: Array) -> void:
	# (journal de chaque joueur dans le dossier d'échange : sous Windows leur sortie n'arrive pas dans celle du banc)
	var a: Array = ["--headless", "--log-file", _dos.path_join(role + ".log"), "--path",
		ProjectSettings.globalize_path("res://"), "-s", "reseau_banc_rejoindre.gd", "--", "--role=" + role, "--url=" + _url, "--sortie=" + _dos]
	a.append_array(extra)
	var pid: int = OS.create_process(OS.get_executable_path(), a)
	_pids.append(pid)
	print("RESEAU joueur %s pid %d" % [role, pid])


func _lire(nom: String) -> Variant:
	var p: String = _dos.path_join(nom)
	return JSON.parse_string(FileAccess.get_file_as_string(p)) if FileAccess.file_exists(p) else null


func _fin(ok: bool, lignes: Array) -> void:
	for pid in _pids:
		if pid > 0:
			OS.kill(pid)
	if not ok:
		for role in ["A", "B"]:
			var j: String = _dos.path_join(role + ".log")
			if FileAccess.file_exists(j):
				for l in FileAccess.get_file_as_string(j).split("\n"):
					if l.begins_with("REJOINDRE") or l.begins_with("RESEAU") or "SCRIPT ERROR" in l:
						print("JOURNAL %s | %s" % [role, l])
	for l in lignes:
		print("RESEAU " + l)
	print(("BANC OK " if ok else "BANC ECHEC ") + "rejoindre en réseau : " + " ; ".join(lignes))
	quit(0 if ok else 1)


static func _med(v: Array) -> float:
	if v.is_empty():
		return INF
	var w: Array = v.duplicate()
	w.sort()
	return float(w[w.size() / 2])


func _tick() -> void:
	if _tube != null and _tube.is_open():
		var l: String = _tube.get_line()
		while l != "":
			print("RELAIS | " + l)
			l = _tube.get_line()
	var t: float = float(Time.get_ticks_msec() - _t0) / 1000.0
	if t > 1500.0:
		_fin(false, ["délai dépassé (étape %d)" % _etape])
		return
	match _etape:
		0:
			if t > 1.5:
				_lancer("A", [])
				_etape = 1
		1:
			var c: String = FileAccess.get_file_as_string(_dos.path_join("code.txt")) \
				if FileAccess.file_exists(_dos.path_join("code.txt")) else ""
			if c.length() == 8:
				_lancer("B", ["--code=" + c, "--sans-noyau"])
				_etape = 2
		2:
			var a: Variant = _lire("A.json")
			var b: Variant = _lire("B.json")
			if a == null or b == null:
				return
			_comparer(a, b)


func _comparer(a: Dictionary, b: Dictionary) -> void:
	var ok: bool = bool(a["ok"]) and bool(b["ok"]) and (b["mesures"] as Array).size() == 3
	var lignes: Array = []
	for m in b["mesures"]:
		var d: Array = m["d"]
		var n: int = int(m["n"])
		var dmax: float = 0.0
		for x in d:
			dmax = maxf(dmax, float(x))
		var ok_m: bool = n > 0 and int(m["chutes"]) == 0
		var txt: String = "%s (« %s ») : %d relevés, distance à A médiane %.2f m, max %.2f m, chutes %d" \
			% [m["etape"], m["msg"], n, _med(d), dmax, int(m["chutes"])]
		if String(m["etape"]) == "piste":
			ok_m = ok_m and _med(d) >= COTE_MIN and dmax <= COTE_MAX and int(m["sol"]) == n and int(m["chausse"]) == n \
				and _med(m["lat"]) < 0.05
			txt += ", au sol %d/%d, chaussé %d/%d, écart de cap médian %.2f rad" % [int(m["sol"]), n, int(m["chausse"]), n,
				_med(m["lat"])]
		else:
			ok_m = ok_m and dmax <= BORD_MAX and int(m["meme"]) == n and bool(m["bord_fin"])
			txt += ", même véhicule %d/%d, encore à bord : %s" % [int(m["meme"]), n, "oui" if bool(m["bord_fin"]) else "NON"]
		lignes.append(txt + ("" if ok_m else " — FAUX"))
		ok = ok and ok_m
	lignes.append("A : " + ", ".join(a["evts"]))
	_fin(ok, lignes)
