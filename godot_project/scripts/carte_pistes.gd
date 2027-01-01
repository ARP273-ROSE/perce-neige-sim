class_name CartePistes
extends Control
## Carte des pistes en surimpression, semi-transparente, comme dans les jeux
## (retour d'utilisateur, 11/10/2026 : « si je chausse, fais-moi une carte du plan
## des pistes avec une opacité pas à 100 %, pour repérer les pistes, leurs
## couleurs, leur nom et leurs tracés autour de moi, avec zoom / dézoom »).
## Nord en haut, centrée sur le skieur (flèche = sa direction) ; gares du
## funiculaire marquées. Zoom : boutons + / −, molette, touches + / −.
## Glisser déplace la carte ; le bouton ◎ la ramène sur le skieur.
## Appui long (0,6 s, sans glisser) sur une piste : la ferme ou la rouvre (DomaineSkiable.fermer_piste : barrière à
## l'entrée, les skieurs l'évitent) ; une piste fermée porte un disque rouge barré en son milieu (26/12/2026).
## Tracés : © contributeurs OpenStreetMap (ODbL), via PistesDonnees.

const TAILLE: Vector2 = Vector2(340, 340)
const ECHELLE_MIN: float = 0.02          # px par mètre (≈ 17 km sur la carte)
const ECHELLE_MAX: float = 1.6           # ≈ 210 m sur la carte
const NOM_MIN_PX: float = 70.0           # tracé assez long à l'écran pour porter son nom

var domaine: DomaineSkiable = null
var skieur: SkieurJoueur = null
var gares: Array = []                    # [Vector3 gare basse, Vector3 gare haute]
## Tracé réel du funiculaire (x, z tous les 25 m, posé par main.gd) — avant :
## une ligne droite entre les gares (retour d'utilisateur, 12/10/2026) — et les rames
## en direct, lues sur main (cabin, cabin_ghost)
var trace_funi: PackedVector2Array = PackedVector2Array()
var main: Node = null
var echelle: float = 0.18
## Mode réseau : les autres joueurs du salon, [position xz monde, couleur, nom, cap] (posé par ReseauClient).
var distants: Array = []
## Skieurs automatiques des pistes (21/11/2026 : « rajoute position autres skieurs sur la carte ») : petits points
## discrets, relus 3 fois par seconde, PNJ_MAX au plus.
const PNJ_MAX: int = 60
var pnj: PackedVector2Array = PackedVector2Array()
var _t_pnj: float = 0.0
var _t: float = 0.0
var _police: Font = null
## Décalage du centre de la carte par rapport au skieur, en mètres (glisser).
var decalage: Vector2 = Vector2.ZERO
var _appui: bool = false                 # bouton ou doigt posé sur la carte
var _glisse: bool = false                # le geste en cours est un glissement
var _pos_appui: Vector2 = Vector2.ZERO
var _doigt: int = -1                     # numéro du doigt du geste (Safari : de grands numéros, pas 0)
var _toucher_vu: bool = false            # le geste a aussi son toucher : la souris émulée ne décide pas
const APPUI_LONG_MS: int = 600           # appui tenu sans glisser : fermer / rouvrir la piste sous le doigt
const SEUIL_GLISSE: float = 8.0          # px avant qu'un toucher devienne un glissement
var _b_centre: Button = null
var _t_appui: int = 0                    # heure de l'appui (ms)
var _avis: String = ""                   # « Piste … fermée » / « rouverte », affiché 3 s
var _t_avis: int = 0


## Cap de la dameuse où l'on est, conducteur ou passager (DameusePilote) ; INF : aucune.
static var cap_dameuse: float = INF


func _ready() -> void:
	custom_minimum_size = TAILLE
	size = TAILLE
	clip_contents = true
	mouse_filter = Control.MOUSE_FILTER_STOP
	_police = ThemeDB.fallback_font
	for k in range(2):
		var b: Button = Button.new()
		b.text = "+" if k == 0 else "−"
		b.focus_mode = Control.FOCUS_NONE
		b.custom_minimum_size = Vector2(40, 40)
		b.add_theme_font_size_override("font_size", 24)
		b.position = Vector2(TAILLE.x - 46, 6 + 46 * k)
		b.size = Vector2(40, 40)
		b.pressed.connect(zoomer.bind(1.4 if k == 0 else 1.0 / 1.4))
		add_child(b)
	# ramener la carte sur le skieur après l'avoir déplacée
	_b_centre = Button.new()
	_b_centre.text = "◎"
	_b_centre.tooltip_text = "Revenir au skieur"
	_b_centre.focus_mode = Control.FOCUS_NONE
	_b_centre.custom_minimum_size = Vector2(40, 40)
	_b_centre.add_theme_font_size_override("font_size", 22)
	_b_centre.position = Vector2(TAILLE.x - 46, 6 + 46 * 2)
	_b_centre.size = Vector2(40, 40)
	_b_centre.visible = false
	_b_centre.pressed.connect(recentrer)
	add_child(_b_centre)
	if PistesDonnees.PISTES.any(func(q: Array) -> bool: return int(q[1]) == PistesDonnees.HAUTE_MONTAGNE):
		var bh: Button = Button.new()
		bh.name = "HauteMontagne"
		bh.tooltip_text = "Itinéraires de haute montagne : les principaux, tous, aucun" if not PistesPlus.principaux().is_empty() \
			else "Itinéraires de haute montagne : montrer ou cacher"
		bh.focus_mode = Control.FOCUS_NONE
		bh.custom_minimum_size = Vector2(40, 40)
		bh.add_theme_font_size_override("font_size", 20)
		bh.position = Vector2(TAILLE.x - 46, 6 + 46 * 3)
		bh.size = Vector2(40, 40)
		bh.pressed.connect(func() -> void:
			montrer_haute_montagne([1, 2, 0][haute_montagne()] if not PistesPlus.principaux().is_empty() else 1 - mini(haute_montagne(), 1)))
		bh.draw.connect(_dessiner_sommets.bind(bh))
		add_child(bh)
		_bouton_hm = bh
		_teinter_hm()


## Itinéraires de haute montagne (bouton ▲ de la carte) : 0 cachés, 1 les principaux (au départ), 2 tous ; gardé d'une
## partie à l'autre. Une station qui en a peu les montre tous dès 1.
const FICHIER_CARTE: String = "user://carte.cfg"
static var _hm_montree: int = -1
var _bouton_hm: Button = null


static func haute_montagne() -> int:
	if _hm_montree < 0:
		var f: ConfigFile = ConfigFile.new()
		var lu: Variant = f.get_value("carte", "haute_montagne", 1) if f.load(FICHIER_CARTE) == OK else 1
		_hm_montree = clampi(int(lu), 0, 2) if lu is int or lu is bool else 1
	return _hm_montree


