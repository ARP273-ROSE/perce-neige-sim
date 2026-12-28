class_name FilPrincipal
## Matières créées, copiées et rendues sur le seul fil principal.
## Godot 4.6 (4.6.2 et 4.6.3) tient par nuanceur la liste de ses matériaux et l'écrit sans verrou depuis le fil qui
## appelle : deux fils à la fois l'abîment, et le moteur tombe plus tard (0xC0000005 dans MaterialStorage::shader_free),
## le plus souvent à la fermeture. Reproduit par cimes/banc_materiaux_fils.gd ; corrigé dans Godot 4.7 (f379b8400).
## Un verrou commun ne suffirait pas : le moteur crée et rend aussi des matériaux de lui-même sur le fil principal.
## D'où la règle : un fil de construction DEMANDE sa matière (`demander`), le fil principal la fabrique entre deux
## étapes de l'image (`pomper`), la garde, et la rend lui-même quand plus personne ne s'en sert.
##   - ne jamais demander en tenant un verrou que le fil principal peut prendre (il attendrait le fil qui l'attend) ;
##   - le fil principal n'attend une tâche que par `attendre` (ou LigneRemontee.attendre_fil), qui sert les demandes.

static var _verrou: Mutex = Mutex.new()
static var _file: Array = []           # [fabrique, sémaphore, résultat]
static var _gardes: Array = []         # matières fabriquées pour un fil (fil principal seulement)
static var _k_garde: int = 0
static var _seul: int = -1             # compte de références d'une matière tenue par `_gardes` seule, lu de la même façon
static var _branche: bool = false
## Bancs : demandes servies, attente cumulée des fils (µs), plus longue fabrication et total sur le fil principal (µs).
static var servies: int = 0
static var attente_us: int = 0
static var pire_us: int = 0
static var total_us: int = 0
static var pire_nom: String = ""
## Bancs : `--matieres-sur-fils` rend l'ancien comportement (chaque fil fabrique ses matières), pour comparer.
static var active: bool = not ("--matieres-sur-fils" in OS.get_cmdline_user_args())


static var controle: bool = "--controle-matieres" in OS.get_cmdline_user_args()
static var _nees: Dictionary = {}


static func ici() -> bool:
	return OS.get_thread_caller_id() == OS.get_main_thread_id()


## Résultat de `fabrique` (une matière, ou un tableau ou dictionnaire de matières), exécutée sur le fil principal.
static func demander(fabrique: Callable) -> Variant:
	if not active:
		return fabrique.call()
	if ici():
		var r: Variant = fabrique.call()
		_achever(r, false)
		return r
	var t0: int = Time.get_ticks_usec()
	var d: Array = [fabrique, Semaphore.new(), null]
	_verrou.lock()
	_file.append(d)
	_verrou.unlock()
	(d[1] as Semaphore).wait()
	_verrou.lock()
	attente_us += Time.get_ticks_usec() - t0
	_verrou.unlock()
	return d[2]


## Copie d'une matière, réglages compris.
static func copie(m: Material, reglages: Dictionary = {}) -> Material:
	return demander(func() -> Material:
		var c: Material = m.duplicate()
		for k in reglages:
			c.set(k, reglages[k])
		return c)


## La matière existe pour la carte graphique dès maintenant : sinon elle y naîtrait à sa première pose, sur le fil qui
## la pose.
static func _achever(r: Variant, garder: bool) -> void:
	if r is Material:
		(r as Material).get_rid()
		if controle:
			_nees[(r as Material).get_instance_id()] = true
		if garder:
			_gardes.append(r)
	elif r is Dictionary:
		for v in (r as Dictionary).values():
			_achever(v, garder)
	elif r is Array:
		for v in (r as Array):
			_achever(v, garder)
	elif r is Mesh:
		for k in range((r as Mesh).get_surface_count()):
			_achever((r as Mesh).surface_get_material(k), garder)


