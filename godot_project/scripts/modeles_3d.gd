class_name Modeles3D
## Modèles 3D importés (res://modeles/ et res://modeles_prives/, GLB allégés, sans texture, sans marque ni logo ni inscription), en deux variantes
## du même nom de fichier :
##   res://modeles/complet/NOM.glb — PC : détail d'origine ou presque (seul l'inutile retiré : logos, intérieurs cachés,
##       débris), niveaux de détail automatiques à l'import pour la distance ;
##   res://modeles/leger/NOM.glb — page web et iPad (et PC allégé) : allègement pièce par pièce selon la surface.
## La page web n'embarque pas les versions complètes (filtres d'export « modeles/complet/* » et
## « modeles_prives/complet/* » du préréglage Web). Sans le modèle, l'appelant garde son dessin procédural.
## Chaque surface porte le nom d'une matière du moteur (« caisse », « vitre », « acier »…), remplacée au chargement.

static var _cache: Dictionary = {}
static var _verrou: Mutex = Mutex.new()


## Variante à charger : la légère sur la page web et en mode allégé, sinon la complète si elle est là. Modèles achetés :
## res://modeles_prives/ (hors dépôt, .gitignore — leur licence interdit de les redistribuer), cherchés d'abord ;
## modèles du dépôt : res://modeles/ (variantes complet/ et leger/, ou le fichier seul). "" : aucun (dessin du moteur).
## Bancs : comme une copie sans les modèles (dessin procédural partout).
static var sans_modeles: bool = false


## Chemins déjà cherchés (nom et variante) : sur PC, chercher un modèle absent coûte près d'une milliseconde, et un skieur au
## bord d'une cabine le demandait une vingtaine de fois par image (place_assise : 20 ms par image à la Télébuffette).
static var _chemins: Dictionary = {}


static func chemin(nom: String) -> String:
	if sans_modeles:
		return ""
	var leger_seul: bool = OS.has_feature("web") or PerfManager.allege
	var q: String = nom + ("|leger" if leger_seul else "|complet")
	_verrou.lock()
	var connu: Variant = _chemins.get(q)
	_verrou.unlock()
	if connu != null:
		return connu
	var c: String = _chercher(nom, leger_seul)
	_verrou.lock()
	_chemins[q] = c
	_verrou.unlock()
	return c


static func _chercher(nom: String, leger_seul: bool) -> String:
	for base in ["res://modeles_prives/", "res://modeles/"]:
		var l: Array = [base + "leger/%s.glb" % nom, base + "%s.glb" % nom]
		if not leger_seul:
			l.push_front(base + "complet/%s.glb" % nom)
		for c in l:
			if ResourceLoader.exists(c):
				return c
	return ""


## Le modèle est-il là (modèles achetés : seulement dans une copie de travail qui les a) ?
static func existe(nom: String) -> bool:
	return not chemin(nom).is_empty()


## Maillages du modèle, par nom de nœud (partagés ; chargés une fois, sous verrou : les lignes se bâtissent sur des fils).
static func maillages(nom: String) -> Dictionary:
	_verrou.lock()
	var deja: Dictionary = _cache.get(nom, {})
	_verrou.unlock()
	if not deja.is_empty():
		return deja
	return FilPrincipal.demander(_lire_maillages.bind(nom))


## (fil principal : charger un modèle crée ses matières)
static func _lire_maillages(nom: String) -> Dictionary:
	_verrou.lock()
	var deja: Dictionary = _cache.get(nom, {})
	_verrou.unlock()
	if not deja.is_empty():
		return deja
	var res: Dictionary = {}
	var ch: String = chemin(nom)
	var sc: PackedScene = load(ch) if not ch.is_empty() else null
	if sc != null:
		var inst: Node = sc.instantiate()
		var pile: Array = [inst]
		while not pile.is_empty():
			var n: Node = pile.pop_back()
			pile.append_array(n.get_children())
			if n is MeshInstance3D and (n as MeshInstance3D).mesh != null:
				res[String(n.name)] = (n as MeshInstance3D).mesh
		inst.free()
	_verrou.lock()
	if not _cache.has(nom):
		_cache[nom] = res
	res = _cache[nom]
	_verrou.unlock()
	return res


## Pièces articulées du modèle (export à pièces séparées : un nœud par pièce, origine au pivot) :
## {nom du nœud : [maillage (ou null), Transform3D de repos dans le repère du modèle, extras glTF (Dictionary), nom du parent ("" : racine)]}.
## Extras (repère du moteur) : sorte (rot, verin, roue, crampon, arbre, tambour…), axe, amplitude, vise, rayon… Partagé, chargé une fois.
static var _cache_pieces: Dictionary = {}


static func pieces(nom: String) -> Dictionary:
	_verrou.lock()
	var deja: Dictionary = _cache_pieces.get(nom, {})
	_verrou.unlock()
	if not deja.is_empty():
		return deja
	return FilPrincipal.demander(_lire_pieces.bind(nom))


static func _lire_pieces(nom: String) -> Dictionary:
	_verrou.lock()
	var deja: Dictionary = _cache_pieces.get(nom, {})
	_verrou.unlock()
	if not deja.is_empty():
		return deja
	var res: Dictionary = {}
	var ch: String = chemin(nom)
	var sc: PackedScene = load(ch) if not ch.is_empty() else null
	if sc != null:
		var inst: Node = sc.instantiate()
		var pile: Array = []
		for c in inst.get_children():
			pile.append([c, Transform3D.IDENTITY, ""])
		while not pile.is_empty():
			var q: Array = pile.pop_back()
			var n: Node = q[0]
			var xf: Transform3D = q[1]
			if n is Node3D:
				xf = xf * (n as Node3D).transform
			var ex: Variant = n.get_meta("extras", {})
			var m: Mesh = (n as MeshInstance3D).mesh if n is MeshInstance3D else null
			res[String(n.name)] = [m, xf, ex if ex is Dictionary else {}, q[2]]
			for c2 in n.get_children():
				pile.append([c2, xf, String(n.name)])
		inst.free()
	_verrou.lock()
	if not _cache_pieces.has(nom):
		_cache_pieces[nom] = res
	res = _cache_pieces[nom]
	_verrou.unlock()
	return res


## Copie d'un maillage dont chaque surface reçoit la matière `matiere.call(nom_de_surface)` (nom de la matière du GLB).
static func habiller(m: Mesh, matiere: Callable) -> ArrayMesh:
	var am: ArrayMesh = (m as ArrayMesh).duplicate() as ArrayMesh
	for k in range(am.get_surface_count()):
		var m0: Material = am.surface_get_material(k)
		am.surface_set_material(k, matiere.call(m0.resource_name if m0 != null else ""))
	return am