## Le tracé k est-il caché par le bouton ▲ ?
static func _hm_cache(k: int) -> bool:
	if int(PistesDonnees.PISTES[k][1]) != PistesDonnees.HAUTE_MONTAGNE or haute_montagne() == 2:
		return false
	return haute_montagne() == 0 or not (PistesPlus.principaux().is_empty() or PistesPlus.principaux().has(PistesDonnees.PISTES[k][0]))


func _teinter_hm() -> void:
	if _bouton_hm != null:
		_bouton_hm.queue_redraw()


## Un sommet (les principaux) ou deux (tous), gris si les itinéraires sont cachés ; dessinés, car la police de la page
## web n'a pas de triangle.
static func _dessiner_sommets(b: Button) -> void:
	var c: Color = [Color(0.6, 0.6, 0.6), Color(ORANGE_HM, 0.7), ORANGE_HM][haute_montagne()]
	for x in ([13.0, 27.0] if haute_montagne() == 2 and not PistesPlus.principaux().is_empty() else [20.0]):
		b.draw_colored_polygon(PackedVector2Array([Vector2(x - 8, 28), Vector2(x, 12), Vector2(x + 8, 28)]), c)


func montrer_haute_montagne(etat: int) -> void:
	_hm_montree = clampi(etat, 0, 2)
	_teinter_hm()
	var f: ConfigFile = ConfigFile.new()
	f.load(FICHIER_CARTE)
	f.set_value("carte", "haute_montagne", _hm_montree)
	f.save(FICHIER_CARTE)
	_avis = "Itinéraires de haute montagne : %s" % ["cachés", "montrés" if PistesPlus.principaux().is_empty() else "les principaux", "tous"][_hm_montree]
	_t_avis = Time.get_ticks_msec()
	_emprise = Rect2()
	echelle = clampf(echelle, echelle_min(), ECHELLE_MAX)
	_borner()
	queue_redraw()


func recentrer() -> void:
	decalage = Vector2.ZERO
	_b_centre.visible = false
	queue_redraw()


## Centre de la carte, en mètres (x, z monde).
func _centre() -> Vector2:
	if skieur == null:
		return decalage
	return Vector2(skieur.global_position.x, skieur.global_position.z) + decalage


func zoomer(f: float) -> void:
	echelle = clampf(echelle * f, echelle_min(), ECHELLE_MAX)
	_borner()
	queue_redraw()


## Carte bornée au domaine (retour d'utilisateur du 21/11/2026 : « la carte ne doit pas pouvoir être déplacée ni
## dézoomée au-delà du périmètre du domaine ») : emprise des remontées (gares aval et amont, tapis), plus une marge.
const MARGE_EMPRISE: float = 600.0       # m autour de la remontée la plus excentrée
var _emprise: Rect2 = Rect2()


func emprise() -> Rect2:
	if _emprise.size != Vector2.ZERO:
		return _emprise
	var pts: Array = []
	for r in _remontees():
		pts.append_array(r[3])
	for t in _tapis():
		pts.append(t[1])
	# édifices et arrêts de train comptent aussi (retour d'utilisateur du 19/12/2026 : le décor prolongé jusqu'à
	# Saint-Gervais-Le Fayet, la carte s'arrêtait avant) ; trains pas encore posés : emprise non mise en cache
	var trains: Node = main.get_node_or_null("Trains") if main != null else null
	var trains_prets: bool = trains == null or bool(trains.get("pret"))
	for dep in _departs() + _departs_trains():
		pts.append(Vector2((dep[0] as Vector3).x, (dep[0] as Vector3).z))
	# itinéraires de haute montagne montrés : la carte va jusqu'à eux
	if domaine != null and haute_montagne() > 0:
		for k in range(domaine._cadres.size()):
			if int(PistesDonnees.PISTES[k][1]) == PistesDonnees.HAUTE_MONTAGNE and not _hm_cache(k):
				pts.append_array([(domaine._cadres[k] as Rect2).position, (domaine._cadres[k] as Rect2).end])
	var relief: Rect2 = Rect2(Vector2(ReliefDonnees.X_OUEST, ReliefDonnees.Z_NORD),
		Vector2(ReliefDonnees.X_EST - ReliefDonnees.X_OUEST, ReliefDonnees.Z_SUD - ReliefDonnees.Z_NORD)).abs()
	if pts.is_empty():
		return relief
	var e: Rect2 = Rect2(pts[0], Vector2.ZERO)
	for q in pts:
		e = e.expand(q)
	e = e.grow(MARGE_EMPRISE)
	if trains_prets:
		_emprise = e
	return e


## Échelle la plus petite (dézoom maximal) : la carte couvre l'emprise du domaine dans son sens le plus court, jamais
## au-delà (dans l'autre sens, on la fait glisser).
func echelle_min() -> float:
	var e: Rect2 = emprise()
	return clampf(maxf(TAILLE.x / maxf(e.size.x, 1.0), TAILLE.y / maxf(e.size.y, 1.0)), ECHELLE_MIN, ECHELLE_MAX)


## Centre de la carte ramené dans l'emprise : on ne fait pas glisser la carte hors du domaine. Le bord de la vue
## peut toucher le bord de l'emprise, pas au-delà (si la vue est plus grande que l'emprise, centrée dessus).
func _borner() -> void:
	var e: Rect2 = emprise()
	var demi: Vector2 = TAILLE * 0.5 / echelle
	var c: Vector2 = _centre()
	var lo: Vector2 = e.position + demi
	var hi: Vector2 = e.end - demi
	var cb: Vector2 = Vector2(clampf(c.x, minf(lo.x, hi.x), maxf(lo.x, hi.x)) if lo.x <= hi.x else e.get_center().x,
		clampf(c.y, minf(lo.y, hi.y), maxf(lo.y, hi.y)) if lo.y <= hi.y else e.get_center().y)
	decalage += cb - c


