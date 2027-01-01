## Deux, puis trois joueurs qui commandent en même temps (01/01/2027 : « des fois ça bug ou un ne peut pas commander ») :
## main sur une remontée, heure, météo, dameuse prise à deux. Clients sans relais ; messages remis à la main, avec un
## retard de RETARD_S et, pour la dernière passe, un message perdu sur cinq.
##   godot --headless --path . -s bench_conflits_reseau_3d.gd
extends SceneTree

const RETARD_S: float = 0.15

var _ok: bool = true
var _clients: Array = []
var _file: Array = []                    # [instant, destinataire, message]
var _pertes: int = 0
var _n_env: int = 0


class Essai extends ReseauClient:
	var banc: SceneTree = null
	func _envoyer_txt(txt: String, _prio: bool) -> void:
		banc.poster(mon_id, txt)
	# (sans relais, pas de connexion ouverte : l'original ne publierait rien)
	func _publier_pilotes() -> void:
		var d: Array = []
		for n in pilotes:
			d.append([n, int(pilotes[n])])
		_envoyer_txt(JSON.stringify({"t": "pilotes", "d": d}), true)


func poster(de: int, txt: String) -> void:
	var d: Dictionary = JSON.parse_string(txt)
	d["id"] = de
	_n_env += 1
	if _pertes > 0 and _n_env % _pertes == 0:
		return
	for c in _clients:
		if c.mon_id != de:
			_file.append([ReseauClient.temps_local() + RETARD_S, c, d.duplicate(true)])


func _livrer() -> void:
	var t: float = ReseauClient.temps_local()
	var reste: Array = []
	for m in _file:
		if float(m[0]) > t:
			reste.append(m)
			continue
		var c: Essai = m[1]
		var d: Dictionary = m[2]
		match String(d["t"]):
			"cmd":
				if c.hote_id == c.mon_id and int(d["a"]) == 0:
					c._arbitrer(String(d["l"]), int(d["id"]))
			"pilotes":
				if int(d["id"]) == c.hote_id:
					c._recevoir_pilotes(d["d"])
	_file = reste


func _passer(s: float) -> void:
	var fin: float = ReseauClient.temps_local() + s
	while ReseauClient.temps_local() < fin:
		_livrer()
		OS.delay_msec(10)


func _verif(label: String, cond: bool, detail: String = "") -> void:
	print("%s %s%s" % ["[OK]  " if cond else "[ECHEC]", label, (" — " + detail) if detail != "" else ""])
	_ok = _ok and cond


func _pilotes_de(n: String) -> Array:
	return _clients.map(func(c: Essai) -> int: return c.pilote_de(n))


func _initialize() -> void:
	for id in [1, 2, 3]:
		var c := Essai.new()
		c.banc = self
		c.mon_id = id
		c.hote_id = 1
		c.connecte = true
		_clients.append(c)
	for c in _clients:
		for d in _clients:
			if c != d:
				c.pairs[d.mon_id] = {"nom": "J%d" % d.mon_id, "snaps": []}
	# --- la main : au dernier geste, et la même chez tous
	_clients[1]._demander("tsd_essai")
	_passer(0.5)
	_verif("remontée : l'invité qui commande a la main partout", _pilotes_de("tsd_essai") == [2, 2, 2], str(_pilotes_de("tsd_essai")))
	_clients[2]._demander("tsd_essai")
	_passer(0.5)
	_verif("remontée : un autre invité commande juste après, il a la main", _pilotes_de("tsd_essai") == [3, 3, 3], str(_pilotes_de("tsd_essai")))
	_clients[0]._demander("tsd_essai")
	_passer(0.5)
	_verif("remontée : l'hôte commande à son tour", _pilotes_de("tsd_essai") == [1, 1, 1], str(_pilotes_de("tsd_essai")))
	_clients[1]._demander("tsd_essai")
	_clients[2]._demander("tsd_essai")
	_passer(0.6)
	var p: Array = _pilotes_de("tsd_essai")
	_verif("remontée : deux gestes ensemble, un seul pilote, le même chez tous", p[0] == p[1] and p[1] == p[2] and p[0] != 1, str(p))
	# --- un geste reste protégé quand arrive la réponse à un autre
	_clients[1]._demander("tph_essai")
	_clients[1]._recevoir_pilotes([["autre_ligne", 3]])
	_verif("geste protégé jusqu'à SA réponse", _clients[1]._prise.has("tph_essai"))
	_passer(0.6)
	_verif("puis la main arrive et la protection tombe", _clients[1].pilote_de("tph_essai") == 2 and not _clients[1]._prise.has("tph_essai"))
	# --- funiculaire : la main renouvelée sans geste ne la prend à personne, un geste si
	_clients[1]._demander(ReseauClient.PN)
	_passer(0.5)
	_clients[2]._demander(ReseauClient.PN)
	_passer(0.5)
	_verif("funiculaire : sans geste, la main reste au premier", _pilotes_de(ReseauClient.PN) == [2, 2, 2], str(_pilotes_de(ReseauClient.PN)))
	_clients[2].demander_pn()
	_passer(0.5)
	_verif("funiculaire : un geste au pupitre la prend", _pilotes_de(ReseauClient.PN) == [3, 3, 3], str(_pilotes_de(ReseauClient.PN)))
	# --- pertes : un message sur cinq n'arrive pas ; le geste répété finit par passer partout
	_pertes = 5
	for k in 4:
		_clients[1 + k % 2]._demander("tk_essai")
		_passer(0.4)
	_pertes = 0
	_clients[0]._publier_pilotes()
	_passer(0.3)
	p = _pilotes_de("tk_essai")
	_verif("avec pertes : tous d'accord à la fin", p[0] == p[1] and p[1] == p[2], str(p))
	_monde()
	_dameuse()
	print("BANC_CONFLITS_RESEAU %s" % ("OK" if _ok else "ECHEC"))
	for c in _clients:
		c.free()
	quit(0 if _ok else 1)


