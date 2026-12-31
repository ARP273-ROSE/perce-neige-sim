extends Node3D
## Panneau lumineux de plan des pistes (25 et 26/12/2026, point 9 bis ; d'après une photo d'un grand panneau à pieds
## gainés de rouge, jamais copiée). Un grand panneau sur deux poteaux à boudins rouges, posé près des gares de départ
## les plus fréquentées du domaine, hors des pistes, des gares, des files d'attente, des bâtiments et des arbres.
##  - Le plan est DESSINÉ ICI depuis nos pistes (DomaineSkiable._axes) et nos remontées, sur un fond de relief ombré
##    calculé depuis notre relief. Aucun plan de station n'est copié. Aucun logo, aucune marque, aucun nom d'exploitant.
##  - PLAN PAR SECTEUR : sur un grand domaine, chaque panneau montre les quelques kilomètres autour de lui (pistes
##    épaisses, noms lisibles à 3 m), avec le plan d'ensemble en médaillon ; un petit domaine tient en entier.
##  - Un voyant vert ou rouge par remontée (à sa gare de départ, avec son numéro) et par piste nommée, et la liste
##    « ouvert / fermé » sur le côté (le secteur d'abord) ; bandeau à diodes en haut avec les comptes du domaine.
##    Tapis, fils neige, funiculaire et trains de la station sont dans la liste et sur le plan.
##  - ÉTAT : celui du jeu. Pistes : DomaineSkiable.piste_fermee. Remontées : hors service (panne grave de
##    ExploitationRemontee) ou fermée par réglage (`fermer_remontee`, `--remontees-fermees=Nom;Nom`). Hors des heures
##    d'exploitation du jeu (OccupationRemontees.OUVERTURE … FERMETURE, les mêmes pour toutes les lignes : le jeu n'a
##    pas d'horaire par remontée), tout est affiché fermé. RÉGLAGE SIMPLE, à remplacer par de vrais horaires.
##    `remontee_fermee` est statique : le tableau des cabanes de téléski (CabanesRemontees.Tableau) lit le même état.
##  - Source réelle plus tard : il faudrait, par station, une table « nom de remontée ou de piste → ouvert / fermé »
##    (et les horaires par remontée), lue hors de la boucle de jeu puis passée à `fermer_remontee` et à
##    `DomaineSkiable.fermer_piste` ; le panneau suit sans autre changement. Rien n'est lu en ligne ici.
## Fluidité : une texture par panneau, mais seulement pour ceux qui sont à portée de la caméra (rendue en s'éloignant) ;
## dessinée dans un SubViewport en « une fois », relue en image à mipmaps puis laissée telle quelle ; redessinée
## seulement quand l'état change (comparé une fois par seconde). Pas de collision. Toutes les cotes sont ESTIMÉES.

const TEX: Vector2i = Vector2i(2048, 1344)
const L_ECRAN: float = 4.20            # largeur de l'écran (ESTIMÉ)
const H_ECRAN: float = 4.20 * 1344.0 / 2048.0
const Y_BAS: float = 1.15              # bas de l'écran au-dessus du sol (ESTIMÉ)
const D_POTEAU: float = 0.16           # (ESTIMÉ)
const D_BOUDIN: float = 0.50           # (ESTIMÉ)
const H_BOUDIN: float = 1.90           # (ESTIMÉ)
const EP_CAISSON: float = 0.14         # (ESTIMÉ)
const PORTEE: float = 420.0
const PORTEE_SUIVI: float = 450.0      # l'état n'est comparé, et la texture gardée, que pour un panneau à cette distance
const MAX_PANNEAUX: int = 8
const ECART_PANNEAUX: float = 450.0    # pas deux panneaux à moins de cette distance
# gardes des emplacements (toutes ESTIMÉES), dans le repère d'une ligne : le long de l'axe et en travers
const GARDE_AXE: float = 9.0           # en travers de l'axe d'une remontée
const GARDE_GARE_X: float = 22.0       # demi-largeur d'une gare (quai, chalet ou cabane sur le côté)
const GARDE_GARE_L: float = 24.0       # … et sa demi-longueur
const GARDE_FILE_X: float = 8.0        # demi-largeur de la file d'attente, derrière la gare de départ
const GARDE_FILE: float = 45.0         # … et sa longueur
const GARDE_SORTIE: float = 30.0       # dégagement devant la gare d'arrivée
const GARDE_BATI: float = 5.0          # d'un mur de bâtiment
const GARDE_PISTE: float = 5.0         # du bord d'une piste
const GARDE_TRONC: float = 3.5         # d'un tronc
const GARDE_EDIFICE: float = 18.0      # du point d'un édifice de la station
const BANDE: int = 150                 # bandeau à diodes (px)
const MARGE: int = 24
const L_PLAN: int = 1180
const ECH_SECTEUR: float = 0.42        # px par mètre d'un plan de secteur : 2,8 km de large (ESTIMÉ)
const ECH_MAX: float = 1.6             # un tout petit domaine n'est pas agrandi au-delà
const MED: Vector2 = Vector2(330, 250) # place du médaillon d'ensemble (px)
const VERT: Color = Color(0.10, 0.78, 0.20)
const ROUGE: Color = Color(0.92, 0.08, 0.08)
const JAUNE: Color = Color(1.0, 0.68, 0.05)   # remontée en fermeture
const AMBRE: Color = Color(1.0, 0.70, 0.10)
const ROSE: Color = Color(0.95, 0.10, 0.55)
const HORS_RELIEF: Color = Color(0.72, 0.78, 0.86)

static var remontees_fermees: Dictionary = {} # nom de remontée en minuscules → vrai (réglage)

var dom: DomaineSkiable
var dir: RefCounted
var panneaux: Array = []               # [nœud, pied (Vector3), face (x, z), données du panneau]
var revision: int = 0                  # nombre de changements d'état pris en compte
var dessins: int = 0                   # nombre de dessins d'une texture
var signature: String = ""             # état du jeu (noms fermés)
var n_pistes: int = 0
var n_pistes_fermees: int = 0
var n_remontees: int = 0
var n_remontees_fermees: int = 0
var empreinte: int = 0                 # de la dernière image relue (0 sans écran)
var revu: bool = false                 # emplacements revus une fois les bâtiments du décor lus
var epingle: int = -1                  # panneau tenu « à portée » quelle que soit la caméra (bancs)
var par_secteur: bool = false
var _vp: SubViewport = null
var _dessin: Dessin = null
var _pistes: Array = []                # [nom affiché, couleur, milieu (monde), indices des tronçons, longueur]
var _fixes: Array = []                 # lignes des données : [débit, aval, amont]
var _emprise: Rect2 = Rect2()          # des pistes et des remontées (monde)
var _ech_tout: float = 0.1             # px par mètre du domaine entier dans le cadre du plan
var _relief_ens: ImageTexture = null
var _lp: Array = []                    # [nom, couleur, milieu, fermée, tronçons]
var _lr: Array = []                    # [nom, numéro, départ, fermée, arrivée, axe, genre, plus, ligne]
var _reseau_cle: int = 0
var _reseau_vu: Array = []
var _file: Array = []                  # panneaux à dessiner
var _attente: bool = false
var _t: float = 0.0
var _age: float = 0.0
var _n_noeuds: int = 0


func _ready() -> void:
	set_process(false)


static func _rect_plan() -> Rect2:
	return Rect2(MARGE, BANDE + MARGE, L_PLAN, TEX.y - BANDE - 2 * MARGE)