func _gui_input(ev: InputEvent) -> void:
	# appui : on attend de savoir si c'est un toucher (« aller à ») ou un
	# glissement (déplacer la carte, retour d'utilisateur, 14/11/2026 : « la carte
	# est bloquée sur le skieur au centre »). Un doigt arrive deux fois (souris
	# émulée, puis toucher) : quand le toucher arrive, c'est lui qui décide de
	# « aller à » au relâché ; la souris émulée sert au glissement. Le doigt n'est
	# pas forcément le n° 0 : Safari (iPad) numérote les doigts avec de grands
	# identifiants — la carte ne réagissait plus au doigt sur la PWA (15/11/2026).
	var toucher: bool = ev is InputEventScreenTouch
	var souris: bool = ev is InputEventMouseButton and ev.button_index == MOUSE_BUTTON_LEFT
	if toucher or souris:
		var emulee: bool = souris and ev.device == InputEvent.DEVICE_ID_EMULATION
		if ev.pressed:
			if toucher:
				if _doigt >= 0 and ev.index != _doigt:
					accept_event()       # deuxième doigt : ignoré
					return
				_doigt = ev.index
				_toucher_vu = true
			if not _appui:
				_appui = true
				_glisse = false
				_pos_appui = ev.position
				_t_appui = Time.get_ticks_msec()
				if souris:
					_toucher_vu = false
		elif _appui and ((toucher and ev.index == _doigt) or (souris and not (emulee and _toucher_vu))):
			_appui = false
			_doigt = -1
			_toucher_vu = false
			if not _glisse and Time.get_ticks_msec() - _t_appui >= APPUI_LONG_MS:
				basculer_piste(piste_sous(ev.position))
				accept_event()
				return
			if not _glisse:
				# « aller à » : un toucher ou un clic sur une remontée dépose le
				# skieur au pied de sa gare aval (retour d'utilisateur, 22/10/2026)
				var dep: Array = _depart_sous(ev.position)
				if not dep.is_empty():
					main.aller_a_point(dep[0], dep[1], dep[2])
					recentrer()
					_glisse = false
					accept_event()
					return
				var k_gare: int = _gare_funi_sous(ev.position)
				if k_gare >= 0 and main != null and main.has_method("aller_a_gare_funiculaire"):
					main.aller_a_gare_funiculaire(k_gare == 1)
					recentrer()
					_glisse = false
					accept_event()
					return
				var lg: LigneRemontee = remontee_sous(ev.position)
				if lg != null and main != null and main.has_method("aller_a_remontee"):
					main.aller_a_remontee(lg)
					recentrer()
			_glisse = false
		accept_event()
		return
	var depl: Vector2 = Vector2.ZERO
	if ev is InputEventMouseMotion and _appui:
		depl = ev.relative
	if depl != Vector2.ZERO:
		if not _glisse and ev.position.distance_to(_pos_appui) > SEUIL_GLISSE:
			_glisse = true
			depl = ev.position - _pos_appui      # le bout de geste avant le seuil
		if _glisse:
			decalage -= depl / echelle
			_borner()
			_b_centre.visible = true
			queue_redraw()
		accept_event()
		return
	if ev is InputEventMouseButton and ev.pressed:
		if ev.button_index == MOUSE_BUTTON_WHEEL_UP:
			zoomer(1.15)
			accept_event()
		elif ev.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			zoomer(1.0 / 1.15)
			accept_event()
		elif ev.button_index == MOUSE_BUTTON_MIDDLE or ev.button_index == MOUSE_BUTTON_RIGHT:
			recentrer()
			accept_event()
	elif ev is InputEventMagnifyGesture:
		zoomer(ev.factor)
		accept_event()


func _notification(what: int) -> void:
	# la souris quitte la carte bouton tenu : le relâché n'arrivera pas ici
	if what == NOTIFICATION_MOUSE_EXIT and _appui and _glisse:
		_appui = false
		_glisse = false
		_doigt = -1
		_toucher_vu = false


func _process(delta: float) -> void:
	if Prof.actif:
		var t0_prof: int = Time.get_ticks_usec()
		_process_corps(delta)
		Prof.ajouter("carte_pistes", t0_prof)
	else:
		_process_corps(delta)


func _process_corps(delta: float) -> void:
	if not visible:
		return
	_t_pnj -= delta
	if _t_pnj <= 0.0:
		_t_pnj = 0.33
		_lire_pnj()
	_t -= delta
	if _t <= 0.0:
		_t = 0.2
		queue_redraw()


func _lire_pnj() -> void:
	pnj.clear()
	var sp: Node = domaine.get("skieurs") if domaine != null else null
	if sp == null or not is_instance_valid(sp):
		return
	var ps: PackedVector3Array = sp.get("positions")
	for k in range(mini(ps.size(), PNJ_MAX)):
		pnj.append(Vector2(ps[k].x, ps[k].z))


## Tapis roulants (TapisRoulant, hors des lignes) : [nom, bas (x, z), haut (x, z)] — retour d'utilisateur du
## 19/11/2026 : « les tapis Plum ne sont pas sur la carte ».
func _tapis() -> Array:
	var out: Array = []
	if main == null:
		return out
	var rm: Node = main.get("remontees")
	if rm == null:
		return out
	for t in rm.get_children():
		if t is TapisRoulant:
			out.append([(t as TapisRoulant).nom, (t as TapisRoulant).a, (t as TapisRoulant).b])
		elif t is FilNeige:
			out.append([(t as FilNeige).nom, (t as FilNeige).a, (t as FilNeige).b])
	return out


## Remontées posées dans le monde : [ligne, aval (x, z), amont (x, z), axe (x, z)…]. L'axe suit les virages de la ligne
## (retour d'utilisateur du 21/12/2026 : « des téléskis ont des virages et ces virages n'apparaissent pas sur le plan »).
func _remontees() -> Array:
	var out: Array = []
	if main == null:
		return out
	var rm: Node = main.get("remontees")
	if rm == null:
		return out
	for e in rm.get("lignes"):
		var lg: LigneRemontee = e[0]
		var xf: Transform3D = lg.global_transform
		var b: Vector3 = xf * Vector3(0, 0, -lg.longueur_h())
		var axe: Array = []
		for q in RemonteesDomaine._axe_plan(lg):
			axe.append(Vector2(q.x, q.y))
		out.append([lg, Vector2(xf.origin.x, xf.origin.z), Vector2(b.x, b.z), axe])
	return out


## La remontée sous le point `pos` de la carte (à 18 px près), ou null.
## Plusieurs remontées sous le doigt (gares voisines, téléskis jumeaux, carte
## dézoomée) : un nouveau toucher au même endroit passe à la suivante —
## sinon le petit téléski au pied d'une grande ligne était inaccessible.
var _dernier_toucher: Vector2 = Vector2(-999, -999)
var _rang_toucher: int = 0


## Points de départ des édifices (main.departs_edifices : [position, cap, nom]).
func _departs() -> Array:
	return main.departs_edifices() if main != null and main.has_method("departs_edifices") else []


## Points de départ des arrêts de train (main.departs_trains : [position, cap, nom]) : un par arrêt, sur son quai.
func _departs_trains() -> Array:
	return main.departs_trains() if main != null and main.has_method("departs_trains") else []


