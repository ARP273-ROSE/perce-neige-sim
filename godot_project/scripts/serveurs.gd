class_name Serveurs
## Adresses des serveurs que le jeu peut joindre : aucune n'est écrite dans le code. Elles viennent d'un fichier de
## réglages posé à côté du jeu par celui qui le distribue :
##
##   [serveurs]
##   relais="wss://exemple.org/reseau"            ; jeu à plusieurs
##   collecte="https://exemple.org/collecte"      ; envoi des relevés de fluidité
##
## Cherché dans cet ordre : `--serveurs=CHEMIN`, `serveurs.cfg` à côté de l'exécutable, `user://serveurs.cfg`.
## Fichier absent ou adresse refusée : la fonction correspondante est simplement coupée (pas de relais proposé, les
## relevés restent sur la machine). Seules les liaisons chiffrées sont admises (wss://, https://), sauf vers la
## machine elle-même (bancs).

const NOMS: Array = ["relais", "collecte"]
const LONGUEUR_MAX: int = 300

static var _lu: bool = false
static var _adresses: Dictionary = {}
static var source: String = ""           # fichier retenu ("" : aucun)


static func adresse(nom: String) -> String:
	if not _lu:
		_lire()
	return String(_adresses.get(nom, ""))


## Une adresse admise ? Chiffrée (ou locale), sans espace ni caractère de commande, de longueur bornée.
static func admise(u: String) -> bool:
	if u.is_empty() or u.length() > LONGUEUR_MAX:
		return false
	for i in range(u.length()):
		var c: int = u.unicode_at(i)
		if c <= 0x20 or c == 0x7F or c == 0x22 or c == 0x27 or c == 0x3C or c == 0x3E or c == 0x5C:
			return false
	if u.begins_with("wss://") or u.begins_with("https://"):
		return u.length() > 9 and u.find("@") < 0        # (pas d'identifiants dans l'adresse)
	for p in ["ws://127.0.0.1", "ws://localhost", "http://127.0.0.1", "http://localhost"]:
		if u == p or u.begins_with(p + ":") or u.begins_with(p + "/"):
			return true
	return false


static func _lire() -> void:
	_lu = true
	_adresses = {}
	source = ""
	var candidats: Array = []
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--serveurs="):
			candidats.append(a.trim_prefix("--serveurs="))
	candidats.append(OS.get_executable_path().get_base_dir().path_join("serveurs.cfg"))
	candidats.append("user://serveurs.cfg")
	for chemin in candidats:
		if not FileAccess.file_exists(chemin):
			continue
		var f: FileAccess = FileAccess.open(chemin, FileAccess.READ)
		if f == null or f.get_length() > 4096:
			printerr("[Serveurs] %s : illisible ou trop gros, ignoré" % String(chemin).get_file())
			continue
		var cfg := ConfigFile.new()
		if cfg.parse(f.get_as_text()) != OK:
			printerr("[Serveurs] %s : mal formé, ignoré" % String(chemin).get_file())
			continue
		source = chemin
		for nom in NOMS:
			var v: Variant = cfg.get_value("serveurs", nom, "")
			if v is String and v != "":
				if admise(v):
					_adresses[nom] = v
				else:
					printerr("[Serveurs] adresse « %s » refusée (liaison chiffrée exigée)" % nom)
		return


## Bancs : relire (après changement de fichier ou d'options).
static func oublier() -> void:
	_lu = false