## Un seul programme, une seule heure de jeu : chaque client garde son rang, l'heure et la météo sont remises à la main à
## ce que ce joueur a chez lui avant de le faire agir.
func _monde() -> void:
	var a: Essai = _clients[0]
	var b: Essai = _clients[1]
	Meteo.mode = "reelle"
	HeureJeu.caler(1771149600.0, 1.0)
	a._suivre_monde()
	b._suivre_monde()
	_verif("heure et météo : rien à publier sans réglage", a._monde_seq == 0 and b._monde_seq == 0 and b._monde_attente < 0.0)
	# l'invité règle la météo et l'heure
	var mode2: String = String(Meteo.MODES[2])
	Meteo.prendre(mode2)
	HeureJeu.caler(1771149600.0 + 7200.0, 1.0)
	b._suivre_monde()
	_verif("l'invité règle : son réglage part", b._monde_seq == 1 and b._monde_attente >= 0.0)
	var x: Array = b._monde_local()
	# l'hôte, encore à l'ancienne heure, publie : l'invité ne se laisse pas écraser
	Meteo.prendre("reelle")
	HeureJeu.caler(1771149600.0, 1.0)
	a._monde_ref = []
	a._suivre_monde()
	var vieux: Array = a._monde_local()
	Meteo.prendre(mode2)
	HeureJeu.caler(1771149600.0 + 7200.0, 1.0)
	b._arbitrer_monde(1, 0, vieux, 0.1)
	_verif("l'ancien état de l'hôte n'efface pas le réglage de l'invité", Meteo.mode == mode2 and absf(HeureJeu.unix_utc() - 1771156800.0) < 3.0)
	# l'hôte le reçoit et le reprend
	Meteo.prendre("reelle")
	HeureJeu.caler(1771149600.0, 1.0)
	a._arbitrer_monde(2, 1, x, 0.1)
	a._suivre_monde()
	_verif("l'hôte le reprend, sans le compter comme un réglage à lui", Meteo.mode == mode2 and absf(HeureJeu.unix_utc() - 1771156800.0) < 3.0 and a._monde_seq == 1, "rang %d" % a._monde_seq)
	b._arbitrer_monde(1, 1, a._monde_local(), 0.1)
	_verif("l'invité sait qu'il est repris", b._monde_attente < 0.0)
	# hôte d'une version d'avant (rang 0 toujours) : on lui rend la main après l'attente
	Meteo.prendre("reelle")
	b._suivre_monde()
	b._monde_attente -= ReseauClient.ATTENTE_MONDE + 0.1
	b._suivre_monde()
	b._arbitrer_monde(1, 0, x, 0.1)
	_verif("hôte d'une version d'avant : son réglage revient", Meteo.mode == mode2)


## Dameuses garées côte à côte : quelqu'un conduit l'une, on peut prendre l'autre.
func _dameuse() -> void:
	var sc := GDScript.new()
	sc.source_code = "extends DameusePilote\nfunc _pilotes_distants() -> Dictionary:\n\treturn {2: [\"J2\", [0.0, 0.0, 0.0, 0.0, 1.0, 1.0, 1, -1, 1]]}\n"
	sc.reload()
	var dp: Node = sc.new()
	_verif("dameuse déjà conduite : refusée", dp.pilote_distant_pres(Vector3(0.5, 0.0, 0.5)) == "J2")
	_verif("dameuse garée à côté (5 m) : libre", dp.pilote_distant_pres(Vector3(5.0, 0.0, 0.0)) == "")
	dp.free()