func construire(d: DomaineSkiable, directions: RefCounted) -> void:
	dom = d
	dir = directions
	# (le même dictionnaire que OccupationRemontees.fermees : une remontée fermée ici n'embarque plus personne)
	remontees_fermees = OccupationRemontees.fermees
	remontees_fermees.clear()
	_lister_pistes()
	_fixes.clear()
	for D in RemonteesDonnees.LIGNES:
		var a: Vector2 = RemonteesDomaine.monde(float(D["aval"][0]), float(D["aval"][1]))
		var b: Vector2 = RemonteesDomaine.monde(float(D["amont"][0]), float(D["amont"][1]))
		_fixes.append([float(D.get("debit", 0.0)) + a.distance_to(b) * 0.001, a, b])
	_cadrer()
	var places: Array = _placer()
	if places.is_empty():
		print("[PlanPistes] aucun emplacement de panneau")
		return
	for pl in places:
		panneaux.append(_poser(pl[0], pl[1], pl[2], pl[3]))
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--remontees-fermees="):
			for nom in a.trim_prefix("--remontees-fermees=").split(";", false):
				fermer_remontee(nom, true)
	print("[PlanPistes] %d panneaux, %d pistes nommées, %s (%.3f px/m), domaine de %.1f × %.1f km" % [panneaux.size(), _pistes.size(),
		"plans par secteur" if par_secteur else "plan du domaine entier", ECH_SECTEUR if par_secteur else minf(_ech_tout, ECH_MAX),
		_emprise.size.x * 0.001, _emprise.size.y * 0.001])
	set_process(true)


func _process(delta: float) -> void:
	_age += delta
	_t -= delta
	if _t > 0.0:
		return
	_t = 1.0
	if not revu and not _attente and (_age > 90.0 or _decor_pret()):
		for k in range(panneaux.size() - 1, -1, -1):
			_revoir(k)
		revu = true
	suivre_etat()


## Ferme ou rouvre une remontée par son nom (réglage ; en plus des pannes graves et des heures d'exploitation).
func fermer_remontee(nom: String, ferme: bool = true) -> void:
	var cle: String = nom.strip_edges().to_lower()
	remontees_fermees = OccupationRemontees.fermees
	if ferme:
		remontees_fermees[cle] = true
	else:
		remontees_fermees.erase(cle)


## Heures d'exploitation du jeu (les mêmes pour tout le domaine).
static func exploitation_ouverte() -> bool:
	var h: float = OccupationRemontees.heure()
	return h >= OccupationRemontees.OUVERTURE and h <= OccupationRemontees.FERMETURE


## L'état d'une remontée, pour les panneaux comme pour les tableaux des cabanes.
static func remontee_fermee(lg: LigneRemontee) -> bool:
	return etat_remontee(lg) != OccupationRemontees.OUVERTE


## OUVERTE, FERMEE ou EN_FERMETURE (OccupationRemontees).
static func etat_remontee(lg: LigneRemontee) -> int:
	var e: int = OccupationRemontees.etat_public(lg)
	if e == OccupationRemontees.OUVERTE and (not exploitation_ouverte() or lg._exploit != null and lg._exploit.hors_service()):
		return OccupationRemontees.FERMEE
	return e


func _principal() -> Node:
	var n: Node = dom.get_parent()
	while n != null:
		if "remontees" in n:
			return n
		n = n.get_parent()
	return null


## Tout ce qui transporte : lignes (triées par nom, numérotées), tapis et fils neige, funiculaire, trains. Refait
## seulement quand le réseau change (une ligne lointaine remplacée par la ligne construite, les trains posés).
func _reseau() -> Array:
	var m: Node = _principal()
	if m == null:
		return _reseau_vu
	var rm: Node = m.get("remontees")
	var ids: Array = []
	var lignes: Array = []
	var tapis: Array = []
	if rm != null:
		for e in rm.get("lignes"):
			lignes.append(e[0])
			ids.append((e[0] as Object).get_instance_id())
		for t in rm.get_children():
			if t is TapisRoulant or t is FilNeige:
				tapis.append(t)
	var trains: Node = m.get_node_or_null("Trains")
	var tr_pret: bool = trains != null and bool(trains.get("pret")) and trains.has_method("traces_carte")
	var tun: Variant = m.get("tunnel")
	var cle: int = hash([ids, tapis.size(), tr_pret, tun != null])
	if cle == _reseau_cle:
		return _reseau_vu
	_reseau_cle = cle
	var out: Array = []
	lignes.sort_custom(func(a: LigneRemontee, b: LigneRemontee) -> bool: return a.nom_ligne.naturalnocasecmp_to(b.nom_ligne) < 0)
	var funi_vu: bool = false
	for lg0 in lignes:
		var lg: LigneRemontee = lg0
		var xf: Transform3D = lg.global_transform
		var b: Vector3 = xf * Vector3(0, 0, -lg.longueur_h())
		var axe: PackedVector2Array = PackedVector2Array()
		for q in RemonteesDomaine._axe_plan(lg):
			axe.append(Vector2(q.x, q.y))
		if axe.size() < 2:
			axe = PackedVector2Array([Vector2(xf.origin.x, xf.origin.z), Vector2(b.x, b.z)])
		funi_vu = funi_vu or lg.nom_ligne.to_lower().begins_with("funi")
		out.append([lg.nom_ligne, 0, Vector2(xf.origin.x, xf.origin.z), false, Vector2(b.x, b.z), axe, 0, null, lg])
	for t in tapis:
		out.append([String(t.get("nom")), 0, t.get("a"), false, t.get("b"), PackedVector2Array([t.get("a"), t.get("b")]), 1, null, null])
	if tun != null and not funi_vu:
		var trace: PackedVector2Array = PackedVector2Array()
		var s: float = 0.0
		while s < PNConstants.LENGTH:
			var o: Vector3 = tun.transform_at(s).origin
			trace.append(Vector2(o.x, o.z))
			s += 25.0
		var o1: Vector3 = tun.transform_at(PNConstants.LENGTH).origin
		trace.append(Vector2(o1.x, o1.z))
		out.append(["Funiculaire", 0, trace[0], false, trace[trace.size() - 1], trace, 2, null, null])
	if tr_pret:
		for tr in trains.traces_carte():
			var tp: PackedVector2Array = tr[0]
			if tp.size() < 2:
				continue
			var nom: String = String(tr[1])
			out.append([nom if nom != "" else "Train", 0, tp[0], false, tp[tp.size() - 1], tp, 3, [tr[2], tr[3] if (tr as Array).size() > 3 else []], null])
	for k in range(out.size()):
		out[k][1] = k + 1
	_reseau_vu = out
	return out


## Compare l'état du jeu à celui de chaque panneau à portée ; ne redessine que ce qui a changé.
func suivre_etat() -> void:
	if panneaux.is_empty() or dom == null or dom._abandon:
		return
	var cam: Camera3D = get_viewport().get_camera_3d()
	var actifs: Array = []
	for k in range(panneaux.size() - 1, -1, -1):
		var e: Array = panneaux[k]
		var D: Dictionary = e[3]
		var d2: float = INF if cam == null else (e[1] as Vector3).distance_squared_to(cam.global_position)
		if k == epingle or d2 < PORTEE_SUIVI * PORTEE_SUIVI:
			# (les arbres ne sont connus qu'à l'approche : revu pendant les premières secondes, pas sous le nez du joueur)
			if revu and not _attente and int(D["vus"]) < 12 and (k == epingle or d2 > 60.0 * 60.0):
				D["vus"] = int(D["vus"]) + 1
				_revoir(k)
		elif D["tex"] != null and d2 > PORTEE_SUIVI * PORTEE_SUIVI * 1.7 and not _attente:
			D["tex"] = null
			D["sig"] = ""
			D["vus"] = 0
			(D["mat"] as StandardMaterial3D).albedo_texture = null
			(D["mat"] as StandardMaterial3D).albedo_color = Color(0.10, 0.11, 0.13)
	for k in range(panneaux.size()):
		var d2: float = INF if cam == null else (panneaux[k][1] as Vector3).distance_squared_to(cam.global_position)
		if k == epingle or d2 < PORTEE_SUIVI * PORTEE_SUIVI:
			actifs.append(panneaux[k])
	if actifs.is_empty():
		return
	_etat()
	for e in actifs:
		if String(e[3]["sig"]) != signature and not _file.has(e):
			_file.append(e)
	if not _file.is_empty() and not _attente:
		_vider_file()


