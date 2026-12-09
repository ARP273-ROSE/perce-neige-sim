extends CanvasLayer
class_name ChargementJeu
## Écran de chargement plein écran « comme les vrais jeux » (demande d'utilisateur du 08/12/2026, repris de Cimes 1eae530 :
## ecran_attente.gd, dessin vectoriel d'un soir d'hiver et d'un téléphérique dont la cabine monte avec l'avancement).
## Deux moments :
##   - "depart" : au lancement, jusqu'à ce que le relief soit posé ;
##   - "skieur" : à la première entrée à ski, pendant que collisions, pistes, remontées et décor du PC se préparent.
## Derrière l'écran, la fluidité ne compte pas : relief et collisions prennent presque toute l'image, puis leurs
## budgets reviennent à la normale.

const EcranAttente: GDScript = preload("res://scripts/ecran_attente.gd")
const DUREE_MAX_MS: int = 180000        # jamais bloqué : au-delà, l'écran s'efface quoi qu'il arrive
const BUDGET_RELIEF_US: int = 150000
const BUDGET_COLLISIONS_US: int = 100000
## Remontées autour du skieur posées derrière l'écran (leur première image gelait l'iPad 0,4 à 1,3 s chacune) :
## dans ce rayon, à ce budget par image, et pas plus de LIGNES_MAX_MS d'attente.
const RAYON_LIGNES: float = 500.0
const BUDGET_LIGNE_MS: float = 40.0
const LIGNES_MAX_MS: int = 60000

var mode: String = "depart"
var _main: Node = null
var _ecran: Control = null
var _depuis: int = 0
var _fini_depuis: int = 0
var _bati_max: int = 0
var _budget_collisions: int = -1        # budget d'origine des collisions, rendu à la fin
var _budgets_lignes: Dictionary = {}    # LigneRemontee → budget d'origine, rendu à la fin
var _lignes_depuis: int = 0
var _lignes_max: int = 0
var _skieur_tenu: Node = null           # skieur immobile derrière l'écran pendant que les remontées se posent


static func ouvrir(main: Node, quel: String) -> ChargementJeu:
	var c: ChargementJeu = ChargementJeu.new()
	c.mode = quel
	c._main = main
	main.add_child(c)
	return c


func _ready() -> void:
	layer = 120
	_ecran = EcranAttente.new()
	_ecran.set("titre", "PERCE-NEIGE")
	add_child(_ecran)
	_depuis = Time.get_ticks_msec()


