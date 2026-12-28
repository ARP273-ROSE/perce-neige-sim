## Remontées en plusieurs VERSIONS (l'ancienne et celle qui l'a remplacée, au même endroit) : une seule est posée, au
## choix du joueur. Compléments de la station : `cables.<clé>.version` = {"groupe", "nom", "defaut"} — les remontées du
## même groupe s'excluent. « nom_en » : le nom en anglais ; « sans » (et « sans_en ») : une remontée seule dans son groupe,
## que l'on peut poser ou non, « sans » étant le nom du choix qui ne la pose pas (téléski disparu des Pradets).
## Choix gardé dans user://versions.cfg (sur la page web, aussi dans le stockage local du navigateur, écrit aussitôt), ou
## --version=<clé> en ligne de commande ; il compte au chargement de la station (relief, couloirs et câbles suivent la
## version posée), d'où le bouton RELANCER. À plusieurs, chacun charge sa version : l'invité dont la version diffère de
## celle de l'hôte est prévenu (ReseauClient, `code` et `ecart`).
class_name VersionsRemontees
extends RefCounted

const FICHIER: String = "user://versions.cfg"
## Code de sortie qui demande au lanceur de relancer la même station (cimes_lanceur/fenetre.py, CODE_RELANCE).
const CODE_RELANCE: int = 87

## groupe → [{"cle", "nom", "defaut"}, …], dans l'ordre du paquet.
static var groupes: Dictionary = {}
## groupe → clé posée dans cette partie.
static var posees: Dictionary = {}
## Choix imposés le temps d'une déduction (page web : chaque version y est cuite d'avance, cuire_web.gd).
static var forcees: Dictionary = {}


static func _en() -> bool:
	return "--langue=en" in OS.get_cmdline_user_args()


## Nom affiché d'un choix, dans la langue du jeu.
static func nom_de(e: Dictionary) -> String:
	return String(e["nom_en"]) if _en() and String(e.get("nom_en", "")) != "" else String(e["nom"])


## Prépare les choix d'une station : `cables` déjà contrôlés par la porte, `presentes` = clés des lignes du paquet.
static func preparer(cables: Dictionary, presentes: Array) -> void:
	groupes = {}
	posees = {}
	for cle in presentes:
		var v: Dictionary = (cables.get(cle, {}) as Dictionary).get("version", {})
		if v.is_empty():
			continue
		var g: String = v["groupe"]
		if not groupes.has(g):
			groupes[g] = []
		(groupes[g] as Array).append({"cle": cle, "nom": v["nom"], "nom_en": v.get("nom_en", ""), "defaut": v["defaut"]})
		if v.has("sans"):
			(groupes[g] as Array).append({"cle": "", "nom": v["sans"], "nom_en": v.get("sans_en", ""), "defaut": not bool(v["defaut"])})
	for g in groupes.keys():
		if (groupes[g] as Array).size() < 2:
			groupes.erase(g)           # (une seule version dans le paquet : rien à choisir, elle est posée)
	poser_choix()


## Fixe la version posée de chaque groupe pour cette partie.
static func poser_choix() -> void:
	posees = {}
	var imposees: Array = []
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--version="):
			imposees.append(a.trim_prefix("--version="))
	for g in groupes:
		var choix: String = choisie(g)
		for e in groupes[g]:
			if String(e["cle"]) in imposees:
				choix = String(e["cle"])
		posees[g] = forcees.get(g, choix)


## Clé choisie pour les prochains chargements (la version par défaut sans choix, ou si le choix n'existe plus).
static func choisie(groupe: String) -> String:
	var liste: Array = groupes.get(groupe, [])
	if liste.is_empty():
		return ""
	var defaut: String = String(liste[0]["cle"])
	for e in liste:
		if bool(e["defaut"]):
			defaut = String(e["cle"])
	# (essais sans écran et cuisson des pages web : toujours la version par défaut, sauf --version=)
	if DisplayServer.get_name() == "headless":
		return defaut
	var c: ConfigFile = ConfigFile.new()
	var gardee: String = String(c.get_value("versions", groupe, "?")) if c.load(FICHIER) == OK else "?"
	if OS.has_feature("web"):
		# (écrit sans attendre par le navigateur, alors que user:// n'y est recopié qu'un peu plus tard)
		var lu: Variant = JavaScriptBridge.eval("(function(){try{return localStorage.getItem(%s)}catch(e){return null}})()" % _cle_web(groupe))
		if lu is String:
			gardee = lu
	for e in liste:
		if String(e["cle"]) == gardee:
			return gardee
	return defaut