func _etat() -> void:
	var ouvert: bool = exploitation_ouverte()
	var lp: Array = []
	var lr: Array = []
	var sig: PackedStringArray = PackedStringArray()
	var nf: int = 0
	for e in _pistes:
		var f: bool = not ouvert
		for i in e[3]:
			f = f or dom.piste_fermee(i)
		lp.append([e[0], e[1], e[2], f, e[3]])
		if f:
			nf += 1
			sig.append(e[0])
	var nrf: int = 0
	for r0 in _reseau():
		var r: Array = (r0 as Array).duplicate()
		var f: int = int(not ouvert or remontees_fermees.has(String(r[0]).to_lower()))
		if r[8] != null and is_instance_valid(r[8]):
			f = etat_remontee(r[8])
		r[3] = f
		lr.append(r)
		if f != 0:
			nrf += 1
			sig.append("r%d:%s" % [f, r[0]])
	var s: String = "%d|%d|%d|%s" % [lp.size(), lr.size(), _reseau_cle, "|".join(sig)]
	if s == signature:
		return
	signature = s
	revision += 1
	n_pistes = lp.size()
	n_pistes_fermees = nf
	n_remontees = lr.size()
	n_remontees_fermees = nrf
	_lp = lp
	_lr = lr


func _vider_file() -> void:
	_attente = true
	while not _file.is_empty():
		var e: Array = _file.pop_front()
		if not is_instance_valid(e[0]):
			continue
		var D: Dictionary = e[3]
		if D["relief"] == null:
			D["relief"] = await _relief(D["centre"], float(D["echelle"]), _rect_plan().size, "secteur")
		if not is_inside_tree() or dom._abandon:
			return
		if par_secteur and _relief_ens == null:
			var ms: float = minf(MED.x / _emprise.size.x, MED.y / _emprise.size.y)
			_relief_ens = await _relief(_emprise.get_center(), ms, _emprise.size * ms, "ensemble")
			if not is_inside_tree() or dom._abandon:
				return
		if is_instance_valid(e[0]):
			await _dessiner(e)
		if not is_inside_tree():
			return
	_attente = false


func _dessiner(e: Array) -> void:
	var D: Dictionary = e[3]
	if _vp == null:
		_vp = SubViewport.new()
		_vp.name = "PlanPistesTexture"
		_vp.size = TEX
		_vp.disable_3d = true
		_vp.transparent_bg = false
		_vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
		add_child(_vp)
		_dessin = Dessin.new()
		_dessin.size = Vector2(TEX)
		_vp.add_child(_dessin)
	_dessin.relief = D["relief"]
	_dessin.centre = D["centre"]
	_dessin.echelle = float(D["echelle"])
	_dessin.ici = Vector2((e[1] as Vector3).x, (e[1] as Vector3).z)
	_dessin.secteur = par_secteur
	_dessin.emprise = _emprise
	_dessin.relief_ens = _relief_ens
	_dessin.axes = dom._axes
	_dessin.pistes = _lp
	_dessin.reseau = _lr
	_dessin.titre = DonneesStation.nom_station
	_dessin.queue_redraw()
	D["sig"] = signature
	_vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	dessins += 1
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	if not is_instance_valid(_vp) or not is_instance_valid(e[0]):
		return
	var img: Image = _vp.get_texture().get_image()
	if img == null or img.is_empty():
		return                                   # (sans écran : pas d'image, l'état reste suivi)
	img.convert(Image.FORMAT_RGB8)
	if epingle < 0 or (epingle < panneaux.size() and panneaux[epingle] == e):
		empreinte = hash(img.get_data())
	img.generate_mipmaps()
	var mat: StandardMaterial3D = D["mat"]
	if D["tex"] == null:
		D["tex"] = ImageTexture.create_from_image(img)
		mat.albedo_texture = D["tex"]
		mat.albedo_color = Color(1, 1, 1)
	else:
		(D["tex"] as ImageTexture).update(img)


# --- données fixes ---------------------------------------------------------------------------------------------------

func _lister_pistes() -> void:
	var par_nom: Dictionary = {}
	for k in range(dom._axes.size()):
		var brut: String = String(PistesDonnees.PISTES[k][0])
		# (haute montagne : ni ouverte ni fermée par la station, donc pas dans sa liste)
		if brut == "" or int(PistesDonnees.PISTES[k][1]) == PistesDonnees.HAUTE_MONTAGNE:
			continue
		var nom: String = DomaineSkiable.nom_affiche(brut)
		var pts: PackedVector2Array = dom._axes[k]
		if pts.is_empty():
			continue
		var long: float = 0.0
		for i in range(1, pts.size()):
			long += pts[i].distance_to(pts[i - 1])
		if not par_nom.has(nom):
			par_nom[nom] = [nom, int(PistesDonnees.PISTES[k][1]), pts[pts.size() / 2], [k], long]
		else:
			var e: Array = par_nom[nom]
			(e[3] as Array).append(k)
			if long > float(e[4]):
				e[4] = long
				e[2] = pts[pts.size() / 2]
	var noms: Array = par_nom.keys()
	noms.sort_custom(func(a: String, b: String) -> bool: return a.naturalnocasecmp_to(b) < 0)
	_pistes.clear()
	for n in noms:
		_pistes.append(par_nom[n])


## L'emprise : les pistes et les remontées, pas tout le relief. Un grand domaine passe en plans par secteur.
func _cadrer() -> void:
	var e: Rect2 = Rect2()
	var vu: bool = false
	for k in range(dom._axes.size()):
		if int(PistesDonnees.PISTES[k][1]) == PistesDonnees.HAUTE_MONTAGNE:
			continue
		for q in dom._axes[k]:
			e = e.expand(q) if vu else Rect2(q, Vector2.ZERO)
			vu = true
	for f in _fixes:
		for q in [f[1], f[2]]:
			e = e.expand(q) if vu else Rect2(q, Vector2.ZERO)
			vu = true
	e = e.grow(250.0)
	_emprise = e
	var r: Rect2 = _rect_plan()
	_ech_tout = minf(r.size.x / maxf(e.size.x, 1.0), r.size.y / maxf(e.size.y, 1.0))
	par_secteur = _ech_tout < ECH_SECTEUR * 0.8