func _process(_duree: float) -> void:
	if _main == null or not is_instance_valid(_main):
		queue_free()
		return
	var maintenant: int = Time.get_ticks_msec()
	var p: float = 0.0
	var etape: String = ""
	var pret: bool = false
	var relief: ReliefBuilder = _main.get("relief") as ReliefBuilder
	if mode == "depart":
		# (le décor du PC ne se crée qu'à ski : il est attendu par l'écran de la première entrée à ski)
		if relief == null:
			etape = "Funiculaire et gares"
			p = 0.03
		elif not relief.pret:
			etape = "Relief"
			var tuiles: float = maxf(float(relief._tuiles.size()), 1.0)
			var k: float = float(relief._k)
			if relief._etape <= 0:
				p = 0.06
			elif relief._etape == 1:
				p = 0.10 + 0.30 * clampf(k / tuiles, 0.0, 1.0)
			else:
				p = 0.40 + 0.12 * clampf(k / tuiles, 0.0, 1.0) + 0.46 * clampf(float(relief._pas_fin) / 8.0, 0.0, 1.0)
		else:
			pret = true
		if relief != null:
			relief.budget_us = ReliefBuilder.BUDGET_US if pret else BUDGET_RELIEF_US
	else:
		var collisions: CollisionsJeu = _main.get("collisions") as CollisionsJeu
		var domaine: Node = _main.get("domaine") as Node
		var remontees: Node = _main.get("remontees") as Node
		var decor: Node = _main.get("decor") as Node
		var en_attente: bool = _main.get("_skieur_en_attente") == true
		if collisions != null:
			if _budget_collisions < 0:
				_budget_collisions = collisions.budget_us
			collisions.budget_us = BUDGET_COLLISIONS_US if en_attente else _budget_collisions
			p += 0.45 * clampf(collisions.progres(), 0.0, 1.0)
		etape = "Sol et obstacles"
		var dom_ok: bool = domaine != null and domaine.get("pret") == true
		var rem_ok: bool = remontees != null and remontees.get("pret") == true
		if dom_ok:
			p += 0.15
		elif collisions != null and collisions.pret:
			etape = "Pistes et balisage"
		if rem_ok:
			p += 0.20
		elif collisions != null and collisions.pret and dom_ok:
			etape = "Remontées mécaniques"
		# décor du PC (bâtiments par carrés) : créé à l'entrée à ski, sans les quelques secondes d'attente habituelles
		var decor_ok: bool = not DecorPC.disponible() or (decor != null and decor.get("pret") == true)
		if decor_ok:
			p += 0.10
		elif not en_attente:
			etape = "Bâtiments et routes"
			if decor == null:
				_main.set("_t_decor", 0.0)
			else:
				var a_faire: int = (decor.get("_bati_a_faire") as Dictionary).size() if decor.get("_bati_a_faire") is Dictionary else 0
				_bati_max = maxi(_bati_max, a_faire)
				p += 0.10 * (1.0 - float(a_faire) / float(_bati_max) if _bati_max > 0 else 0.0) * 0.95
		pret = not en_attente and decor_ok
		# remontées autour du skieur (leur construction ne commence qu'une fois le skieur en piste)
		var sk: Node3D = _main.get("skieur") as Node3D
		# (navigateur seulement : sur PC, ni gel de cette ampleur ni raison d'allonger l'entrée de 25 s)
		if pret and OS.has_feature("web") and remontees != null and remontees.has_method("lignes_a_construire_pres") \
				and sk != null:
			if _lignes_depuis == 0:
				_lignes_depuis = maintenant
			var reste: Array = remontees.lignes_a_construire_pres(sk.global_position, RAYON_LIGNES)
			_lignes_max = maxi(_lignes_max, reste.size())
			if not reste.is_empty() and maintenant - _lignes_depuis < LIGNES_MAX_MS:
				pret = false
				etape = "Remontées autour de vous"
				if _skieur_tenu == null:
					_skieur_tenu = sk
					sk.process_mode = Node.PROCESS_MODE_DISABLED
				p += 0.10 * (1.0 - float(reste.size()) / float(_lignes_max)) * 0.95
				for lg in reste:
					if not _budgets_lignes.has(lg):
						_budgets_lignes[lg] = float(lg.get("budget_ms"))
						lg.set("budget_ms", maxf(BUDGET_LIGNE_MS, float(lg.get("budget_ms"))))
			else:
				p += 0.10
		elif pret:
			p += 0.10
	if pret:
		p = 1.0
		etape = "Prêt"
		if _fini_depuis == 0:
			_fini_depuis = maintenant
	_ecran.set("avancement", p)
	_ecran.set("etape", etape + ("…" if not pret else ""))
	# tout est posé : la cabine finit sa montée (une demi-seconde), puis l'écran s'efface
	if (_fini_depuis > 0 and maintenant - _fini_depuis > 700) or maintenant - _depuis > DUREE_MAX_MS:
		_fermer()


func _fermer() -> void:
	var relief: ReliefBuilder = _main.get("relief") as ReliefBuilder
	if relief != null:
		relief.budget_us = ReliefBuilder.BUDGET_US
	var collisions: CollisionsJeu = _main.get("collisions") as CollisionsJeu
	if collisions != null and _budget_collisions >= 0:
		collisions.budget_us = _budget_collisions
	for lg in _budgets_lignes:
		if is_instance_valid(lg):
			lg.set("budget_ms", _budgets_lignes[lg])
	_budgets_lignes.clear()
	if _skieur_tenu != null and is_instance_valid(_skieur_tenu):
		_skieur_tenu.process_mode = Node.PROCESS_MODE_INHERIT
	_skieur_tenu = null
	set_process(false)
	queue_free()