static func choisir(groupe: String, cle: String) -> void:
	var c: ConfigFile = ConfigFile.new()
	c.load(FICHIER)                    # (autres groupes gardés)
	c.set_value("versions", groupe, cle)
	c.save(FICHIER)
	if OS.has_feature("web"):
		JavaScriptBridge.eval("try{localStorage.setItem(%s,%s)}catch(e){}" % [_cle_web(groupe), JSON.stringify(cle)])
		JavaScriptBridge.force_fs_sync()


static func _cle_web(groupe: String) -> String:
	return JSON.stringify("cimes.version." + DonneesStation.id_station + "." + groupe)


## Les choix possibles tous ensemble, le défaut compris : [{groupe: clé}, …] (page web ; 16 au plus).
static func combinaisons() -> Array:
	var out: Array = [{}]
	for g in groupes:
		var suite: Array = []
		for d in out:
			for e in groupes[g]:
				var n: Dictionary = (d as Dictionary).duplicate()
				n[g] = String(e["cle"])
				suite.append(n)
		out = suite
		if out.size() > 16:
			return []
	return out


## Nom d'une combinaison, le même quel que soit l'ordre des groupes.
static func signature(d: Dictionary) -> String:
	var cles: Array = d.keys()
	cles.sort()
	var out: PackedStringArray = PackedStringArray()
	for g in cles:
		out.append("%s=%s" % [g, d[g]])
	return ";".join(out)


## Versions posées en un seul nombre, pour le salon (rang de chaque choix, groupes par ordre alphabétique, base 8).
static func code() -> float:
	var cles: Array = groupes.keys()
	cles.sort()
	var n: int = 0
	for g in cles.slice(0, 16):
		n = n * 8 + _rang(g)
	return float(n)


static func _rang(g: String) -> int:
	for k in range((groupes[g] as Array).size()):
		if String(groupes[g][k]["cle"]) == String(posees.get(g, "")):
			return mini(k, 7)
	return 7


## Noms des versions de l'hôte qui diffèrent des nôtres ; vide si tout est pareil.
static func ecart(code_hote: float) -> PackedStringArray:
	var out: PackedStringArray = PackedStringArray()
	var cles: Array = groupes.keys()
	cles.sort()
	cles = cles.slice(0, 16)
	cles.reverse()
	var n: int = int(code_hote)
	for g in cles:
		var k: int = n % 8
		n = n / 8
		if k != _rang(g) and k < (groupes[g] as Array).size():
			out.append(nom_de(groupes[g][k]))
	return out


## Vrai si la remontée `cle` est une version que le joueur n'a pas choisie : la porte ne la pose pas.
static func ecartee(cle: String) -> bool:
	for g in groupes:
		if String(posees[g]) == cle:
			continue
		for e in groupes[g]:
			if cle != "" and String(e["cle"]) == cle:
				return true
	return false


## Un choix fait depuis le chargement attend-il une relance ?
static func a_relancer() -> bool:
	for g in groupes:
		if choisie(g) != String(posees[g]):
			return true
	return false


## Relance le jeu avec les mêmes arguments (le choix enregistré prime sur un ancien --version=).
static func relancer(arbre: SceneTree) -> void:
	if OS.has_feature("web"):
		JavaScriptBridge.eval("location.reload()")
		return
	# (lancé par le lanceur : c'est lui qui relance la même station, il garde la main sur le jeu)
	if OS.get_environment("CIMES_RELANCE") == "1":
		print("CIMES_RELANCE")       # (au journal aussi : un plantage à la fermeture ferait perdre le code)
		arbre.quit(CODE_RELANCE)
		return
	OS.set_restart_on_exit(true, arguments_relance())
	arbre.quit()


## Arguments d'une relance hors du lanceur : ceux de cette partie (la station avec), sans l'ancien --version=.
static func arguments_relance() -> PackedStringArray:
	var moteur: PackedStringArray = PackedStringArray()
	for a in OS.get_cmdline_args():
		if not a.begins_with("--version=") and not a in OS.get_cmdline_user_args():
			moteur.append(a)
	var jeu: PackedStringArray = PackedStringArray()
	for a in OS.get_cmdline_user_args():
		if not a.begins_with("--version="):
			jeu.append(a)
	if not jeu.is_empty():
		moteur.append("--")
		moteur.append_array(jeu)
	# (le moteur ne rend pas les réglages qu'il a consommés : plein écran, dossier du projet en développement)
	if DisplayServer.window_get_mode() in [DisplayServer.WINDOW_MODE_FULLSCREEN, DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN] \
			and not "--fullscreen" in moteur:
		moteur.insert(0, "--fullscreen")
	if not OS.has_feature("template") and not "--path" in moteur:
		moteur.insert(0, ProjectSettings.globalize_path("res://"))
		moteur.insert(0, "--path")
	return moteur