## Centre et échelle du plan d'un panneau posé en `p` : le secteur autour de lui, sans déborder de l'emprise.
func _cadre_de(p: Vector2) -> Array:
	if not par_secteur:
		return [_emprise.get_center(), minf(_ech_tout, ECH_MAX)]
	var demi: Vector2 = _rect_plan().size * 0.5 / ECH_SECTEUR
	var c: Vector2 = _emprise.get_center()
	if _emprise.size.x > demi.x * 2.0:
		c.x = clampf(p.x, _emprise.position.x + demi.x, _emprise.end.x - demi.x)
	if _emprise.size.y > demi.y * 2.0:
		c.y = clampf(p.y, _emprise.position.y + demi.y, _emprise.end.y - demi.y)
	# recentré sur ce que le secteur contient (un panneau en bord de domaine ne montre pas une moitié vide), le panneau
	# restant à plus de 15 % des bords
	var vue: Rect2 = Rect2(c - demi, demi * 2.0)
	var bb: Rect2 = Rect2()
	var vu: bool = false
	for k in range(dom._axes.size()):
		if int(PistesDonnees.PISTES[k][1]) == PistesDonnees.HAUTE_MONTAGNE:
			continue
		for q in dom._axes[k]:
			if vue.has_point(q):
				bb = bb.expand(q) if vu else Rect2(q, Vector2.ZERO)
				vu = true
	for f in _fixes:
		for q in [f[1], f[2]]:
			if vue.has_point(q):
				bb = bb.expand(q) if vu else Rect2(q, Vector2.ZERO)
				vu = true
	if vu:
		var cb: Vector2 = bb.get_center()
		c = Vector2(clampf(cb.x, p.x - demi.x * 0.7, p.x + demi.x * 0.7), clampf(cb.y, p.y - demi.y * 0.7, p.y + demi.y * 0.7))
	return [c, ECH_SECTEUR]


## Fond d'un plan : notre relief ombré (lumière du nord-ouest), un point tous les 4 px, calculé par tranches de 4 ms.
## Hors de notre relief : un aplat (borné au bord, le relief y était étiré en stries verticales).
func _relief(c: Vector2, ech: float, taille: Vector2, quoi: String) -> ImageTexture:
	const PAS: int = 4
	var w: int = maxi(int(taille.x) / PAS, 2)
	var h: int = maxi(int(taille.y) / PAS, 2)
	var m: float = float(PAS) / ech
	var o: Vector2 = c - taille * 0.5 / ech
	var bord: float = maxf(m, 30.0)
	var x0: float = minf(ReliefDonnees.X_OUEST, ReliefDonnees.X_EST) + bord
	var x1: float = maxf(ReliefDonnees.X_OUEST, ReliefDonnees.X_EST) - bord
	var z0: float = minf(ReliefDonnees.Z_NORD, ReliefDonnees.Z_SUD) + bord
	var z1: float = maxf(ReliefDonnees.Z_NORD, ReliefDonnees.Z_SUD) - bord
	var alt: PackedFloat32Array = PackedFloat32Array()
	alt.resize((w + 1) * (h + 1))
	var hors: int = 0
	var t0: int = Time.get_ticks_msec()
	for j in range(h + 1):
		for i in range(w + 1):
			var q: Vector2 = o + Vector2(i, j) * m
			if (q.x < x0 or q.x > x1 or q.y < z0 or q.y > z1) and not _dans_une_piece(q):
				alt[j * (w + 1) + i] = NAN
				hors += 1
			else:
				alt[j * (w + 1) + i] = dir._sol(q)
		if Time.get_ticks_msec() - t0 > 4:
			await get_tree().process_frame
			if not is_inside_tree() or dom._abandon:
				return null
			t0 = Time.get_ticks_msec()
	var img: Image = Image.create_empty(w, h, false, Image.FORMAT_RGB8)
	var lum: Vector3 = Vector3(-0.55, 0.62, -0.55).normalized()
	for j in range(h):
		for i in range(w):
			var a: float = alt[j * (w + 1) + i]
			var ax: float = alt[j * (w + 1) + i + 1]
			var az: float = alt[(j + 1) * (w + 1) + i]
			if is_nan(a) or is_nan(ax) or is_nan(az):
				img.set_pixel(i, j, HORS_RELIEF)
				continue
			var n: Vector3 = Vector3(a - ax, m, a - az).normalized()
			var s: float = clampf(n.dot(lum) * 1.25, 0.0, 1.0)
			img.set_pixel(i, j, Color(0.50, 0.60, 0.74).lerp(Color(1.0, 1.0, 1.0), s))
	if hors > 0:
		print("[PlanPistes] fond de relief (%s) : %d %% hors de notre relief, en aplat" % [quoi, hors * 100 / ((w + 1) * (h + 1))])
	return ImageTexture.create_from_image(img)


## Hors du relief principal : dans une des pièces de relief ajoutées (grands domaines) ?
func _dans_une_piece(q: Vector2) -> bool:
	var r: ReliefBuilder = dom.relief
	if r == null or not r.has_method("_pieces_case"):
		return false
	for k in r._pieces_case(q.x, q.y):
		if (r._pieces[k][0] as Rect2).has_point(q):
			return true
	return false


# --- emplacements ----------------------------------------------------------------------------------------------------

## [pied (x, z), face (x, z), gare (x, z), sens de la ligne] près des gares de départ les plus fréquentées.
func _placer() -> Array:
	var ordre: Array = _fixes.duplicate()
	ordre.sort_custom(func(x: Array, y: Array) -> bool: return float(x[0]) > float(y[0]))
	var out: Array = []
	for e in ordre:
		# (un panneau pour quatre remontées, huit au plus : un petit domaine n'en est pas couvert)
		if out.size() >= clampi(ceili(_fixes.size() / 4.0), 1, MAX_PANNEAUX):
			break
		var a: Vector2 = e[1]
		var proche: bool = false
		for o in out:
			proche = proche or (o[2] as Vector2).distance_to(a) < ECART_PANNEAUX
		if proche or a.distance_to(e[2]) < 1.0:
			continue
		var d: Vector2 = ((e[2] as Vector2) - a).normalized()
		var pose: Array = _chercher(a, d, false)
		if not pose.is_empty():
			out.append([pose[0], pose[1], a, d])
	return out


## Un emplacement libre à côté de la gare `a` (ligne vers `d`) : sur le côté, tourné vers l'arrivée des skieurs.
func _chercher(a: Vector2, d: Vector2, complet: bool) -> Array:
	for r in [24.0, 28.0, 33.0, 39.0, 46.0, 54.0]:
		for ang in [100.0, -100.0, 125.0, -125.0, 75.0, -75.0, 150.0, -150.0]:
			var p: Vector2 = a + d.rotated(deg_to_rad(ang)) * r
			var face: Vector2 = ((a - d * 12.0) - p).normalized()
			if _libre(p, face, complet):
				return [p, face]
	return []


## `complet` : avec ce qui n'est connu qu'en jeu (tapis, trains, édifices, bâtiments du décor, arbres).
func _libre(p: Vector2, face: Vector2, complet: bool) -> bool:
	var t: Vector2 = face.orthogonal()
	var demi: float = L_ECRAN * 0.5 + 0.4
	# (les deux derniers : là où l'on se tient, et la vue dégagée un peu plus loin)
	var pts: Array = [p - t * demi, p, p + t * demi, p + face * 3.0, p + face * 7.0]
	for k in range(4):
		var q: Vector2 = pts[k]
		if k < 3:
			# (à GARDE_PISTE du bord d'une piste : ses jalons et ses balises sont sur ce bord)
			for ec in [Vector2.ZERO, face * GARDE_PISTE, face * -GARDE_PISTE, t * GARDE_PISTE * float(k - 1)]:
				if not dom.hors_piste(Vector3(q.x + ec.x, 0.0, q.y + ec.y)):
					return false
		for e in _fixes:
			var a: Vector2 = e[1]
			var long: float = a.distance_to(e[2])
			if long < 1.0:
				continue
			var d: Vector2 = ((e[2] as Vector2) - a) / long
			var z: float = (q - a).dot(d)
			var x: float = absf((q - a).dot(d.orthogonal()))
			if x < GARDE_AXE and z > -GARDE_GARE_L and z < long + GARDE_GARE_L:
				return false
			if x < GARDE_GARE_X and (absf(z) < GARDE_GARE_L or absf(z - long) < GARDE_GARE_L):
				return false
			if x < GARDE_FILE_X and ((z < 0.0 and z > -GARDE_FILE) or (z > long and z < long + GARDE_SORTIE)):
				return false
	var s: float = dir._sol(p)
	if absf(dir._sol(p + t * demi) - dir._sol(p - t * demi)) > 0.9:
		return false
	if absf(dir._sol(p + face * 4.0) - s) > 1.6:             # (on se tient devant)
		return false
	return not complet or _degage(pts)