## Fil principal, avant de lancer une tâche : demandes servies trois fois par image.
static func brancher() -> void:
	if _branche:
		return
	var arbre: SceneTree = Engine.get_main_loop() as SceneTree
	if arbre == null:
		return
	_branche = true
	arbre.process_frame.connect(pomper)
	RenderingServer.frame_pre_draw.connect(pomper)
	RenderingServer.frame_post_draw.connect(pomper)


## Fil principal : fabrique ce qui est demandé, puis rend quelques matières dont plus personne ne se sert.
static func pomper() -> void:
	_verrou.lock()
	var l: Array = _file
	if not l.is_empty():
		_file = []
	_verrou.unlock()
	for d in l:
		var t0: int = Time.get_ticks_usec()
		d[2] = (d[0] as Callable).call()
		_achever(d[2], true)
		var dt: int = Time.get_ticks_usec() - t0
		servies += 1
		total_us += dt
		if controle and dt > 4000:
			print("MATIERES lente %s : %.1f ms" % [_noms(d[2]), dt / 1000.0])
		if dt > pire_us:
			pire_us = dt
			pire_nom = str(d[0])
		(d[1] as Semaphore).post()
	if not _gardes.is_empty():
		_rendre()


static func _noms(r: Variant) -> String:
	return (r as Material).resource_name if r is Material else str(r).left(80)


static func _rendre() -> void:
	if _seul < 0:
		var essai: Array = [StandardMaterial3D.new()]
		_seul = (essai[0] as Material).get_reference_count()
	for i in range(mini(8, _gardes.size())):
		_k_garde = _k_garde + 1 if _k_garde + 1 < _gardes.size() else 0
		if (_gardes[_k_garde] as Material).get_reference_count() <= _seul:
			_gardes[_k_garde] = _gardes[-1]
			_gardes.pop_back()
			if _gardes.is_empty():
				return


## Fil principal : attend une tâche du moteur en servant les demandes de tous les fils (elle peut en faire, ou attendre
## son tour derrière une tâche qui en fait).
static func attendre(tache: int) -> void:
	while not WorkerThreadPool.is_task_completed(tache):
		pomper()
		RenderingServer.force_sync()
		OS.delay_usec(200)
	WorkerThreadPool.wait_for_task_completion(tache)


static func attendre_groupe(tache: int) -> void:
	while not WorkerThreadPool.is_group_task_completed(tache):
		pomper()
		RenderingServer.force_sync()
		OS.delay_usec(200)
	WorkerThreadPool.wait_for_group_task_completion(tache)


## Banc (`--controle-matieres`) : matières posées sous `n` qui ne sont pas nées ici (construction faite par un fil).
static func echappees(n: Node) -> PackedStringArray:
	var out: Dictionary = {}
	var pile: Array = [n]
	while not pile.is_empty():
		var x: Node = pile.pop_back()
		pile.append_array(x.get_children())
		if not (x is GeometryInstance3D):
			continue
		var ms: Array = [(x as GeometryInstance3D).material_override, (x as GeometryInstance3D).material_overlay]
		var me: Mesh = null
		if x is MeshInstance3D:
			me = (x as MeshInstance3D).mesh
		elif x is MultiMeshInstance3D and (x as MultiMeshInstance3D).multimesh != null:
			me = (x as MultiMeshInstance3D).multimesh.mesh
		if me != null:
			for k in range(me.get_surface_count()):
				ms.append(me.surface_get_material(k))
		for m in ms:
			if m != null and not _nees.has((m as Material).get_instance_id()):
				out["%s:%s" % [(m as Material).resource_name, x.name]] = true
	return PackedStringArray(out.keys())


static func bilan() -> String:
	return "%d demandes des fils, attente %.0f ms ; sur le fil principal %.1f ms en tout, pire %.1f ms (%s) ; %d gardées" % [
		servies, attente_us / 1000.0, total_us / 1000.0, pire_us / 1000.0, pire_nom, _gardes.size()]