## Point de départ d'édifice sous le doigt (à 14 px), ou [] ; une gare aval de remontée plus proche garde la main.
func _depart_sous(pos: Vector2) -> Array:
	var c: Vector2 = _centre()
	var o: Vector2 = TAILLE * 0.5
	# (le plus proche du doigt : les arrêts de train se serrent sur une carte dézoomée)
	var mieux: Array = []
	var d_min: float = 14.0
	for dep in _departs() + _departs_trains():
		var d: float = _carte(Vector2((dep[0] as Vector3).x, (dep[0] as Vector3).z), c, o).distance_to(pos)
		if d >= d_min:
			continue
		var prise: bool = true
		for r in _remontees():
			if _carte(r[1], c, o).distance_to(pos) < d:
				prise = false
				break
		if prise:
			mieux = dep
			d_min = d
	return mieux


## Repère de gare du funiculaire sous le doigt : 0 aval, 1 amont, -1 aucun.
func _gare_funi_sous(pos: Vector2) -> int:
	var c: Vector2 = _centre()
	var o: Vector2 = TAILLE * 0.5
	for k in range(mini(gares.size(), 2)):
		var d: float = _carte(Vector2((gares[k] as Vector3).x, (gares[k] as Vector3).z), c, o).distance_to(pos)
		if d >= 14.0:
			continue
		# (à faible zoom, ces 14 px couvrent les gares aval voisines : la remontée garde la main si sa gare est plus
		# près du doigt — sinon le clic sur le téléphérique ou le Bollin déposait au funiculaire, bench_aller_remontee)
		var prise: bool = true
		for r in _remontees():
			if _carte(r[1], c, o).distance_to(pos) < d:
				prise = false
				break
		if prise:
			return k
	return -1


func remontee_sous(pos: Vector2) -> LigneRemontee:
	if skieur == null:
		return null
	var c: Vector2 = _centre()
	var o: Vector2 = TAILLE * 0.5
	var cands: Array = []
	for r in _remontees():
		var a: Vector2 = _carte(r[1], c, o)
		var d: float = INF
		for k in range(1, (r[3] as Array).size()):
			d = minf(d, Geometry2D.get_closest_point_to_segment(pos, _carte(r[3][k - 1], c, o), _carte(r[3][k], c, o)).distance_to(pos))
		d = minf(d, a.distance_to(pos) - 6.0)
		if d < 18.0:
			cands.append([d, r[0]])
	if cands.is_empty():
		_dernier_toucher = Vector2(-999, -999)
		return null
	cands.sort_custom(func(x: Array, y: Array) -> bool: return float(x[0]) < float(y[0]))
	# même endroit : la suivante parmi celles qui sont sous le doigt (à 12 px
	# près de la meilleure)
	var proches: Array = cands.filter(func(x: Array) -> bool: return float(x[0]) < float(cands[0][0]) + 12.0)
	if pos.distance_to(_dernier_toucher) < 12.0 and proches.size() > 1:
		_rang_toucher = (_rang_toucher + 1) % proches.size()
	else:
		_rang_toucher = 0
	_dernier_toucher = pos
	return proches[_rang_toucher][1]


## Piste (indice de PistesDonnees.PISTES) dont l'axe passe à moins de 12 px du point de la carte, ou -1.
func piste_sous(pos: Vector2) -> int:
	if domaine == null or skieur == null:
		return -1
	var q: Vector2 = _centre() + (pos - TAILLE * 0.5) / echelle
	var mieux: int = -1
	var d_min: float = 12.0 / echelle
	for k in range(domaine._axes.size()):
		if String(PistesDonnees.PISTES[k][0]) == "" or _hm_cache(k) \
				or not (domaine._cadres[k] as Rect2).grow(d_min).has_point(q):
			continue
		var pts: PackedVector2Array = domaine._axes[k]
		for i in range(pts.size() - 1):
			var d: float = Geometry2D.get_closest_point_to_segment(q, pts[i], pts[i + 1]).distance_to(q)
			if d < d_min:
				d_min = d
				mieux = k
	return mieux


## Ferme la piste k si elle est ouverte, la rouvre sinon (tous ses tronçons) ; renvoie vrai si l'état a changé.
func basculer_piste(k: int) -> bool:
	if k < 0 or domaine == null:
		return false
	var nom: String = String(PistesDonnees.PISTES[k][0])
	var fermer: bool = not domaine.piste_fermee(k)
	if domaine.fermer_piste(nom, fermer) < 1:
		return false
	_avis = "Piste %s %s" % [DomaineSkiable.nom_affiche(nom), "fermée" if fermer else "rouverte"]
	_t_avis = Time.get_ticks_msec()
	queue_redraw()
	return true


func _carte(q: Vector2, c: Vector2, o: Vector2) -> Vector2:
	return o + (q - c) * echelle


## Tout ce qui ne bouge pas (pistes, remontées, tracé du funiculaire) dans un seul maillage, refait au
## changement de zoom : tracé à la main, chaque trait, cercle ou piste recréait ses tampons graphiques
## à chaque dessin (3 900 tampons créés et détruits par seconde, carte ouverte, essai du 04/11/2026).
var _traces_trains: Array = []          # [tracé (x, z) du monde, nom, souterrain par point, arrêts] (TrainsDomaine)
const ECHELLE_NOMS_ARRETS: float = 0.25  # px par mètre : noms des arrêts de train à partir de ce zoom
var _fond: ArrayMesh = null
var _cle_fond: String = ""
var _noms_pistes: Array = []            # [cadre, nom, milieu (monde), couleur]
var _cadres_hm: Array = []              # cadres (monde) des tracés de haute montagne : légende quand l'un est en vue


func _ajouter_trait(v: PackedVector2Array, cols: PackedColorArray, a: Vector2, b: Vector2, l: float, col: Color) -> void:
	var d: Vector2 = b - a
	if d.length_squared() < 0.0001:
		return
	var n: Vector2 = d.normalized().orthogonal() * l * 0.5
	var e: Vector2 = d.normalized() * l * 0.25       # recouvrement aux coudes
	for q in [a - e + n, b + e + n, b + e - n, a - e + n, b + e - n, a - e - n]:
		v.append(q)
		cols.append(col)


func _ajouter_disque(v: PackedVector2Array, cols: PackedColorArray, c: Vector2, r: float, col: Color) -> void:
	const N: int = 12
	for i in range(N):
		v.append(c)
		v.append(c + Vector2.from_angle(TAU * i / N) * r)
		v.append(c + Vector2.from_angle(TAU * (i + 1) / N) * r)
		for _k in range(3):
			cols.append(col)


## Itinéraire (balisé, non damé) : ses deux bords en tirets sombres, comme sur les plans des pistes suisses. Tirets de
## longueur fixe à l'écran, suivis d'un segment à l'autre sans repartir à zéro aux coudes.
## Haute montagne (ni balisée ni sécurisée) : tracé noir, bords en pointillés orange (TIRET 2, VIDE 3), et une légende.
const TIRET_PX: float = 4.0
const VIDE_PX: float = 5.0
const ORANGE_HM: Color = Color(1.0, 0.55, 0.10, 0.95)
const LEGENDE_HM: String = "haute montagne : non balisé, non sécurisé"
const LEGENDE_GLACIER: String = "glacier : crevasses possibles"
const BLEU_GLACIER: Color = Color(0.45, 0.78, 1.0, 0.22)