func _decor_pret() -> bool:
	var m: Node = _principal()
	if m == null:
		return false
	var rm: Node = m.get("remontees")
	if not RemonteesDonnees.LIGNES.is_empty() and (rm == null or (rm.get("lignes") as Array).is_empty()):
		return false
	if not DecorPC.disponible():
		return true
	var dec: Node = m.get("decor")
	return dec != null and int(dec.get("_t_lecture")) > 0


func _degage(pts: Array) -> bool:
	var m: Node = _principal()
	for r in _reseau():
		if int(r[6]) == 0 and r[8] != null and is_instance_valid(r[8]):
			# (la gare telle qu'elle est construite : plus longue que la garde fixe pour les grosses lignes)
			var lg: LigneRemontee = r[8]
			var inv: Transform3D = lg.global_transform.affine_inverse()
			var long: float = lg.longueur_h()
			for q in pts.slice(0, 4):
				var l: Vector3 = inv * Vector3(q.x, lg.global_position.y, q.y)
				if absf(l.x) < GARDE_GARE_X and (absf(l.z) < lg.l_gare + 8.0 or absf(l.z + long) < lg.l_gare + 8.0):
					return false
		if int(r[6]) == 0 or int(r[6]) == 2:
			continue
		var axe: PackedVector2Array = r[5]
		for q in pts:
			for i in range(axe.size() - 1):
				if Geometry2D.get_closest_point_to_segment(q, axe[i], axe[i + 1]).distance_to(q) < GARDE_AXE:
					return false
	if m != null:
		for meth in ["departs_edifices", "departs_trains"]:
			if m.has_method(meth):
				for e in m.call(meth):
					var o: Vector3 = e[0]
					for q in pts:
						if (q as Vector2).distance_to(Vector2(o.x, o.z)) < GARDE_EDIFICE:
							return false
		var dec: Node = m.get("decor")
		if dec != null:
			var cases: Dictionary = dec.get("_cases_det")
			for k in range(pts.size()):
				var q: Vector2 = pts[k]
				var garde: float = GARDE_BATI if k < 3 else 2.0
				var c0: Vector2i = Vector2i(floori(q.x / DecorPC.CASE_DET), floori(q.y / DecorPC.CASE_DET))
				for dx in range(-1, 2):
					for dz in range(-1, 2):
						for b in cases.get(c0 + Vector2i(dx, dz), []):
							var poly: PackedVector2Array = b[0]
							if Geometry2D.is_point_in_polygon(q, poly):
								return false
							for i in range(poly.size()):
								if Geometry2D.get_closest_point_to_segment(q, poly[i], poly[(i + 1) % poly.size()]).distance_to(q) < garde:
									return false
	var fo: ReliefForet = dom.relief.fin.foret if dom.relief != null and dom.relief.fin != null else null
	if fo != null:
		for k in range(pts.size()):
			var q: Vector2 = pts[k]
			var garde: float = GARDE_TRONC if k < 3 else 1.5
			var tr: PackedFloat32Array = fo.troncs_pres(q, garde + 1.0)
			for i in range(0, tr.size() - 1, 2):
				if Vector2(tr[i], tr[i + 1]).distance_to(q) < garde:
					return false
	return true


## Revoit l'emplacement du panneau `k` avec tout ce qui est connu : déplacé près de la même gare, sinon retiré.
func _revoir(k: int) -> void:
	var e: Array = panneaux[k]
	var p: Vector2 = Vector2((e[1] as Vector3).x, (e[1] as Vector3).z)
	if _libre(p, e[2], true):
		return
	var D: Dictionary = e[3]
	var pose: Array = _chercher(D["gare"], D["sens"], true)
	(e[0] as Node).free()
	if pose.is_empty():
		panneaux.remove_at(k)
		if epingle == k:
			epingle = -1
		elif epingle > k:
			epingle -= 1
		print("[PlanPistes] panneau de %.0f, %.0f retiré (gêné, pas d'autre place près de sa gare)" % [p.x, p.y])
		return
	panneaux[k] = _poser(pose[0], pose[1], D["gare"], D["sens"])
	panneaux[k][3]["vus"] = int(D["vus"])
	print("[PlanPistes] panneau de %.0f, %.0f déplacé en %.0f, %.0f (bâtiment, arbre, tapis ou édifice)" % [p.x, p.y, pose[0].x, pose[0].y])


# --- le panneau ------------------------------------------------------------------------------------------------------

var _mats: Dictionary = {}
var _mailles: Dictionary = {}


func _mat(nom: String, c: Color, metal: float = 0.0, rug: float = 0.8) -> StandardMaterial3D:
	if not _mats.has(nom):
		var m: StandardMaterial3D = StandardMaterial3D.new()
		m.resource_name = nom
		m.albedo_color = c
		m.metallic = metal
		m.roughness = rug
		_mats[nom] = m
	return _mats[nom]


func _piece(parent: Node3D, cle: String, mesh: Mesh, mat: Material, pos: Vector3) -> MeshInstance3D:
	if not _mailles.has(cle):
		_mailles[cle] = mesh
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.mesh = _mailles[cle]
	mi.material_override = mat
	mi.position = pos
	mi.visibility_range_end = PORTEE
	parent.add_child(mi)
	return mi


func _cylindre(d: float, h: float) -> CylinderMesh:
	var c: CylinderMesh = CylinderMesh.new()
	c.top_radius = d * 0.5
	c.bottom_radius = d * 0.5
	c.height = h
	c.radial_segments = 10
	c.rings = 1
	return c


func _boite(t: Vector3) -> BoxMesh:
	var b: BoxMesh = BoxMesh.new()
	b.size = t
	return b


