## Remontées en plusieurs VERSIONS (l'ancienne et celle qui l'a remplacée, au même endroit) : une seule est posée. Un seul
## réglage pour toute la station, « anciennes » ou « actuelles » (31/12/2026). Compléments de la station :
## `cables.<clé>.version` = {"groupe", "nom", "defaut"} — les remontées du même groupe s'excluent. « nom_en » : le nom en
## anglais ; « sans » : remontée supprimée sans remplaçante, présente aux deux époques.
## Choix gardé dans user://versions.cfg (sur la page web, aussi dans le stockage local du navigateur, écrit aussitôt), ou
## --version=<clé> en ligne de commande ; il compte au chargement de la station (relief, couloirs et câbles suivent la
## version posée), d'où la relance. À plusieurs, chacun charge sa version : l'invité dont la version diffère de celle de
## l'hôte est prévenu (ReseauClient, `code` et `ecart`).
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
## Station dont on lit et écrit le choix, donnée par la porte AVANT la déduction des lignes (31/12/2026 : elle n'était
## connue qu'après, et le jeu sur PC posait toujours les remontées actuelles).
static var station: String = ""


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
		# (remontée supprimée sans remplaçante, « sans » : posée aux deux époques, elle n'est donc pas un choix ; 31/12/2026)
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


## Clé d'un groupe à une époque : la version par défaut (« actuelle »), ou la première autre (« ancienne »).
static func _cle_epoque(groupe: String, ancienne: bool) -> String:
	var liste: Array = groupes.get(groupe, [])
	for e in liste:
		if bool(e["defaut"]) != ancienne:
			return String(e["cle"])
	return "" if liste.is_empty() else String(liste[0]["cle"])


## Époque gardée pour les prochains chargements : un seul réglage pour toutes les remontées de la station (demande du
## 31/12/2026 : « un réglage vieux, un réglage actuel »).
static func anciennes() -> bool:
	# (essais sans écran et cuisson des pages web : toujours la version par défaut, sauf --version=)
	if groupes.is_empty() or DisplayServer.get_name() == "headless":
		return false
	if OS.has_feature("web"):
		# (écrit sans attendre par le navigateur, alors que user:// n'y est recopié qu'un peu plus tard)
		var lu: Variant = JavaScriptBridge.eval("(function(){try{return localStorage.getItem(%s)}catch(e){return null}})()" % _cle_web())
		if lu is String:
			return lu == "ancienne"
	var c: ConfigFile = ConfigFile.new()
	if c.load(FICHIER) != OK:
		return false
	if c.has_section_key("epoque", _station()):
		return String(c.get_value("epoque", _station(), "")) == "ancienne"
	# (choix d'avant la 0.2.40, un par remontée : une seule ancienne choisie suffit)
	for g in groupes:
		var gardee: String = String(c.get_value("versions", g, ""))
		for e in groupes[g]:
			if String(e["cle"]) == gardee and not bool(e["defaut"]):
				return true
	return false


static func _station() -> String:
	return station if station != "" else DonneesStation.id_station


## Clé choisie pour les prochains chargements.
static func choisie(groupe: String) -> String:
	return _cle_epoque(groupe, anciennes())


static func choisir_epoque(ancienne: bool) -> void:
	var mot: String = "ancienne" if ancienne else "actuelle"
	var c: ConfigFile = ConfigFile.new()
	c.load(FICHIER)                    # (autres stations gardées)
	c.set_value("epoque", _station(), mot)
	c.save(FICHIER)
	if OS.has_feature("web"):
		JavaScriptBridge.eval("try{localStorage.setItem(%s,%s)}catch(e){}" % [_cle_web(), JSON.stringify(mot)])
		JavaScriptBridge.force_fs_sync()


static func _cle_web() -> String:
	return JSON.stringify("cimes.epoque." + _station())


## Vrai si toutes les remontées de cette partie sont celles de l'époque demandée.
static func posee_partout(ancienne: bool) -> bool:
	for g in groupes:
		if String(posees.get(g, "")) != _cle_epoque(g, ancienne):
			return false
	return true


## Les deux choix possibles, l'actuel d'abord : [{groupe: clé}, …] (page web : les deux y sont cuits d'avance).
static func combinaisons() -> Array:
	var out: Array = [{}, {}]
	for g in groupes:
		out[0][g] = _cle_epoque(g, false)
		out[1][g] = _cle_epoque(g, true)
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
