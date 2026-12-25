## Remontées en plusieurs VERSIONS (l'ancienne et celle qui l'a remplacée, au même endroit) : une seule est posée, au
## choix du joueur. Compléments de la station : `cables.<clé>.version` = {"groupe", "nom", "defaut"} — les remontées du
## même groupe s'excluent. Choix gardé dans user://versions.cfg, ou --version=<clé> en ligne de commande ; il compte au
## chargement de la station (relief, couloirs et câbles suivent la version posée), d'où le bouton RELANCER.
class_name VersionsRemontees
extends RefCounted

const FICHIER: String = "user://versions.cfg"

## groupe → [{"cle", "nom", "defaut"}, …], dans l'ordre du paquet.
static var groupes: Dictionary = {}
## groupe → clé posée dans cette partie.
static var posees: Dictionary = {}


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
		(groupes[g] as Array).append({"cle": cle, "nom": v["nom"], "defaut": v["defaut"]})
	for g in groupes.keys():
		if (groupes[g] as Array).size() < 2:
			groupes.erase(g)           # (une seule version dans le paquet : rien à choisir, elle est posée)
	var imposees: Array = []
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--version="):
			imposees.append(a.trim_prefix("--version="))
	for g in groupes:
		var choix: String = choisie(g)
		for e in groupes[g]:
			if String(e["cle"]) in imposees:
				choix = String(e["cle"])
		posees[g] = choix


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
	var gardee: String = String(c.get_value("versions", groupe, "")) if c.load(FICHIER) == OK else ""
	for e in liste:
		if String(e["cle"]) == gardee:
			return gardee
	return defaut


static func choisir(groupe: String, cle: String) -> void:
	var c: ConfigFile = ConfigFile.new()
	c.load(FICHIER)                    # (autres groupes gardés)
	c.set_value("versions", groupe, cle)
	c.save(FICHIER)


## Vrai si la remontée `cle` est une version que le joueur n'a pas choisie : la porte ne la pose pas.
static func ecartee(cle: String) -> bool:
	for g in groupes:
		if String(posees[g]) == cle:
			continue
		for e in groupes[g]:
			if String(e["cle"]) == cle:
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
	OS.set_restart_on_exit(true, moteur)
	arbre.quit()