func _poser(p: Vector2, face: Vector2, gare: Vector2, sens: Vector2) -> Array:
	var t: Vector2 = face.orthogonal()
	var demi: float = L_ECRAN * 0.5 + D_POTEAU * 0.5 + 0.06
	var s0: float = dir._sol(p)
	var sols: Array = [dir._sol(p - t * demi), dir._sol(p + t * demi)]
	var y0: float = maxf(s0, maxf(sols[0], sols[1]))        # (écran de niveau, à hauteur du pied le plus haut)
	var n: Node3D = Node3D.new()
	n.name = "PlanPistes%d" % _n_noeuds
	_n_noeuds += 1
	add_child(n)
	# (+Z local : la face de l'écran ; +X local : la droite du panneau vu de derrière)
	var z: Vector3 = Vector3(face.x, 0.0, face.y)
	n.global_transform = Transform3D(Basis(Vector3.UP.cross(z), Vector3.UP, z), Vector3(p.x, y0, p.y))
	var haut: float = Y_BAS + H_ECRAN + 0.12
	var galva: StandardMaterial3D = _mat("plan_galva", Color(0.62, 0.64, 0.66), 0.6, 0.45)
	var rouge: StandardMaterial3D = _mat("plan_boudin", Color(0.74, 0.06, 0.07), 0.0, 0.75)
	var sombre: StandardMaterial3D = _mat("plan_caisson", Color(0.13, 0.14, 0.16), 0.2, 0.6)
	for c in range(2):
		var x: float = demi * (1.0 if c == 1 else -1.0)
		# (le sol local vu du nœud : +X local = UP × face)
		var qx: Vector2 = p + Vector2(n.global_basis.x.x, n.global_basis.x.z) * x
		var bas: float = dir._sol(qx) - y0 - 0.6
		_piece(n, "poteau%d" % int(round((haut - bas) * 4.0)), _cylindre(D_POTEAU, haut - bas), galva, Vector3(x, (haut + bas) * 0.5, 0.0))
		_piece(n, "boudin", _cylindre(D_BOUDIN, H_BOUDIN), rouge, Vector3(x, bas + 0.6 + H_BOUDIN * 0.5, 0.0))
	_piece(n, "caisson", _boite(Vector3(L_ECRAN + 0.12, H_ECRAN + 0.12, EP_CAISSON)), sombre, Vector3(0.0, Y_BAS + H_ECRAN * 0.5, 0.0))
	_piece(n, "casquette", _boite(Vector3(L_ECRAN + 0.5, 0.05, 0.42)), sombre, Vector3(0.0, Y_BAS + H_ECRAN + 0.10, 0.12))
	_piece(n, "dos", _boite(Vector3(L_ECRAN + 0.02, H_ECRAN + 0.02, 0.01)), galva, Vector3(0.0, Y_BAS + H_ECRAN * 0.5, -EP_CAISSON * 0.5 - 0.004))
	# l'écran : un matériau par panneau (son secteur), sans texture tant que la caméra est loin
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.resource_name = "plan_pistes_ecran"
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED     # (écran lumineux : lisible la nuit)
	mat.albedo_color = Color(0.10, 0.11, 0.13)
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	var q: QuadMesh = QuadMesh.new()
	q.size = Vector2(L_ECRAN, H_ECRAN)
	_piece(n, "ecran", q, mat, Vector3(0.0, Y_BAS + H_ECRAN * 0.5, EP_CAISSON * 0.5 + 0.004))
	var cadre: Array = _cadre_de(p)
	return [n, Vector3(p.x, y0, p.y), face, {"gare": gare, "sens": sens, "mat": mat, "tex": null, "sig": "", "relief": null,
		"centre": cadre[0], "echelle": cadre[1], "vus": 0}]


# --- le dessin (dans le SubViewport) ---------------------------------------------------------------------------------