func _ajouter_bords_tirets(v: PackedVector2Array, cols: PackedColorArray, pts: PackedVector2Array, l: float,
		col: Color = Color(0.10, 0.08, 0.04, 0.95), tiret: float = TIRET_PX, vide: float = VIDE_PX) -> void:
	var ep: float = maxf(1.5, l * 0.35)
	for cote in [-0.5, 0.5]:
		var phase: float = 0.0
		for i in range(1, pts.size()):
			var a: Vector2 = pts[i - 1] * echelle
			var b: Vector2 = pts[i] * echelle
			var long: float = a.distance_to(b)
			if long < 0.01:
				continue
			var t: Vector2 = (b - a) / long
			var o: Vector2 = t.orthogonal() * (l * float(cote))
			var u: float = 0.0
			while u < long:
				var dans_tiret: bool = phase < tiret
				var reste: float = (tiret - phase) if dans_tiret else (tiret + vide - phase)
				var pas: float = minf(reste, long - u)
				if dans_tiret and pas > 0.05:
					_ajouter_trait(v, cols, a + o + t * u, a + o + t * (u + pas), ep, col)
				u += pas
				phase = fmod(phase + pas, tiret + vide)


## Sommets en pixels de carte, l'origine du monde en (0, 0).
func _refaire_fond(remontees: Array) -> void:
	var v: PackedVector2Array = PackedVector2Array()
	var cols: PackedColorArray = PackedColorArray()
	_noms_pistes.clear()
	_cadres_hm.clear()
	var l_piste: float = clampf(PistesDonnees.LARGEUR * echelle * 0.35, 2.0, 7.0)
	var hm: bool = haute_montagne() > 0
	if hm:
		for g in PistesPlus.glaciers():
			for i in g[1]:
				v.append((g[0] as PackedVector2Array)[i] * echelle)
				cols.append(BLEU_GLACIER)
	for k in range(domaine._axes.size()):
		var coul: int = PistesDonnees.PISTES[k][1]
		if _hm_cache(k):
			continue
		var col: Color = DomaineSkiable.COULEURS[coul] if coul >= 0 else Color(0.8, 0.8, 0.8)
		col.a = 0.92
		var pts: PackedVector2Array = domaine._axes[k]
		var long_px: float = 0.0
		for i in range(1, pts.size()):
			_ajouter_trait(v, cols, pts[i - 1] * echelle, pts[i] * echelle, l_piste, col)
			long_px += pts[i].distance_to(pts[i - 1]) * echelle
		if coul == PistesDonnees.ITINERAIRE:
			_ajouter_bords_tirets(v, cols, pts, l_piste)
		elif PistesPlus.anciennes.has(k):
			_ajouter_bords_tirets(v, cols, pts, l_piste, Color(0.45, 0.28, 0.12, 0.95), 6.0, 3.0)
		elif coul == PistesDonnees.HAUTE_MONTAGNE:
			_ajouter_bords_tirets(v, cols, pts, l_piste, ORANGE_HM, 2.0, 3.0)
			_cadres_hm.append(domaine._cadres[k])
		var nom: String = PistesDonnees.PISTES[k][0]
		if nom != "" and long_px > NOM_MIN_PX and pts.size() >= 2:
			_noms_pistes.append([domaine._cadres[k], nom, pts[pts.size() / 2], ORANGE_HM if coul == PistesDonnees.HAUTE_MONTAGNE else col])
	for r in remontees:
		var a: Vector2 = r[1] * echelle
		var b: Vector2 = r[2] * echelle
		for t in [[4.5, Color(1, 1, 1, 0.8)], [2.5, Color(0.08, 0.08, 0.10, 0.95)]]:
			for k in range(1, (r[3] as Array).size()):
				_ajouter_trait(v, cols, r[3][k - 1] * echelle, r[3][k] * echelle, t[0], t[1])
				if k < (r[3] as Array).size() - 1:
					_ajouter_disque(v, cols, r[3][k] * echelle, float(t[0]) * 0.5, t[1])      # (coude sans encoche)
		_ajouter_disque(v, cols, a, 6.5, Color(1, 1, 1, 0.95))
		_ajouter_disque(v, cols, a, 5.0, Color(0.78, 0.06, 0.18, 1.0))
		var d_som: float = (r[0] as LigneRemontee).d_crete
		if d_som > 0.0:
			# (télésiège qui passe une crête : le sommet, où tout le monde descend)
			var som: Vector2 = a.lerp(b, d_som / maxf((r[0] as LigneRemontee).longueur_h(), 1.0))
			_ajouter_disque(v, cols, som, 5.0, Color(1, 1, 1, 0.95))
			_ajouter_disque(v, cols, som, 3.5, Color(0.08, 0.08, 0.10, 1.0))
		if d_som > 0.0 or String((r[0] as Node).name) in DonneesStation.table("DEUX_SENS"):
			# on embarque aux deux bouts (Leissières) : une gare de départ à chaque extrémité
			_ajouter_disque(v, cols, b, 6.5, Color(1, 1, 1, 0.95))
			_ajouter_disque(v, cols, b, 5.0, Color(0.78, 0.06, 0.18, 1.0))
		else:
			_ajouter_disque(v, cols, b, 3.5, Color(0.08, 0.08, 0.10, 0.95))
	for t in _tapis():
		var a: Vector2 = t[1] * echelle
		var b: Vector2 = t[2] * echelle
		_ajouter_trait(v, cols, a, b, 4.0, Color(1, 1, 1, 0.8))
		_ajouter_trait(v, cols, a, b, 2.0, Color(0.08, 0.08, 0.10, 0.95))
		_ajouter_disque(v, cols, a, 5.0, Color(1, 1, 1, 0.95))
		_ajouter_disque(v, cols, a, 3.8, Color(0.78, 0.06, 0.18, 1.0))
		_ajouter_disque(v, cols, b, 2.8, Color(0.08, 0.08, 0.10, 0.95))
	# voies ferrées des stations (CimesPorte : nœud « Trains ») : trait noir à damier blanc, tunnels en tirets gris
	# (retour d'utilisateur du 11/12/2026 : « il n'y a pas les trains sur la carte »)
	for tr in _traces_trains:
		var tp: PackedVector2Array = tr[0]
		var sous: PackedByteArray = tr[2]
		for i in range(tp.size() - 1):
			if sous[i] == 1:
				if i % 2 == 0:
					_ajouter_trait(v, cols, tp[i] * echelle, tp[i + 1] * echelle, 2.5, Color(0.35, 0.35, 0.38, 0.9))
				continue
			_ajouter_trait(v, cols, tp[i] * echelle, tp[i + 1] * echelle, 4.5, Color(0.05, 0.05, 0.06, 0.95))
		for i in range(tp.size() - 1):
			if sous[i] == 0 and i % 2 == 0:
				_ajouter_trait(v, cols, tp[i] * echelle, tp[i + 1] * echelle, 2.0, Color(0.96, 0.96, 0.96, 0.95))
	# arrêts des trains : pastille blanche cerclée de noir, par-dessus toutes les voies
	for tr in _traces_trains:
		if (tr as Array).size() > 3:
			for ar in tr[3]:
				_ajouter_disque(v, cols, (ar[0] as Vector2) * echelle, 5.5, Color(0.05, 0.05, 0.06, 0.95))
				_ajouter_disque(v, cols, (ar[0] as Vector2) * echelle, 3.5, Color(0.98, 0.98, 0.98, 1.0))
	if trace_funi.size() >= 2:
		# en souterrain : tireté noir et jaune le long du vrai tracé
		for i in range(trace_funi.size() - 1):
			_ajouter_trait(v, cols, trace_funi[i] * echelle, trace_funi[i + 1] * echelle, 4.0, Color(0.05, 0.05, 0.05, 0.85))
		for i in range(trace_funi.size() - 1):
			if (i / 2) % 2 == 0:
				_ajouter_trait(v, cols, trace_funi[i] * echelle, trace_funi[i + 1] * echelle, 2.5, Color(1.0, 0.85, 0.1, 0.95))
	var ta: Array = []
	ta.resize(Mesh.ARRAY_MAX)
	ta[Mesh.ARRAY_VERTEX] = v
	ta[Mesh.ARRAY_COLOR] = cols
	_fond = ArrayMesh.new()
	if not v.is_empty():
		_fond.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, ta)


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, TAILLE), Color(0.05, 0.07, 0.10, 0.55))
	HUD.contour(self, Rect2(Vector2.ZERO, TAILLE), Color(1, 1, 1, 0.35), 2.0)
	if domaine == null or skieur == null:
		return
	var p: Vector3 = skieur.global_position
	var c: Vector2 = _centre()
	var o: Vector2 = TAILLE * 0.5
	var demi: Vector2 = TAILLE * 0.5 / echelle
	var vue: Rect2 = Rect2(c - demi, demi * 2.0).grow(PistesDonnees.LARGEUR)
	var remontees: Array = _remontees()
	var trains: Node = main.get_node_or_null("Trains") if main != null else null
	if _traces_trains.is_empty() and trains != null and bool(trains.get("pret")) and trains.has_method("traces_carte"):
		_traces_trains = trains.traces_carte()
	var cle: String = "%f|%d|%d|%d|%d" % [echelle, remontees.size(), trace_funi.size(), _tapis().size(), _traces_trains.size()] + "|hm%d" % haute_montagne()
	if cle != _cle_fond:
		_cle_fond = cle
		_refaire_fond(remontees)
	draw_mesh(_fond, null, Transform2D(0.0, o - c * echelle))
	var noms: Array = []
	for np in _noms_pistes:
		if (np[0] as Rect2).intersects(vue):
			noms.append([np[1], _carte(np[2], c, o), np[3]])
	# un toucher sur une remontée y emmène le skieur
	for r in remontees:
		var a: Vector2 = _carte(r[1], c, o)
		if Rect2(Vector2.ZERO, TAILLE).has_point(a):
			noms.append([(r[0] as LigneRemontee).nom_ligne + " »", a + Vector2(0, -12), Color(1, 1, 1)])
	# tapis jumeaux (Pim et Pam, accolés) : un seul nom
	var tp: Dictionary = {}
	for t in _tapis():
		var a: Vector2 = _carte(t[1], c, o)
		var k: Vector2i = Vector2i(a / 20.0)
		tp[k] = [(tp[k][0] + " et " + String(t[0])) if tp.has(k) else ("Tapis " + String(t[0])), a]
	for k in tp:
		if Rect2(Vector2.ZERO, TAILLE).has_point(tp[k][1]):
			noms.append([tp[k][0], tp[k][1] + Vector2(0, -10), Color(1, 1, 1)])
	# gares du funiculaire
	for g in gares:
		var gp: Vector2 = _carte(Vector2((g as Vector3).x, (g as Vector3).z), c, o)
		draw_rect(Rect2(gp - Vector2(6, 6), Vector2(12, 12)), Color(1.0, 0.85, 0.1, 0.95))
		HUD.contour(self, Rect2(gp - Vector2(6, 6), Vector2(12, 12)), Color(0, 0, 0, 0.9), 1.5)
	if trace_funi.size() < 2 and gares.size() == 2:
		var a: Vector2 = _carte(Vector2(gares[0].x, gares[0].z), c, o)
		var b: Vector2 = _carte(Vector2(gares[1].x, gares[1].z), c, o)
		var t: float = 0.0
		var lg_t: float = a.distance_to(b)
		while t < lg_t:
			HUD.segment(self, a.lerp(b, t / maxf(lg_t, 1.0)), a.lerp(b, minf(t + 8.0, lg_t) / maxf(lg_t, 1.0)), Color(1.0, 0.85, 0.1, 0.8), 2.0)
			t += 16.0
	# les deux rames, en direct
	if main != null:
		for r in [[main.get("cabin"), "1"], [main.get("cabin_ghost"), "2"]]:
			var cab: Node3D = r[0]
			if cab == null:
				continue
			var num: String = str((cab as Cabin).train_number) if cab is Cabin else r[1]
			var gp: Vector3 = cab.global_position
			var rp: Vector2 = _carte(Vector2(gp.x, gp.z), c, o)
			if not Rect2(Vector2.ZERO, TAILLE).grow(-4.0).has_point(rp):
				continue
			HUD.disque(self, rp, 7.5, Color(0.0, 0.0, 0.0, 0.9))
			HUD.disque(self, rp, 6.0, Color(1.0, 0.85, 0.1, 1.0))
			draw_string(_police, rp + Vector2(-3.5, 4.5), num, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(0, 0, 0))
	# rames des trains, en direct ; nom de chaque ligne au milieu de sa voie
	if trains != null and trains.has_method("rames_carte"):
		for rp0 in trains.rames_carte():
			var rp: Vector2 = _carte(rp0, c, o)
			if Rect2(Vector2.ZERO, TAILLE).grow(-4.0).has_point(rp):
				draw_rect(Rect2(rp - Vector2(5, 5), Vector2(10, 10)), Color(0.05, 0.05, 0.06, 0.95))
				draw_rect(Rect2(rp - Vector2(3.5, 3.5), Vector2(7, 7)), Color(0.85, 0.12, 0.14, 1.0))
	# nom de chaque ligne au point de sa voie le plus proche du centre de la carte (le milieu d'une voie de 30 km est
	# rarement dans le cadre) ; noms des arrêts de près
	var cadre_noms: Rect2 = Rect2(Vector2.ZERO, TAILLE).grow(-24.0)
	for tr in _traces_trains:
		var tp2: PackedVector2Array = tr[0]
		if tp2.size() >= 2 and String(tr[1]) != "":
			var meilleur: int = -1
			var d_min: float = INF
			for i in range(tp2.size()):
				var q: Vector2 = _carte(tp2[i], c, o)
				var d2: float = q.distance_squared_to(o)
				if d2 < d_min and cadre_noms.has_point(q):
					d_min = d2
					meilleur = i
			if meilleur >= 0:
				noms.append([String(tr[1]), _carte(tp2[meilleur], c, o), Color(1, 1, 1)])
		if echelle >= ECHELLE_NOMS_ARRETS and (tr as Array).size() > 3:
			for ar in tr[3]:
				if String(ar[1]) != "":
					noms.append([String(ar[1]), _carte(ar[0], c, o) + Vector2(2, 14), Color(0.86, 0.86, 0.88)])
	# skieurs automatiques : petits points gris clair, sans nom (sous les joueurs)
	var cadre_pnj: Rect2 = Rect2(Vector2.ZERO, TAILLE).grow(-2.0)
	for q in pnj:
		var pp: Vector2 = _carte(q, c, o)
		if cadre_pnj.has_point(pp):
			draw_rect(Rect2(pp - Vector2(1.5, 1.5), Vector2(3, 3)), Color(0.85, 0.88, 0.92, 0.75))
	# noms par-dessus les tracés ; ceux de la haute montagne en dernier et seulement là où il reste de la place (une
	# grande station en a plus de cent)
	var rang_nom := func(n: Array) -> bool: return n[2] == ORANGE_HM
	var hm: Array = noms.filter(rang_nom)
	noms = noms.filter(func(n: Array) -> bool: return n[2] != ORANGE_HM)
	noms.append_array(hm)
	var occupes: Array[Rect2] = []
	for n in noms:
		var pos: Vector2 = n[1]
		if not Rect2(Vector2.ZERO, TAILLE).has_point(pos):
			continue
		# (haute montagne : nom entier dans le cadre, à gauche des boutons ; trop long : sa parenthèse, « (tracé estimé) », passe à la ligne)
		var place: float = TAILLE.x - (54.0 if pos.y < 6.0 + 46.0 * 4.0 + 17.0 else 8.0)
		var lignes: PackedStringArray = PackedStringArray([n[0]])
		var coupe: int = String(n[0]).rfind(" (")
		if n[2] == ORANGE_HM and coupe > 0 and _police.get_string_size(n[0], HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x > place:
			lignes = PackedStringArray([String(n[0]).left(coupe), String(n[0]).substr(coupe + 1)])
		var taille_nom: Vector2 = Vector2.ZERO
		for t in lignes:
			taille_nom = Vector2(maxf(taille_nom.x, _police.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x), taille_nom.y + 15.0)
		if n[2] == ORANGE_HM:
			pos.x = maxf(minf(pos.x, place - taille_nom.x - 4.0), 0.0)
		var rn: Rect2 = Rect2(pos + Vector2(4, -17), taille_nom + Vector2(0, 3))
		if n[2] == ORANGE_HM and occupes.any(func(r: Rect2) -> bool: return r.intersects(rn)):
			continue
		occupes.append(rn)
		for t in range(lignes.size()):
			var ici: Vector2 = pos + Vector2(4, -4 + 15 * t)
			draw_string_outline(_police, ici, lignes[t], HORIZONTAL_ALIGNMENT_LEFT, -1, 13, 4, Color(0, 0, 0, 0.85))
			draw_string(_police, ici, lignes[t], HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(1, 1, 1))
	# points de départ des édifices : un losange blanc cerclé de noir, et leur nom
	for dep in _departs():
		var pd: Vector2 = _carte(Vector2((dep[0] as Vector3).x, (dep[0] as Vector3).z), c, o)
		if not Rect2(Vector2.ZERO, TAILLE).has_point(pd):
			continue
		var lo: PackedVector2Array = PackedVector2Array([pd + Vector2(0, -7), pd + Vector2(7, 0), pd + Vector2(0, 7), pd + Vector2(-7, 0)])
		draw_colored_polygon(lo, Color(1, 1, 1))
		for i in range(4):
			HUD.segment(self, lo[i], lo[(i + 1) % 4], Color(0, 0, 0), 1.5)
		draw_string_outline(_police, pd + Vector2(10, 4), String(dep[2]), HORIZONTAL_ALIGNMENT_LEFT, -1, 12, 4, Color(0, 0, 0, 0.9))
		draw_string(_police, pd + Vector2(10, 4), String(dep[2]), HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(1, 1, 1))
	# arrêts de train : le même losange, plus petit, sur le quai (cliquable : on y arrive debout) ; leur nom est écrit
	# avec la voie, de près
	for dep in _departs_trains():
		var pt: Vector2 = _carte(Vector2((dep[0] as Vector3).x, (dep[0] as Vector3).z), c, o)
		if not Rect2(Vector2.ZERO, TAILLE).has_point(pt):
			continue
		var lt: PackedVector2Array = PackedVector2Array([pt + Vector2(0, -5.5), pt + Vector2(5.5, 0), pt + Vector2(0, 5.5), pt + Vector2(-5.5, 0)])
		draw_colored_polygon(lt, Color(1, 1, 1))
		for i in range(4):
			HUD.segment(self, lt[i], lt[(i + 1) % 4], Color(0, 0, 0), 1.5)
	# le skieur : flèche dans sa direction (avant = −z local), à sa place sur
	# la carte déplacée ; hors cadre, un repère sur le bord montre où il est
	var cap: float = skieur._visuel.global_rotation.y if skieur.get("_visuel") != null else 0.0
	# (dans une dameuse : celui de la machine, pas du skieur resté comme il est monté ; 01/01/2027)
	if cap_dameuse != INF:
		cap = cap_dameuse
	var av: Vector2 = Vector2(-sin(cap), -cos(cap))
	var dr: Vector2 = Vector2(-av.y, av.x)
	var ps: Vector2 = _carte(Vector2(p.x, p.z), c, o)
	var cadre: Rect2 = Rect2(Vector2.ZERO, TAILLE).grow(-12.0)
	if cadre.has_point(ps):
		var fl: PackedVector2Array = PackedVector2Array([ps + av * 11.0, ps - av * 7.0 + dr * 7.0,
			ps - av * 3.0, ps - av * 7.0 - dr * 7.0])
		draw_colored_polygon(fl, Color(1.0, 0.25, 0.15, 1.0))
		for i in range(4):
			HUD.segment(self, fl[i], fl[(i + 1) % 4], Color(1, 1, 1), 1.5)
	else:
		var u: Vector2 = (ps - o).normalized()
		var k: float = minf(absf(cadre.size.x * 0.5 / maxf(absf(u.x), 1e-4)),
			absf(cadre.size.y * 0.5 / maxf(absf(u.y), 1e-4)))
		var q: Vector2 = o + u * k
		var n: Vector2 = Vector2(-u.y, u.x)
		var tri: PackedVector2Array = PackedVector2Array([q + u * 8.0, q - u * 6.0 + n * 7.0, q - u * 6.0 - n * 7.0])
		draw_colored_polygon(tri, Color(1.0, 0.25, 0.15, 1.0))
		for i in range(3):
			HUD.segment(self, tri[i], tri[(i + 1) % 3], Color(1, 1, 1), 1.5)
	# les autres joueurs du salon (mode réseau), par-dessus tout : flèche à leur couleur dans leur direction, cerclée
	# de noir, leur nom ; hors cadre, un repère à leur couleur sur le bord
	_dessiner_joueurs(c, o)
	# pistes fermées : disque rouge barré de blanc au milieu du tronçon ; avis du dernier changement
	var fermees: Dictionary = domaine.pistes_fermees()
	for k in fermees:
		var pts: PackedVector2Array = domaine._axes[k]
		if pts.size() < 2 or not (domaine._cadres[k] as Rect2).intersects(vue):
			continue
		var a: Vector2 = _carte(pts[pts.size() / 2], c, o)
		draw_circle(a, 7.0, Color(1, 1, 1))
		draw_circle(a, 6.0, Color(0.80, 0.07, 0.07))
		draw_rect(Rect2(a - Vector2(4, 1.5), Vector2(8, 3)), Color(1, 1, 1))
	if _avis != "" and Time.get_ticks_msec() - _t_avis < 3000:
		draw_string_outline(_police, Vector2(10, TAILLE.y - 32), _avis, HORIZONTAL_ALIGNMENT_LEFT, TAILLE.x - 20, 13, 4, Color(0, 0, 0, 0.9))
		draw_string(_police, Vector2(10, TAILLE.y - 32), _avis, HORIZONTAL_ALIGNMENT_LEFT, TAILLE.x - 20, 13, Color(1, 1, 1))
	# échelle
	var m: float = 100.0
	for cand in [50.0, 100.0, 200.0, 500.0, 1000.0, 2000.0, 5000.0]:
		m = cand
		if cand * echelle > 60.0:
			break
	var y: float = TAILLE.y - 12.0
	HUD.segment(self, Vector2(10, y), Vector2(10 + m * echelle, y), Color(1, 1, 1, 0.9), 2.0)
	draw_string(_police, Vector2(10, y - 5), ("%d m" % m) if m < 1000.0 else ("%d km" % int(m / 1000.0)),
		HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(1, 1, 1, 0.9))
	draw_string(_police, Vector2(TAILLE.x * 0.5 - 4, 16), "N", HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color(1, 1, 1, 0.9))
	# légende de la haute montagne, quand l'un de ses tracés est dans la vue
	for k in range(mini(_cadres_hm.size(), 4096)):
		if (_cadres_hm[k] as Rect2).intersects(vue):
			draw_rect(Rect2(4, 22, 262, 30 if not PistesPlus.glaciers().is_empty() else 15), Color(0.08, 0.09, 0.11, 0.85))
			draw_rect(Rect2(8, 26, 14, 6), Color(0.13, 0.12, 0.12, 0.95))
			draw_dashed_line(Vector2(8, 26), Vector2(22, 26), ORANGE_HM, 1.5, 2.0)
			draw_dashed_line(Vector2(8, 32), Vector2(22, 32), ORANGE_HM, 1.5, 2.0)
			draw_string_outline(_police, Vector2(26, 33), LEGENDE_HM, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, 3, Color(0, 0, 0, 0.9))
			draw_string(_police, Vector2(26, 33), LEGENDE_HM, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, ORANGE_HM)
			if not PistesPlus.glaciers().is_empty():
				draw_rect(Rect2(8, 38, 14, 9), Color(BLEU_GLACIER, 0.75))
				draw_string_outline(_police, Vector2(26, 47), LEGENDE_GLACIER, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, 3, Color(0, 0, 0, 0.9))
				draw_string(_police, Vector2(26, 47), LEGENDE_GLACIER, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(0.7, 0.9, 1.0))
			break


func _dessiner_joueurs(c: Vector2, o: Vector2) -> void:
	var cadre: Rect2 = Rect2(Vector2.ZERO, TAILLE).grow(-12.0)
	for dj in distants:
		var dp: Vector2 = _carte(dj[0], c, o)
		var col: Color = dj[1]
		var nom: String = String(dj[2])
		if cadre.has_point(dp):
			var cap: float = float(dj[3]) if (dj as Array).size() > 3 else 0.0
			var av: Vector2 = Vector2(-sin(cap), -cos(cap))
			var dr: Vector2 = Vector2(-av.y, av.x)
			HUD.disque(self, dp, 9.0, Color(0, 0, 0, 0.9))
			var fl: PackedVector2Array = PackedVector2Array([dp + av * 8.0, dp - av * 5.0 + dr * 5.5,
				dp - av * 2.0, dp - av * 5.0 - dr * 5.5])
			draw_colored_polygon(fl, col.lerp(Color.WHITE, 0.15))
			draw_string_outline(_police, dp + Vector2(10, -6), nom, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, 4, Color(0, 0, 0, 0.9))
			draw_string(_police, dp + Vector2(10, -6), nom, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, col.lerp(Color.WHITE, 0.5))
		else:
			var u: Vector2 = (dp - o).normalized()
			var k: float = minf(absf(cadre.size.x * 0.5 / maxf(absf(u.x), 1e-4)),
				absf(cadre.size.y * 0.5 / maxf(absf(u.y), 1e-4)))
			var q: Vector2 = o + u * k
			var n: Vector2 = Vector2(-u.y, u.x)
			var tri: PackedVector2Array = PackedVector2Array([q + u * 7.0, q - u * 5.0 + n * 6.0, q - u * 5.0 - n * 6.0])
			draw_colored_polygon(tri, col)
			for i in range(3):
				HUD.segment(self, tri[i], tri[(i + 1) % 3], Color(0, 0, 0, 0.9), 1.5)
			var tq: Vector2 = q - u * 16.0 + Vector2(-12, 4)
			draw_string_outline(_police, tq, nom, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, 3, Color(0, 0, 0, 0.9))
			draw_string(_police, tq, nom, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, col.lerp(Color.WHITE, 0.5))