class Dessin extends Control:
	var relief: Texture2D = null
	var centre: Vector2 = Vector2.ZERO
	var echelle: float = 0.1
	var ici: Vector2 = Vector2.ZERO      # le panneau (monde)
	var secteur: bool = false
	var emprise: Rect2 = Rect2()
	var relief_ens: Texture2D = null
	var axes: Array = []                 # DomaineSkiable._axes
	var pistes: Array = []               # [nom, couleur, milieu, fermée, tronçons]
	var reseau: Array = []               # [nom, numéro, départ, fermée, arrivée, axe, genre, plus, ligne]
	var titre: String = ""
	var _police: Font = ThemeDB.fallback_font
	var _pris: Array = []
	const NOIR: Color = Color(0.05, 0.05, 0.06)

	static func couleur_piste(ci: int) -> Color:
		if ci >= 0 and ci < 4:
			return DomaineSkiable.COULEURS[ci]
		return CartePistes.ORANGE_HM if ci == PistesDonnees.HAUTE_MONTAGNE else (Color(0.95, 0.80, 0.10) if ci == PistesDonnees.ITINERAIRE else Color(0.55, 0.57, 0.60))

	func _voyant(c: Vector2, r: float, etat: int) -> void:
		HUD.disque(self, c, r + 2.6, NOIR)
		HUD.disque(self, c, r + 1.4, Color(1, 1, 1))
		HUD.disque(self, c, r, [VERT, ROUGE, JAUNE][etat])

	func _texte(p: Vector2, t: String, taille: int, col: Color, larg: float = -1.0, halo: int = 0) -> void:
		if halo > 0:
			draw_string_outline(_police, p, t, HORIZONTAL_ALIGNMENT_LEFT, larg, taille, halo, Color(1, 1, 1, 0.94))
		draw_string(_police, p, t, HORIZONTAL_ALIGNMENT_LEFT, larg, taille, col)

	func _large(t: String, taille: int) -> float:
		return _police.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1.0, taille).x

	## Écrit `t` à côté du point `g` (à droite, à gauche, dessus, dessous) si la place est libre dans `dans`.
	func _etiquette(g: Vector2, t: String, taille: int, col: Color, ecart: float, dans: Rect2) -> bool:
		var l: float = _large(t, taille)
		for pos in [Vector2(ecart, taille * 0.36), Vector2(-ecart - l, taille * 0.36), Vector2(-l * 0.5, -ecart - 3.0), Vector2(-l * 0.5, ecart + taille)]:
			var q: Vector2 = g + pos
			var cadre: Rect2 = Rect2(q + Vector2(-2, -taille), Vector2(l + 4.0, taille * 1.25))
			var libre: bool = dans.encloses(cadre)
			for c in _pris:
				if not libre:
					break
				libre = not (c as Rect2).intersects(cadre)
			if libre:
				_pris.append(cadre)
				_texte(q, t, taille, col, -1.0, 7)
				return true
		return false

	func _px(pts: PackedVector2Array, o: Vector2, c: Vector2, e: float) -> PackedVector2Array:
		var out: PackedVector2Array = PackedVector2Array()
		out.resize(pts.size())
		for i in range(pts.size()):
			out[i] = o + (pts[i] - c) * e
		return out

	func _dedans(pts: PackedVector2Array, r: Rect2) -> bool:
		for q in pts:
			if r.has_point(q):
				return true
		return false

	## Milieu du plus long passage de la piste (ses tronçons `tr`) dans `vue`, ou INF.
	func _ancre(tr: Array, vue: Rect2) -> Vector2:
		var mieux: int = 0
		var out: Vector2 = Vector2.INF
		for k in tr:
			var pts: PackedVector2Array = axes[k]
			var debut: int = -1
			for i in range(pts.size() + 1):
				var dedans: bool = i < pts.size() and vue.has_point(pts[i])
				if dedans and debut < 0:
					debut = i
				elif not dedans and debut >= 0:
					if i - debut > mieux:
						mieux = i - debut
						out = pts[(debut + i - 1) / 2]
					debut = -1
		return out

	func _draw() -> void:
		var T: Vector2 = Vector2(TEX)
		var fond: Color = Color(0.16, 0.17, 0.19)
		var rp: Rect2 = Rect2(MARGE, BANDE + MARGE, L_PLAN, T.y - BANDE - 2 * MARGE)
		var o: Vector2 = rp.get_center()
		var vue: Rect2 = Rect2(centre - rp.size * 0.5 / echelle, rp.size / echelle)
		_pris.clear()
		draw_rect(Rect2(Vector2.ZERO, T), fond)
		if relief != null:
			draw_texture_rect(relief, rp, false)
		else:
			draw_rect(rp, Color(0.93, 0.95, 0.98))
		# pistes : liseré blanc puis couleur
		var traces: Array = []
		var large: Rect2 = vue.grow(60.0)
		for k in range(axes.size()):
			var pts: PackedVector2Array = axes[k]
			if pts.size() >= 2 and _dedans(pts, large):
				var ci: int = int(PistesDonnees.PISTES[k][1])
				traces.append([_px(pts, o, centre, echelle), couleur_piste(ci), 3.0 if ci == PistesDonnees.HAUTE_MONTAGNE else (9.0 if String(PistesDonnees.PISTES[k][0]) != "" else 6.0)])
		for t in traces:
			draw_polyline(t[0], Color(1, 1, 1, 0.92), float(t[2]) + 4.0, true)
		for t in traces:
			draw_polyline(t[0], t[1], t[2], true)
		# remontées, tapis, funiculaire, trains
		var r_sect: Array = []
		for r in reseau:
			var axe: PackedVector2Array = r[5]
			if axe.size() < 2 or not _dedans(axe, vue):
				continue
			r_sect.append(r)
			var px: PackedVector2Array = _px(axe, o, centre, echelle)
			match int(r[6]):
				2:
					draw_polyline(px, NOIR, 7.0, true)
					for i in range(0, px.size() - 1, 2):
						draw_line(px[i], px[i + 1], Color(1.0, 0.85, 0.1), 3.5, true)
				3:
					var sous: PackedByteArray = r[7][0]
					for i in range(px.size() - 1):
						var enterre: bool = i < sous.size() and sous[i] == 1
						if enterre and i % 2 == 1:
							continue
						draw_line(px[i], px[i + 1], Color(0.35, 0.35, 0.38) if enterre else NOIR, 3.0 if enterre else 7.0, true)
						if not enterre and i % 2 == 0:
							draw_line(px[i], px[i + 1], Color(0.96, 0.96, 0.96), 3.0, true)
				_:
					draw_polyline(px, Color(1, 1, 1, 0.9), 9.0 if int(r[6]) == 0 else 7.0, true)
					draw_polyline(px, NOIR, 5.0 if int(r[6]) == 0 else 3.5, true)
					HUD.disque(self, px[px.size() - 1], 6.5, NOIR)
		# ce qui déborde du cadre du plan est recouvert
		draw_rect(Rect2(0, 0, T.x, rp.position.y), fond)
		draw_rect(Rect2(0, rp.end.y, T.x, T.y - rp.end.y), fond)
		draw_rect(Rect2(0, 0, rp.position.x, T.y), fond)
		draw_rect(Rect2(rp.end.x, 0, T.x - rp.end.x, T.y), fond)
		HUD.contour(self, rp, Color(0.03, 0.03, 0.04), 3.0)
		# places réservées : légende, médaillon, « vous êtes ici »
		var leg: Rect2 = Rect2(rp.position + Vector2(8, rp.size.y - 78), Vector2(940, 70))
		_pris.append(leg.grow(4.0))
		var med: Rect2 = Rect2()
		var ms: float = 0.0
		if secteur:
			ms = minf(MED.x / emprise.size.x, MED.y / emprise.size.y)
			med = Rect2(rp.end - emprise.size * ms - Vector2(12, 12), emprise.size * ms)
			_pris.append(med.grow(8.0).grow_individual(0, 26, 0, 0))
		var pi: Vector2 = o + (ici - centre) * echelle
		_pris.append(Rect2(pi - Vector2(19, 19), Vector2(38, 38)))
		var dans: Rect2 = rp.grow(-6.0)
		# voyants et noms : les remontées d'abord
		for r in r_sect:
			var g: Vector2 = o + ((r[2] as Vector2) - centre) * echelle
			if int(r[6]) == 3:
				# (train : ses arrêts ; le voyant au premier arrêt en vue, sinon au premier point en vue)
				g = Vector2.INF
				for ar in r[7][1]:
					var qa: Vector2 = o + ((ar[0] as Vector2) - centre) * echelle
					if dans.has_point(qa):
						HUD.disque(self, qa, 8.0, NOIR)
						HUD.disque(self, qa, 5.5, Color(1, 1, 1))
						if g == Vector2.INF:
							g = qa + Vector2(0, -20)
				if g == Vector2.INF:
					for qv in r[5]:
						if vue.has_point(qv):
							g = o + (qv - centre) * echelle
							break
			if g == Vector2.INF or not dans.has_point(g):
				continue
			_voyant(g, 10.0, r[3])
			_pris.append(Rect2(g - Vector2(13, 13), Vector2(26, 26)))
			if not _etiquette(g, "%d %s" % [r[1], r[0]], 22, NOIR, 17.0, dans):
				_etiquette(g, str(r[1]), 24, NOIR, 17.0, dans)
		var p_sect: Array = []
		var interieur: Rect2 = vue.grow(-40.0)
		for p in pistes:
			var w: Vector2 = _ancre(p[4], interieur)
			if w == Vector2.INF:
				continue
			p_sect.append(p)
			var g: Vector2 = o + (w - centre) * echelle
			_voyant(g, 7.0, int(p[3]))
			_pris.append(Rect2(g - Vector2(10, 10), Vector2(20, 20)))
			_etiquette(g, String(p[0]), 24, couleur_piste(int(p[1])).darkened(0.35), 13.0, dans)
		# « vous êtes ici »
		HUD.disque(self, pi, 17.0, NOIR)
		HUD.disque(self, pi, 14.5, Color(1, 1, 1))
		HUD.disque(self, pi, 10.5, ROSE)
		_etiquette(pi, "vous êtes ici", 22, ROSE.darkened(0.25), 21.0, dans)
		# médaillon : le domaine entier, le secteur encadré
		if secteur:
			var titre_m: Rect2 = Rect2(med.position + Vector2(-4, -28), Vector2(med.size.x + 8, 28))
			draw_rect(med.grow(4.0), Color(1, 1, 1))
			draw_rect(titre_m, Color(1, 1, 1))
			_texte(titre_m.position + Vector2(6, 20), "ensemble du domaine", 18, NOIR, titre_m.size.x - 8.0)
			if relief_ens != null:
				draw_texture_rect(relief_ens, med, false)
			else:
				draw_rect(med, Color(0.90, 0.93, 0.97))
			for k in range(axes.size()):
				var pts: PackedVector2Array = axes[k]
				if pts.size() >= 2 and int(PistesDonnees.PISTES[k][1]) != PistesDonnees.HAUTE_MONTAGNE:
					draw_polyline(_px(pts, med.position, emprise.position, ms), couleur_piste(int(PistesDonnees.PISTES[k][1])), 1.6, true)
			for r in reseau:
				if (r[5] as PackedVector2Array).size() >= 2:
					draw_polyline(_px(r[5], med.position, emprise.position, ms), NOIR, 1.2, true)
			var cs: Rect2 = Rect2(med.position + (vue.position - emprise.position) * ms, vue.size * ms).intersection(med)
			draw_rect(cs, Color(ROSE, 0.16))
			HUD.contour(self, cs, ROSE, 3.0)
			HUD.disque(self, med.position + (ici - emprise.position) * ms, 4.5, ROSE)
			HUD.contour(self, med.grow(4.0).grow_individual(0, 28, 0, 0), Color(0.03, 0.03, 0.04), 2.0)
		# légende, en bas à gauche du plan
		draw_rect(leg, Color(1, 1, 1, 0.93))
		HUD.contour(self, leg, Color(0.1, 0.1, 0.1), 1.5)
		var x: float = leg.position.x + 16
		var y: float = leg.position.y + 27
		for e in [[0, "ouvert"], [1, "fermé"], [4, "en fermeture"], [2, "remontée (numéro : voir la liste)"], [3, "vous êtes ici"]]:
			match int(e[0]):
				0, 1, 4:
					_voyant(Vector2(x + 4, y - 7), 7.0, mini(int(e[0]), 2))
					x += 18
				2:
					HUD.segment(self, Vector2(x, y - 7), Vector2(x + 34, y - 7), NOIR, 5.0)
					x += 42
				3:
					HUD.disque(self, Vector2(x + 6, y - 7), 9.0, NOIR)
					HUD.disque(self, Vector2(x + 6, y - 7), 7.5, Color(1, 1, 1))
					HUD.disque(self, Vector2(x + 6, y - 7), 5.0, ROSE)
					x += 22
			_texte(Vector2(x, y), String(e[1]), 19, NOIR)
			x += _large(String(e[1]), 19) + 22.0
		y += 31
		x = leg.position.x + 12
		for k in range(PistesDonnees.NOMS_COULEURS.size()):
			draw_rect(Rect2(x, y - 14, 26, 11), couleur_piste(k))
			_texte(Vector2(x + 32, y), String(PistesDonnees.NOMS_COULEURS[k]), 18, NOIR)
			x += 32.0 + _large(String(PistesDonnees.NOMS_COULEURS[k]), 18) + 18.0
		# bandeau à diodes : les comptes du domaine
		draw_rect(Rect2(0, 0, T.x, BANDE), Color(0.02, 0.02, 0.02))
		var nrf: int = 0
		for r in reseau:
			nrf += 1 if r[3] else 0
		var npf: int = 0
		for p in pistes:
			npf += 1 if p[3] else 0
		_texte(Vector2(MARGE + 6, 62), "PLAN DES PISTES" + ("" if titre == "" else "  ·  " + titre.to_upper()), 50, AMBRE, T.x - 2.0 * MARGE)
		_texte(Vector2(MARGE + 6, 128), "REMONTÉES OUVERTES %d / %d" % [reseau.size() - nrf, reseau.size()], 46,
			VERT.lightened(0.25) if nrf < reseau.size() else ROUGE.lightened(0.2))
		if not pistes.is_empty():
			_texte(Vector2(T.x * 0.5 + 20, 128), "PISTES OUVERTES %d / %d" % [pistes.size() - npf, pistes.size()], 46,
				VERT.lightened(0.25) if npf < pistes.size() else ROUGE.lightened(0.2))
		for xb in range(0, int(T.x), 5):
			draw_rect(Rect2(xb, 0, 1.5, BANDE), Color(0, 0, 0, 0.55))
		for yb in range(0, BANDE, 5):
			draw_rect(Rect2(0, yb, T.x, 1.5), Color(0, 0, 0, 0.55))
		# liste ouvert / fermé : le secteur d'abord
		var rl: Rect2 = Rect2(MARGE * 2 + L_PLAN, BANDE + MARGE, T.x - 3 * MARGE - L_PLAN, T.y - BANDE - 2 * MARGE)
		draw_rect(rl, Color(0.96, 0.97, 0.98))
		HUD.contour(self, rl, Color(0.03, 0.03, 0.04), 3.0)
		var zone: Rect2 = rl.grow(-8.0)
		var tout: bool = not secteur or (r_sect.size() == reseau.size() and p_sect.size() == pistes.size())
		if tout:
			_ecrire(zone, _lignes("REMONTÉES", reseau, "PISTES", pistes), [26, 24, 22, 20, 18, 16, 14, 13, 12, 11, 10, 9])
			return
		var r_aut: Array = reseau.filter(func(r: Array) -> bool: return not r_sect.has(r))
		var p_aut: Array = pistes.filter(func(p: Array) -> bool: return not p_sect.has(p))
		var haut: float = _ecrire(Rect2(zone.position, Vector2(zone.size.x, zone.size.y * 0.62)),
			_lignes("REMONTÉES DU SECTEUR", r_sect, "PISTES DU SECTEUR", p_sect), [26, 24, 22, 20, 18, 16, 14, 12])
		var reste: Rect2 = Rect2(zone.position + Vector2(0, haut + 12.0), Vector2(zone.size.x, zone.size.y - haut - 12.0))
		HUD.segment(self, reste.position + Vector2(0, -6), reste.position + Vector2(reste.size.x, -6), NOIR, 2.0)
		var autres: Array = _lignes("AUTRES REMONTÉES", r_aut, "AUTRES PISTES", p_aut)
		if _caser(autres.size(), reste.size, [22, 20, 18, 16, 14, 13, 12]).is_empty():
			# (grand domaine : des autres pistes, seulement celles qui sont fermées)
			var p_f: Array = p_aut.filter(func(p: Array) -> bool: return p[3])
			autres = _lignes("AUTRES REMONTÉES", r_aut, "AUTRES PISTES FERMÉES : %d SUR %d" % [p_f.size(), p_aut.size()], p_f)
		_ecrire(reste, autres, [22, 20, 18, 16, 14, 13, 12, 11, 10, 9])

	func _lignes(t_r: String, lr: Array, t_p: String, lp: Array) -> Array:
		var out: Array = []
		if not lr.is_empty():
			out.append([0, t_r])
			for r in lr:
				out.append([1, "%d  %s" % [r[1], r[0]], r[3]])
		if not lp.is_empty() or t_p.contains(":"):
			out.append([0, t_p])
			for p in lp:
				out.append([2, p[0], p[3], p[1]])
		return out

	## [taille, colonnes] de la plus grande écriture qui fait tenir `n` lignes, ou [].
	func _caser(n: int, place: Vector2, tailles: Array) -> Array:
		for s in tailles:
			var cols: int = clampi(int(place.x / (float(s) * 14.5)), 1, 6)
			if ceili(float(n) / cols) * (float(s) + 6.0) <= place.y:
				return [s, cols]
		return []

	## Écrit les lignes en colonnes dans `z` ; ce qui ne tient pas à la plus petite taille est coupé. Rend la hauteur prise.
	func _ecrire(z: Rect2, lignes: Array, tailles: Array) -> float:
		var c: Array = _caser(lignes.size(), z.size, tailles)
		if c.is_empty():
			var s: int = tailles[tailles.size() - 1]
			c = [s, clampi(int(z.size.x / (float(s) * 14.5)), 1, 6)]
		var taille: int = c[0]
		var cols: int = c[1]
		var pas: float = taille + 6.0
		var par_col: int = mini(maxi(int(z.size.y / pas), 1), ceili(float(lignes.size()) / cols))
		var lc: float = z.size.x / cols
		for k in range(lignes.size()):
			var e: Array = lignes[k]
			var c2: int = k / par_col
			if c2 >= cols:
				break
			var q: Vector2 = z.position + Vector2(lc * c2, pas * (k % par_col) + taille)
			if int(e[0]) == 0:
				draw_rect(Rect2(q + Vector2(0, -taille), Vector2(lc - 6, pas - 1)), Color(0.13, 0.14, 0.16))
				_texte(q + Vector2(5, -1), String(e[1]), mini(taille, 20), Color(1, 1, 1), lc - 14)
				continue
			var rv: float = taille * 0.34
			_voyant(q + Vector2(rv + 3, -taille * 0.36), rv, int(e[2]))
			var xt: float = rv * 2.0 + 11.0
			if int(e[0]) == 2:
				draw_rect(Rect2(q + Vector2(xt, -taille * 0.78), Vector2(taille * 0.55, taille * 0.8)), couleur_piste(int(e[3])))
				xt += taille * 0.55 + 6.0
			_texte(q + Vector2(xt, 0), String(e[1]), taille, Color(0.45, 0.05, 0.05) if e[2] else NOIR, lc - xt - 6)
		return minf(par_col * pas + 4.0, z.size.y)
