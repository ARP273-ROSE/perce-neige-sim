class_name LigneRemontee
extends LigneRemonteeTrace
## Ligne complète de télésiège / télécabine débrayable : gares, pylônes,
## câble en boucle et véhicules qui circulent — l'échantillon « qui marche »
## des remontées, à poser ensuite sur toutes les lignes du domaine.
##
## Repère local : origine au sol de la gare AVAL, sur l'axe de la ligne ; la
## ligne monte vers −Z ; brin montée en x = +voie/2 si le sens de montée est
## « Droite » (vu de l'aval). `profil` : terrain sous l'axe, [d horizontal
## depuis l'aval, altitude relative au sol de la gare aval].
##
## Hauteur des pylônes : aucune source ouverte ne la publie ; elle est
## calculée pour que le câble chargé (flèche parabolique entre les têtes)
## reste partout à ≥ GARDE m au-dessus du terrain — les pieds des passagers
## passent alors à ~3 m de la neige, comme sur les lignes réelles.
##
## Gare : le véhicule DÉBRAYE à l'entrée (la pince s'ouvre sur la came, il
## roule sur le rail), les pneus le freinent jusqu'à la vitesse
## d'embarquement, il contourne la poulie, puis ils le réaccélèrent et la
## pince se referme sur le câble à la sortie. Toutes les pièces sont animées
## d'après la position du véhicule sur la boucle.
##
## Le tracé (profil, chaînette, têtes de pylônes et galets, câble entre les appuis) et ses réglages sont
## dans la classe de base LigneRemonteeTrace (ligne_remontee_trace.gd).

var vitesse: float = 5.25
var v_embarquement: float = 1.0
var nom_ligne: String = ""
var constructeur: String = ""
var annee: int = 0
var station: String = ""              # « Tignes » ou « Val d'Isère » : livrée des gares
var quartier: String = ""             # secteur du domaine (portique d'entrée)
var altitude_aval: float = 0.0
var debit: float = 0.0                # personnes / heure

## Télésiège à pinces FIXES : pas de lanceurs ni de pneus, les sièges font
## le tour de la poulie à la vitesse de la ligne ; la gare se réduit au nez
## et à la poulie (retour d'utilisateur, 24/10/2026 : « TSF ça veut dire
## télésiège fixe, pas débrayable, pas de lanceur »).
const L_GARE_FIXE: float = 8.0
const L_GARE_TELESKI: float = 5.0
## TKD : le magasin des perches fait le tour de la poulie, du point de
## débrayage (brin descente) au lanceur (brin montée) — ~30 perches.
const L_GARE_TKD: float = 7.0
static func l_gare_pour(fam: String) -> float:
	if fam == "perche_debrayable":
		return L_GARE_TKD
	if fam.begins_with("perche"):
		return L_GARE_TELESKI
	return L_GARE_FIXE if fam.begins_with("siege_fixe") else L_GARE


## Pinces fixes : télésièges fixes et téléskis (perches toujours sur le câble).
func fixe() -> bool:
	return famille.begins_with("siege_fixe") or teleski()


const PanneauxRemontees: GDScript = preload("res://scripts/panneaux_remontees.gd")
const VirageTkd: GDScript = preload("res://scripts/virage_tkd.gd")
var panneaux: Array = []              # [plaques posées, appels, triangles, arrêts d'urgence] (PanneauxRemontees)
const L_FREIN: float = 18.0           # longueur du lanceur (freinage / accélération)
var _boucle: PackedVector3Array = PackedVector3Array()   # chemin des véhicules
var _cumul: PackedFloat32Array = PackedFloat32Array()
var _zones: Array = []          # [s0, s1, "gare_aval"/"gare_amont"] sur la boucle
var _vehicules: Array = []      # [VehiculeRemontee, s]
var longueur_boucle: float = 0.0


var pret: bool = false
## Les véhicules roulent dès qu'ils sont posés, avant la fin de la
## construction (corps de collision, un par véhicule, posés par tranches) :
## sur iPad une longue ligne restait figée de longues secondes devant le
## skieur (retour d'utilisateur, 24/10/2026 : « Bollin fonctionne mais Lanches
## est arrêté »).
var roule: bool = false
signal construite
var constructions: int = 0             # constructions achevées (mode réseau : véhicules à recaler à chacune)


var _construit_ici: bool = false


## Démontage d'une ligne loin du skieur (mémoire de l'iPad : la PWA était
## tuée et rechargée après une longue remontée — retour d'utilisateur,
## 24/10/2026) ; elle se reconstruit à l'approche.
## Les nœuds sont rendus à `poubelle` (cachés, détachés plus tard par petits
## paquets : tout libérer d'un coup figeait l'image).
func demolir(poubelle: Array) -> void:
	_noyau = null
	_reboucher_fosses()
	set_process(false)
	pret = false
	roule = false
	for c in get_children():
		if c is Node3D:
			(c as Node3D).visible = false
		if c is CollisionObject3D:
			(c as CollisionObject3D).collision_layer = 0
		c.process_mode = Node.PROCESS_MODE_DISABLED
		poubelle.append(c)
	_vehicules.clear()
	# cavaliers du 3S et du TPH : nœuds partis à la poubelle avec la ligne (« previously
	# freed instance » à chaque image après une démolition au loin)
	_cavaliers_n.clear()
	_cav_galets.clear()
	_cav_etat.clear()
	_corps.clear()
	_pyl.clear()
	_pyl_treillis.clear()
	_roues_vues.clear()
	_pyl_touches.clear()
	_cales_vues.clear()
	_poulies.clear()
	_pneus.clear()
	_vider_pneus_conv()
	_portillons_gares.clear()
	tapis = null
	alpha = null
	crete = null
	_ouv_portillons.clear()
	_terrassements.clear()
	_lointains.clear()             # (déjà à la poubelle : ne pas les libérer deux fois)
	_synchro = false
	for jm in voisines():
		jm._synchro = false


## Construite cachée, derrière sa version cuite : ses sièges encore immobiles et leurs corps, posés dès la
## construction, se voyaient et bloquaient le skieur en gare, traversés par les sièges cuits qui
## tournaient (retour d'utilisateur, 05/11/2026 : « un siège fantôme immobile qui me bloquait »).
var construction_cachee: bool = false


func construire() -> void:
	if construction_cachee:
		visible = false
	_noyau = null                  # (ses nœuds vont disparaître)
	_pn_lots = []
	_pyl_l2 = []
	_pyl_pres = PackedByteArray()
	_pyl_mi = null
	_pyl_l1 = []
	_pyl_mi1 = null
	_l1_etat = 0
	# (les MultiMesh allégés partent avec la ligne démolie : à refaire à la reconstruction)
	_lod_essaye = false
	_lod_mm = []
	_poulies.clear()
	_poulies_3s.clear()
	_cavaliers_n.clear()
	_cav_galets.clear()
	_cav_etat.clear()
	_mat_porteurs = null
	_terrassements.clear()
	pret = false
	roule = false
	_t_tranche = Time.get_ticks_usec()
	set_process(false)
	for c in get_children():
		if c.process_mode != Node.PROCESS_MODE_DISABLED:     # (déjà à la poubelle du domaine)
			c.queue_free()
	_vehicules.clear()
	_pyl.clear()
	_pyl_treillis.clear()
	_roues_vues.clear()
	_pyl_touches.clear()
	_cales_vues.clear()
	_corps.clear()
	_portillons_gares.clear()
	tapis = null
	alpha = null
	crete = null
	_ouv_portillons.clear()
	_pneus.clear()
	_vider_pneus_conv()
	_au_magasin = PackedFloat32Array()
	_a_lancer = false
	_synchro = false
	_trav = {}
	for jm in voisines():
		jm._synchro = false
		jm._trav = {}
	_reglages_trace()
	# vitesse d'embarquement : 1 m/s aux sièges, 0,25 m/s aux cabines (on y
	# entre à pied) — les véhicules se resserrent d'autant dans la partie
	# lente : au moins deux dans le demi-tour, d'autres dans les lanceurs
	# (retour d'utilisateur, 22/10/2026)
	v_embarquement = 0.25 if famille.begins_with("cabine") else 1.0
	if famille == "cabine_3s" or funitel():
		# 30 places, 5 m de long : à 0,25 m/s elles se suivaient à moins de
		# leur longueur et se rentraient dedans en gare (retour d'utilisateur,
		# 27/10/2026)
		v_embarquement = V_EMBARQUEMENT_3S
	elif famille.begins_with("cabine") and PinceCable.ligne_oeuf(self):
		v_embarquement = GareOeuf.vitesse_contour(espacement / maxf(vitesse, 0.5))
	if fixe():
		v_embarquement = vitesse
	contenu_prepare = false
	_noyau_fil = false
	var dom: Node = get_parent()
	_vehicules_jusqua = float(dom.get("VEHICULES_JUSQUA")) if dom != null and dom.get("VEHICULES_JUSQUA") != null else 700.0
	xf_monde = global_transform if is_inside_tree() else transform      # (bancs : ligne hors de la scène)
	for jm in voisines():
		jm.xf_monde = jm.global_transform if jm.is_inside_tree() else jm.transform
	_xf_domaine = transform
	_releve_voisinage(dom)
	if construction_en_fond and progressif and _fil_possible():
		# le contenu se construit d'un bloc sur un autre cœur, hors de la scène ;
		# le fil principal le rattache ensuite par paquets (_fil_fini)
		_chantier = Node3D.new()
		_tache = WorkerThreadPool.add_task(_construire_fil, false, "ligne " + String(name))
		return
	_construit_ici = true
	await _construire_corps()
	if _abandon:
		_construit_ici = false
		return
	await _precalculer_calages()
	if _abandon:
		_construit_ici = false
		return
	await _finir_construction()
	_construit_ici = false


## Construction d'une ligne sur un autre fil (PC : les à-coups de 20 à 150 ms
## à l'approche d'une remontée venaient de sa construction sur le fil
## principal — relevés du 27/10/2026). Le contenu est posé sous `_chantier`,
## hors de la scène (seule façon d'y toucher depuis un autre fil) ; pas de
## pause (`progressif` coupé le temps du fil). Sans fils (PWA) : par tranches
## sur le fil principal, comme avant.
static var construction_en_fond: bool = true
## Réglages du contenu (portées, couche de rendu) appliqués sur le fil, avant
## le rattachement — `contenu_prepare` dit qu'ils sont faits.
var prepa_contenu: Callable = Callable()
var contenu_prepare: bool = false
var _noyau_fil: bool = false           # noyau et véhicules lointains préparés sur le fil
var _vehicules_jusqua: float = 700.0    # (portée des véhicules du domaine, relevée au lancement)
var _tache: int = -1
## Banc : plus longs blocs passés sur le fil principal par une construction
## en fond — rattachement d'un paquet, fin de construction (ms).
static var fil_pire_ms: float = 0.0
static var fil_pire_fin_ms: float = 0.0
## Banc : nœuds rattachés pendant l'image en cours (toutes lignes).
static var rattaches_image: int = 0
static var _image_rattaches: int = -1
## Repère monde de la ligne, relevé sur le fil principal (global_transform ne
## se lit pas depuis un autre fil ; les lignes ne bougent pas).
var xf_monde: Transform3D = Transform3D.IDENTITY
## Même relevé pour ce que la construction lit du voisinage (abords des pylônes de virage, matelas) :
## repère de la ligne dans le domaine, domaine skiable de la scène, autres lignes [ligne, repère inverse].
## Lus depuis le fil de construction, transform et get_children() rendaient l'identité et une liste vide
## (PC, carte graphique — le NAS sans écran construit sur le fil principal et ne le voyait pas).
var _xf_domaine: Transform3D = Transform3D.IDENTITY
var _domaine_pistes: DomaineSkiable = null
var autres_lignes: Array = []


func _releve_voisinage(dom: Node) -> void:
	_domaine_pistes = null
	if is_inside_tree() and get_tree().current_scene != null:
		_domaine_pistes = get_tree().current_scene.get("domaine") as DomaineSkiable
	autres_lignes.clear()
	if dom == null:
		return
	for o in dom.get_children():
		if o != self and o is LigneRemontee:
			autres_lignes.append([o, (o as LigneRemontee).transform.affine_inverse()])


## (Pas sans écran : le rendu factice des bancs ne crée pas de maillages
## depuis un autre fil — les bancs gardent la construction par tranches.)
static func _fil_possible() -> bool:
	return OS.get_processor_count() > 1 and not OS.has_feature("web") and DisplayServer.get_name() != "headless"


func _construire_fil() -> void:
	progressif = false
	_t_tranche = Time.get_ticks_usec()
	await _construire_corps()
	progressif = true
	# (le noyau ne garde que les nœuds ; les véhicules lointains se posent
	# sous le contenu : tout cela hors de la scène, ici)
	_preparer_noyau()
	_noyau_fil = true
	if prepa_contenu.is_valid():
		prepa_contenu.call(_chantier)
		contenu_prepare = true
	_fil_fini.call_deferred()


## Parent du contenu de la ligne : `_chantier` pendant le fil, sinon la ligne.
func _cont() -> Node3D:
	return _chantier if _chantier != null else self


## Enfant posé par la construction : sous `_chantier` pendant le fil.
func _enfant(n: Node) -> void:
	if _chantier != null:
		_chantier.add_child(n)
	else:
		add_child(n)


## En quittant (ou en retirant la ligne) pendant le fil : on attend sa fin —
## les modèles de véhicules partagés sont libérés juste après (domaine).
## À la fermeture, attente bornée du fil de construction. wait_for_task_completion ne
## rendait jamais la main dans 2 essais sur 6 (fermeture 3 à 10 s après l'entrée en mode
## skieur, relevé du 02/11/2026) : le fil attend sans doute un ordre de rendu que seul le
## fil principal exécute. On vide donc cette file en attendant ; passé FERMETURE_MS, on
## termine le processus plutôt que de laisser une fenêtre figée.
const FERMETURE_MS: int = 1500


static func attendre_fil(tache: int) -> void:
	var t0: int = Time.get_ticks_msec()
	while not WorkerThreadPool.is_task_completed(tache):
		RenderingServer.force_sync()
		OS.delay_msec(2)
		if Time.get_ticks_msec() - t0 > FERMETURE_MS:
			push_warning("fermeture : fil de construction sans réponse, arrêt immédiat")
			OS.kill(OS.get_process_id())
			return
	WorkerThreadPool.wait_for_task_completion(tache)


func _exit_tree() -> void:
	if _construit_ici and _chantier == null:
		# construction sur le fil principal en cours : la suite se pose hors de la scène (comme sur un fil, _pause
		# n'attend plus), la chaîne reprend et finit d'un trait, et son contenu est jeté
		_abandon = true
		_chantier = Node3D.new()
		var t: SceneTree = get_tree()
		if t != null and t.process_frame.is_connected(_emettre_tranche):
			t.process_frame.disconnect(_emettre_tranche)
		_tranche.emit()
		if _chantier != null:
			_chantier.free()
			_chantier = null
		_abandon = false
		_construit_ici = false
	if _tache >= 0:
		_abandon = true            # (le fil n'attend plus les images : il finit d'un trait)
		attendre_fil(_tache)
		_abandon = false
		_tache = -1
		if _chantier != null:
			_chantier.free()
			_chantier = null
	if _chantier != null:
		# rattachement par paquets en cours (_fil_fini, fil déjà fini) : le reste du chantier, hors de la scène, n'était
		# jamais libéré — corps, maillages, MultiMesh et instances fuyaient à la fermeture, scripts compris, et la sortie
		# plantait sous Windows (0xC0000005 à la sortie de captures et bancs avec écran, 16-17/12/2026).
		# On le libère, puis on relance la chaîne suspendue pour qu'elle s'arrête au lieu de rester en plan.
		_chantier.free()
		_chantier = null
		_tranche.emit()


func _fil_fini() -> void:
	if _tache < 0:
		return                 # (déjà attendu en quittant)
	WorkerThreadPool.wait_for_task_completion(_tache)
	_tache = -1
	if not is_inside_tree():
		_chantier.free()
		_chantier = null
		return
	# rattachés par paquets (entrer dans la scène a un coût : enregistrement
	# des maillages et des corps) — 2 ms par image au plus
	var t0: int = Time.get_ticks_usec()
	for c in _chantier.get_children():
		_chantier.remove_child(c)
		add_child(c)
		if Engine.get_process_frames() != _image_rattaches:
			_image_rattaches = Engine.get_process_frames()
			rattaches_image = 0
		rattaches_image += 1
		if Time.get_ticks_usec() - t0 > 2000:
			fil_pire_ms = maxf(fil_pire_ms, (Time.get_ticks_usec() - t0) / 1000.0)
			await _image_suivante()     # (relais de la ligne : _exit_tree le déclenche, la chaîne ne reste pas en plan)
			t0 = Time.get_ticks_usec()
			if _chantier == null or not is_inside_tree():
				return
	_chantier.free()
	_chantier = null
	fil_pire_ms = maxf(fil_pire_ms, (Time.get_ticks_usec() - t0) / 1000.0)
	_t_tranche = Time.get_ticks_usec()
	roule = true
	var t1: int = Time.get_ticks_usec()
	_finir_construction()
	fil_pire_fin_ms = maxf(fil_pire_fin_ms, (Time.get_ticks_usec() - t1) / 1000.0)


## Siège d'après un modèle 3D acheté, là où il ressemble au siège de la ligne (retour d'essai du 21/12/2026 : « le
## nouveau modèle n'est pas forcément adapté pour tous »). Répartition ESTIMÉE d'après constructeur et année :
## - 2 ou 3 places, la « goutte d'eau » : pinces fixes Poma d'avant 1995 ;
## - 4 places, le siège du modèle (de type Leitner) : lignes Leitner, débrayables ou fixes ;
## "" : le siège dessiné (tous les autres, dont ceux sans constructeur relevé).
## - siege_fixe_4b : siège fixe 4 places à grand arceau (VehiculeRemontee._siege_fixe_4b), lignes relevées en photo :
##   réglage « siege » = « fixe_4b » de la ligne (table REGLAGES ; outils/complements, completer_station.py).


func _modele_siege() -> String:
	if famille == "siege_fixe_4" and String(reglages.get("siege", "")) == "fixe_4b":
		return "siege_fixe_4b"
	var cons: String = constructeur.to_lower()
	if famille in ["siege_fixe_2", "siege_fixe_3"]:
		if cons.contains("poma") and annee > 0 and annee < 1995:
			return "siege_goutte_%d" % (2 if famille == "siege_fixe_2" else 3)
		return ""
	if cons.contains("leitner") and famille.begins_with("siege") and not famille.ends_with("_bulle") \
			and int((VehiculeRemontee.DESCRIPTIONS.get(famille, ["", 0]) as Array)[1]) == 4:
		return "siege_4"
	return ""


## Câble en gare et longueur des gares : ce dont dépend le tracé du câble (construire, cable_calcule).
func _reglages_trace() -> void:
	H_CABLE_GARE = VehiculeRemontee.hauteur_cable_gare(famille)
	if _modele_siege().begins_with("siege_goutte") and Modeles3D.existe(_modele_siege()):
		H_CABLE_GARE += VehiculeRemontee.HS_GOUTTE - 2.05      # (siège goutte : suspente du modèle, plus courte)
	if famille.begins_with("cabine") and famille not in ["cabine_3s", "cabine_tph", "cabine_funitel"]:
		# (suspente plus longue sur cette ligne : câble en gare relevé d'autant, plancher au niveau du quai)
		H_CABLE_GARE += VehiculeRemontee.h_susp_cabine_ligne(String(name), famille, places_tc()) - VehiculeRemontee.H_SUSP_CABINE
		if GareTcdModerne.quai_releve(self):
			H_CABLE_GARE += GareTcdModerne.RELEVE      # (quai au-dessus de sa fosse)
	l_gare = l_gare_pour(famille)
	if jumelee != null and role == "bas" and not continu:
		l_gare += ALLONGE_BAS            # double embarquement, puis le lanceur plus loin


## Câble de la ligne tel que construire() le posera (têtes, nez, retouches d'angle et de garde, pylônes intercalés),
## calculé sans rien garder : altitude des deux brins (repère de la ligne, véhicules chargés comme pour la géométrie) à
## chaque abscisse de `ds`, rangée dans `cable_mesure` : [[montée, descente], …]. Pour RemonteesDomaine._croisements,
## au chargement, avant toute construction : pylônes (galets composés, pylônes intercalés) et compteur d'ajouts rendus
## tels quels, d'un trait (sans pause). Ne touche qu'à la ligne : se lance sur un autre fil (comme _construire_fil).
## Les lignes à construction propre (téléphérique, 3S, Funival) n'y passent pas.
var cable_mesure: Array = []


func cable_calcule(ds: Array) -> void:
	var sauve_py: Array = pylones.duplicate(true)
	var sauve_ajouts: int = _pylones_ajoutes_garde
	var sauve_prog: bool = progressif
	progressif = false
	_calcul_seul = true
	_reglages_trace()
	await _geometrie()
	_calcul_seul = false
	var out: Array = []
	for d in ds:
		out.append([_y_chainette(float(d), true), _y_chainette(float(d), false)])
	pylones = sauve_py
	_pylones_ajoutes_garde = sauve_ajouts
	progressif = sauve_prog
	_tetes = []
	_h_nez = [0.0, 0.0]
	_nez_par_pylone = [false, false]
	cable_mesure = out


## Tracé du câble : têtes, nez, retouches d'angle et de garde.
func _geometrie() -> void:
	# (boucle : un pylône ESTIMÉ intercalé une fois la ligne réglée fait reprendre le réglage — hauteurs calculées
	# seulement, _intercaler_pour_garde(true) ; une seule passe sinon)
	while true:
		await _calculer_tetes()
		var avant_nez: Array = pylones.duplicate(true) if _hauteurs_calculees() else []
		_preparer_nez()
		# (les nez des gares bougent les premières et dernières portées : le pylône de compression qui les suit était
		# creux au calcul des têtes et saillant une fois les nez posés — P2 du TCD de la Daille, +1°)
		_compressions_appuyees()
		_imposer_tetes()
		if balanciers_estimes and not pulsee():
			await _optimiser_estimee()
			_composer_estimee()
		await _equilibrer_galets()
		_galets_du_bon_cote()
		if balanciers_estimes and not pulsee() and _ligne_deduite():
			# (les retouches d'angle déplacent les têtes de quelques mètres : la garde sous les skis repasse en dernier)
			_garde_fine = true
			_garde_au_sol(true)
			_compressions_finales()
			_survols_finaux()
			_garde_fine = false
			_composer_estimee()
		elif balanciers_estimes and not pulsee():
			_composer_estimee()
		_sorties_horizontales()
		_galets_nez_tsf()
		if avant_nez.is_empty() or not balanciers_estimes or pulsee() or _pylones_ajoutes_garde >= 3 \
				or not _intercaler_pour_garde(true, avant_nez):
			break
		_pylones_ajoutes_garde += 1
		pylones = avant_nez
		_h_nez = [0.0, 0.0]
		_nez_par_pylone = [false, false]


## Sortie de gare horizontale (retour d'utilisateur du 22/12/2026, télécabine de Lognan : « angle fantôme » au départ,
## avec un pylône de compression qui ne sert à rien). Le câble quitte la gare à l'horizontale, au niveau de ses galets,
## puis un appui à galets le met à la pente de la ligne. Là où le premier (ou dernier) pylône fait ce raccord
## (_nez_par_pylone), les retouches qui suivent _preparer_nez (garde, équilibre des galets, compressions, plafond de
## hauteur) le laissaient au-dessus ou au-dessous de la gare : le câble en sortait en pente sans un galet (audit du
## 22/12/2026, banc_audit_pylones --nez : 10,4° à Lognan aval, 15° aux Mélèzes aval, −12° aux Planards amont ; 29 nez
## fautifs sur les 98 lignes de Chamonix). Une fois la ligne réglée, à chaque nez dont le câble sort à plus de
## PENTE_SORTIE sans galet :
## 1. la tête du pylône est remise à hauteur du câble en gare, si le pylône garde au moins 4,5 m (même plancher que
##    _equilibrer_galets au bout de ligne) sans dépasser la hauteur de son type, et que ses deux portées gardent leur
##    garde ; ses galets sont recomptés si l'angle a grandi (1,3° par galet de support, 1,0° en compression) ;
## 2. sinon (sol qui monte trop vite au pied de la gare), la batterie de galets du nez de gare prend l'angle, comme à une
##    gare sans pylône de nez (_preparer_nez).
## Téléskis, 3S et va-et-vient exclus (le 3S : un support métallique oriente ses câbles en gare).
const PENTE_SORTIE: float = deg_to_rad(1.5)       # (la flèche d'une portée courte entre deux appuis à niveau : 1,2° au plus)
static var sorties_horizontales: bool = not "--sans-sortie-gare" in OS.get_cmdline_user_args()   # (bancs : avant / après)
var sorties_retouchees: Array = []    # [texte, …] : ce que _sorties_horizontales a changé (bancs)


## Plus forte pente (rad, valeur absolue) du câble sur le premier demi-mètre hors de la gare, les deux brins.
func _pente_sortie(aval: bool) -> float:
	var L: float = longueur_h()
	var e: float = 0.5
	var p: float = 0.0
	for montee in [true, false]:
		p = maxf(p, absf(atan((y_cable(e if aval else L - e, montee) - _y_nez(aval)) / e)))
	return p


## Plus petite hauteur (m) du dessous du véhicule chargé au-dessus du sol (sous les deux brins), de 2 m du nez de gare
## au pylône qui suit le pylône de nez i : une tête abaissée à hauteur de gare ne doit pas mettre les cabines dans la pente qui monte au pied de la
## gare (Lognan aval : sol 2,6 m au-dessus de la gare à 12 m du nez).
func _garde_vehicule_sortie(aval: bool, i: int) -> float:
	# (jusqu'au pylône suivant : la portée qui suit le pylône de nez garde aussi sa garde — banc_audit_pylones, Plan de
	# la Gabba : P1 éloigné de la gare, 1,9 m sous les sièges)
	var n: int = pylones.size()
	var j: int = (i + 1 if aval else i - 1) if n > 1 else i
	var dessous: float = VehiculeRemontee.hauteur_cable_gare(famille)
	if famille.begins_with("cabine") and famille not in ["cabine_3s", "cabine_tph", "cabine_funitel"]:
		dessous += VehiculeRemontee.h_susp_cabine_ligne(String(name), famille, places_tc()) - VehiculeRemontee.H_SUSP_CABINE
	var d_nez: float = 0.0 if aval else longueur_h()
	var l: float = absf(float(pylones[j]["d"]) - d_nez)
	var m: float = INF
	var x: float = 2.0
	while x < l:
		var d: float = d_nez + (x if aval else -x)
		var sol: float = maxf(terrain(d), maxf(_sol_ligne(voie * 0.5 + decalage_axe(d), -d), _sol_ligne(-voie * 0.5 + decalage_axe(d), -d)))
		m = minf(m, minf(_y_chainette(d, true), _y_chainette(d, false)) - dessous - sol)
		x += 1.0
	return m


## Galets du pylône i recomptés pour l'angle que le câble y fait (jamais moins qu'avant, sens selon la courbure).
func _galets_pour_angle(i: int) -> void:
	var q: Dictionary = (pylones[i] as Dictionary).duplicate(true)
	var change: bool = false
	for montee in [true, false]:
		var cle: String = "montee" if montee else "descente"
		var compo: Array = q.get(cle, [])
		if compo.size() != 1 or not String(compo[0][1]) in ["S", "C"]:
			continue
		var dv: float = deviation_pylone(i, montee)
		if absf(dv) < deg_to_rad(0.05):
			continue
		var nat: String = "S" if dv > 0.0 else "C"
		var n0: int = int(compo[0][0]) if compo[0][0] != null else 2
		var n_g: int = int(ceil(absf(rad_to_deg(dv)) / (1.3 if nat == "S" else 1.0)))
		n_g = clampi(maxi(n_g + (n_g % 2), n0), 4, 24)
		if n_g != n0 or nat != String(compo[0][1]):
			q[cle] = [[n_g, nat]]
			change = true
	if change:
		pylones[i] = q


## Pylône de nez trop près de la batterie du nez de gare (ses galets dans ceux de la batterie, ou le câble qui casse au
## bout de la batterie : Matterhorn Express 2 aval, P1 à 11 m, 29°, audit du 22/12/2026) : rapproché de la gare par
## _caler_pylone_nez pour un raccord qu'il ne fait pas, il s'en écarte juste assez (à 1,5 m de la batterie, galets
## compris), sinon retourne à sa place des données ; même hauteur au-dessus du sol. Seulement s'il la chevauche : plus
## loin, à sa place des données, la batterie de 12 galets du Peindeint ne portait plus le brin descendant au bout
## (19 mm, banc_batteries). Rend le changement en texte ("" : rien).
func _eloigner_de_batterie(aval: bool, k: int, i: int) -> String:
	var n: int = pylones.size()
	var d: float = float(pylones[i]["d"])
	var t: float = terrain(d)
	var y_g: float = _y_nez(aval)
	var avant: float = _tetes[i]
	_galets_pour_angle(i)
	var n_tr: int = 0
	for c in ["montee", "descente"]:
		var nn: int = 0
		for g in pylones[i].get(c, []):
			nn += int(g[0]) if g[0] != null else 2
		n_tr = maxi(n_tr, nn)
	var l_min: float = 2.0 * float(_h_nez[k]) + 0.5 * n_tr * PyloneRemontee.PAS_GALET + 1.5
	var d_nez: float = 0.0 if aval else longueur_h()
	var l0: float = absf(d - d_nez)
	var l_max: float = INF
	if n > 1:      # (jamais à moins de 8 m du pylône voisin)
		l_max = absf(float(pylones[1 if aval else n - 2]["d"]) - d_nez) - 8.0
	# (juste assez loin de la batterie, sinon à sa place des données ; seulement si cabines et sièges gardent leur
	# hauteur au-dessus du sol jusqu'au pylône suivant, et la portée suivante sa garde)
	var deplace: String = ""
	var p_avant: Dictionary = pylones[i]
	var h_avant: float = float(_h_nez[k])
	if l0 >= l_min:
		return ""          # (pas de chevauchement : le pylône reste où il est)
	_garde_sol_seul = true
	var gv: float = minf(_garde_vehicule_sortie(aval, i), 2.0)
	var gs: float = minf(_garde_portee(i + 1 if aval else i), 0.0)
	for l_cand in [l_min, absf(float(p_avant.get("d_avant_nez", d)) - d_nez)]:
		var l_c: float = minf(float(l_cand), l_max)
		if l_c <= l0 + 0.05 or l_c < l_min - 1e-3:
			continue
		var q: Dictionary = p_avant.duplicate()
		var d_new: float = d_nez + (l_c if aval else -l_c)
		q["d"] = d_new
		if q.has("x"):
			q["x"] = decalage_montee(d_new)
		pylones[i] = q
		_tetes[i] = terrain(d_new) + (avant - t)
		_h_nez[k] = _demi_batterie(_pente_nez(aval, true))
		if _garde_vehicule_sortie(aval, i) >= gv - 1e-3 and _garde_portee(i + 1 if aval else i) >= gs - 1e-3:
			deplace = ", pylône d=%.1f → %.1f m, tête %+.2f → %+.2f m (gare)" % [d, d_new, avant - y_g, _tetes[i] - y_g]
			break
		pylones[i] = p_avant
		_tetes[i] = avant
		_h_nez[k] = h_avant
	_garde_sol_seul = false
	return deplace


## Le pylône qui suit un pylône de nez retouché voit l'angle du câble changer : ses galets passent du bon côté et en
## nombre (Planpraz P12, Bertolini P20 : support où le câble décollait après la retouche du pylône de nez).
func _galets_voisin(aval: bool, i: int) -> void:
	var j: int = i + 1 if aval else i - 1
	if j >= 0 and j < pylones.size() and j != i:
		_galets_pour_angle(j)


func _sorties_horizontales() -> void:
	sorties_retouchees.clear()
	if not sorties_horizontales or tricable() or vaetvient() or teleski() or pylones.is_empty() \
			or _tetes.size() != pylones.size():
		return
	var n: int = pylones.size()
	var imp: Dictionary = DonneesStation.table("TETES_IMPOSEES").get(String(name), {})
	for aval in [true, false]:
		var k: int = 0 if aval else 1
		if float(_h_nez[k]) > 0.0:
			# (batterie déjà posée par _preparer_nez, pylône de nez collé contre elle)
			var i_b: int = 0 if aval else n - 1
			if bool(_nez_par_pylone[k]) and not imp.has(int(pylones[i_b].get("k", -1))):
				var d_b: float = float(pylones[i_b]["d"])
				var c_b: String = "%s/%s" % [str(pylones[i_b].get("montee", [])), str(pylones[i_b].get("descente", []))]
				var dpl: String = _eloigner_de_batterie(aval, k, i_b)
				if dpl != "":
					_galets_voisin(aval, i_b)
					sorties_retouchees.append("%s %s P%d (d=%.1f m) : batterie de nez de %d galets%s, galets %s → %s/%s" % [name,
						"aval" if aval else "amont", i_b + 1, d_b, _galets_batterie(_pente_nez(aval, true)), dpl, c_b,
						str(pylones[i_b].get("montee", [])), str(pylones[i_b].get("descente", []))])
			continue
		var p0: float = _pente_sortie(aval)
		if p0 <= PENTE_SORTIE:
			continue
		var i: int = 0 if aval else n - 1
		var d: float = float(pylones[i]["d"])
		var t: float = terrain(d)
		var y_g: float = _y_nez(aval)
		var avant: float = _tetes[i]
		var compo_avant: String = "%s/%s" % [str(pylones[i].get("montee", [])), str(pylones[i].get("descente", []))]
		var place: String = "%s %s P%d (d=%.1f m)" % [name, "aval" if aval else "amont", i + 1, d]
		var fait: bool = false
		if not imp.has(int(pylones[i].get("k", -1))) and y_g - t >= 4.5 and y_g - t <= h_max_pylone(i) + 1e-3:
			_garde_sol_seul = true
			var g0: float = minf(_garde_portee(i), 0.0)
			var g1: float = minf(_garde_portee(i + 1), 0.0)
			var gv: float = minf(_garde_vehicule_sortie(aval, i), 2.0)
			_tetes[i] = y_g
			if _garde_portee(i) >= g0 - 1e-3 and _garde_portee(i + 1) >= g1 - 1e-3 and _pente_sortie(aval) <= PENTE_SORTIE \
					and _garde_vehicule_sortie(aval, i) >= gv - 1e-3:
				fait = true
			else:
				_tetes[i] = avant
			_garde_sol_seul = false
		if fait:
			_galets_pour_angle(i)
			_galets_voisin(aval, i)
			sorties_retouchees.append("%s : sortie %.1f° → %.1f°, tête %+.2f → %+.2f m (gare), hauteur %.1f → %.1f m, galets %s → %s/%s" % [
				place, rad_to_deg(p0), rad_to_deg(_pente_sortie(aval)), avant - y_g, 0.0, avant - t, y_g - t, compo_avant,
				str(pylones[i].get("montee", [])), str(pylones[i].get("descente", []))])
			continue
		# (batterie : deux passes, la portée qui suit part du milieu de la batterie et non plus du nez)
		_h_nez[k] = _demi_batterie(p0)
		_h_nez[k] = _demi_batterie(_pente_nez(aval, true))
		var deplace: String = _eloigner_de_batterie(aval, k, i)
		_galets_pour_angle(i)
		_galets_voisin(aval, i)
		sorties_retouchees.append("%s : sortie %.1f° → %.1f°, batterie de nez de %d galets%s, galets %s → %s/%s" % [
			place, rad_to_deg(p0), rad_to_deg(_pente_sortie(aval)), _galets_batterie(_pente_nez(aval, true)), deplace,
			compo_avant, str(pylones[i].get("montee", [])), str(pylones[i].get("descente", []))])


func _construire_corps() -> void:
	await _geometrie()
	if d_crete > 0.0:
		crete = TelesiegeCrete.new(self)
	if teleski() or tricable():
		await _construire_boucle(true)       # (magasin, départ, quais du 3S se posent dessus)
	await _gare(true)
	await _pause("gare aval")
	await _gare(false)
	await _pause("gare amont")
	await _poser_pylones()
	await _precalculer_boucle()
	_construire_boucle()
	_yc_boucle = []
	await _pause("boucle")
	# (quais des télécabines : ils suivent le chemin des cabines, connu une fois la boucle posée)
	if famille.begins_with("cabine"):
		for av in [true, false]:
			var nom_g: String = "GareAval" if av else "GareAmont"
			var gq: Node = _chantier.get_node_or_null(nom_g) if _chantier != null else get_node_or_null(nom_g)
			if gq != null:
				_quais_cabine(gq as Node3D, av)
		await _pause("quais")
	if tricable():
		_charpente_3s(true)
		await _pause("charpente 3S")
		_charpente_3s(false)
		await _pause("charpente 3S")
	await _cable()
	await _pause("câble")
	if crete != null:
		await crete.construire()
	await _lanceurs()
	if not famille.begins_with("perche") and VehiculeRemontee.DESCRIPTIONS.get(famille, ["", 6, ""])[2] != "fixe" \
			and famille != "cabine_3s" and famille != "cabine_tph" and not funitel():
		_rail_ouverture(true)
		await _pause("rails d'ouverture")
		_rail_ouverture(false)
	elif famille == "cabine_3s":
		_rail_ouverture_3s(true)
		_rail_ouverture_3s(false)
	await _pause("rails d'ouverture")
	await _caler_periode()
	await _pause("période")
	await _construire_table()
	await _pause("table de parcours")
	await _peupler()
	# cames des portes, rampes des garde-corps (géométrie du véhicule : après le peuplement)
	CommandesGare.rails(self)
	if _chantier == null:
		# (pendant le fil, la ligne reste « à l'arrêt » pour le reste du jeu
		# jusqu'au rattachement : sons, niveaux de détail lisent `roule`)
		roule = true
		set_process(true)
	if not (famille.begins_with("cabine") or famille.begins_with("perche")):
		# (Fresse, jumelé : on n'embarque pas à l'intermédiaire, les sièges
		# arrivent pleins de Bollin)
		# (gare d'angle : on n'y monte pas, pas de portillons)
		if role != "haut" and not angle_aval:
			await _portillons(true)
			await _pause("portillons")
		# (Bollin–Fresse, mode mixé : on n'embarque qu'en bas, pas à l'intermédiaire — 02/12/2026)
		if role != "bas" and not angle_amont:
			await _portillons(false)
			await _pause("portillons")
		if role == "bas":
			await _double_embarquement()
			await _pause("double embarquement")
			_rail_contour()
			await _pause("rail du contour")
	elif famille.begins_with("cabine") and not tricable() and not vaetvient():
		# télécabines : l'arche d'accueil des télésièges, sans portillons (retour d'utilisateur du 19/11/2026 : « pour
		# les TC il n'y a pas l'arche d'accueil, comme aux TS »)
		for aval in [true, false]:
			await _arche_accueil(aval)
	await PanneauxRemontees.poser(self)
	if avec_collisions:
		_collisions_fixes()
		await _pause("collisions fixes")
		for i in range(_vehicules.size()):
			_corps_vehicule(i)
			await _pause("corps des véhicules")


func _finir_construction() -> void:
	pret = true
	_numeroter_vehicules()
	if construction_cachee:
		construction_cachee = false
		visible = true
		for c in _corps:
			if c != null:
				(c[0] as StaticBody3D).collision_layer = CollisionsJeu.COUCHE_VEHICULE if collisions_actives else 0
		if _noyau != null and _noyau.has_method("oublier_corps"):
			_noyau.oublier_corps()
	# en tranches (relevé du PC du 14/11/2026 : 103 ms d'un bloc à cette étape, VERS_DEPART)
	RemonteeKit.vider_primitives()
	await _pause("fin : primitives")
	if not _noyau_fil:
		_preparer_noyau()
	set_process(true)
	await _pause("fin : noyau")
	_percer_fosses()
	await _pause("fin (portillons, collisions fixes, fosses)")
	constructions += 1
	construite.emit()


## Occupation réelle (OccupationRemontees : heure, sens, genre de ligne), part des places [montée, descente] ;
## mise à jour toutes les 30 s. Elle charge la tension, la puissance, le freinage et le pendule ; la géométrie
## précalculée (chaînette, têtes de pylônes) reste à OCCUPATION.
var _occ: Array = [OCCUPATION, 0.0]
var _occ_t: float = 1.0e9
## Passagers par véhicule : index → [montée, tour, nombre], tirés au passage en gare (OccupationRemontees.occupants).
var _pax_veh: Dictionary = {}


func occupation(montee: bool) -> float:
	return float(_occ[0 if montee else 1])


func places_vehicule() -> int:
	if pulsee() and famille.begins_with("cabine"):
		return VehiculeRemontee.PLACES_PULSE          # (petite cabine du pulsé : VehiculeRemontee.petite_cabine)
	if places_tc() > 0:
		return places_tc()
	return VehiculeRemontee.DESCRIPTIONS.get(famille, ["", 6, ""])[1]


## Passagers du véhicule i (sens donné) : un nouveau tirage à chaque passage en gare (changement de sens).
func passagers(i: int, montee: bool) -> int:
	# (TKD : une perche ne part du magasin que pour un skieur — l'affluence règle la cadence des lancers)
	if famille == "perche_debrayable":
		return 1 if montee else 0
	# (traversée d'une intermédiaire : sens du véhicule, pas de sa position — elle change de côté sur les pneus)
	if jum_aval != null or jum_amont != null:
		var nz: String = String(zone(float(_vehicules[i][1]))[0])
		if nz != "ligne" and traverse(i) and _lie_zone(nz):
			montee = monte_en_gare(i, nz)
	if crete != null:
		return crete.passagers(i, montee)
	var e: Array = _pax_veh.get(i, [])
	if e.is_empty() or bool(e[0]) != montee:
		var tour: int = (int(e[1]) + 1) if not e.is_empty() else int(OccupationRemontees.heure() * 6.0)
		e = [montee, tour, OccupationRemontees.occupants(self, places_vehicule(), i, tour, montee)]
		_pax_veh[i] = e
	return int(e[2])


## Skieurs tirés par les perches (téléskis) : sur chaque perche montante en ligne, proche, que la ligne a chargée
## (passagers), un skieur en position de glisse, skis sur la neige à RemonteesDomaine.RECUL_PERCHE derrière la
## pince comme le skieur joueur, la perche tendue jusqu'à lui (tendre_perche, sans toucher à sa géométrie) ; deux
## côte à côte à l'archet biplace. La perche du joueur (perche_joueur) est laissée à son code. Corps et skis dans
## un MultiMesh par ligne, en coordonnées du monde, mis à jour à chaque image pour les seules perches proches.
var perche_joueur: int = -1
var _tires_mmi: Array = []                 # [corps casque, corps bonnet, skis]
var _tires_tendues: Dictionary = {}        # index des perches tendues pour un skieur dessiné
var tires_positions: PackedVector3Array = PackedVector3Array()   # pieds des skieurs tirés dessinés (bancs)
var tires_pinces: PackedVector3Array = PackedVector3Array()      # pince de leur perche, même ordre
var tires_indices: PackedInt32Array = PackedInt32Array()         # index du véhicule, même ordre
const TIRES_MAX: int = 48


## Maillages des skieurs tirés, communs à tous les téléskis : chaque ligne refaisait les siens (squelette et
## niveaux de détail), 15 à 30 ms d'une image à sa première image près de la caméra (relevé du cœur, 17/11/2026).
static var _tires_maillages: Array = []
static var _tires_verrou: Mutex = Mutex.new()   # (rempli depuis les fils de construction : sous verrou, 15/12/2026)


static func _maillages_tires() -> Array:
	_tires_verrou.lock()
	var a: Array = _tires_maillages
	if a.is_empty():
		var mat: ShaderMaterial = SkieurMesh.materiau()
		var sq: Dictionary = SkieurMesh.squelette_glisse()
		a = [SkieurMesh.passager_squelette(sq, "skis", "casque", mat),
			SkieurMesh.passager_squelette(sq, "skis", "bonnet", mat), SkieurMesh.skis_aux_pieds(mat)]
		_tires_maillages = a
	_tires_verrou.unlock()
	return a


## Maillages des skieurs tirés et des passagers faits d'avance, à la préparation du domaine (écran d'attente du
## skieur) : leur première fabrication faisait encore une image de 17 à 38 ms près de la première ligne.
static func prechauffer_maillages() -> void:
	_maillages_tires()
	VehiculeRemontee._maillages_passagers()


func _preparer_tires() -> void:
	var mesh: Array = _maillages_tires()
	for k in range(3):
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_custom_data = true
		mm.mesh = mesh[k]
		mm.instance_count = TIRES_MAX
		var rng := RandomNumberGenerator.new()
		rng.seed = hash([String(name), k])
		for j in range(TIRES_MAX):
			mm.set_instance_custom_data(j, Color(rng.randf(), rng.randf(), rng.randf(), 1.0))
		mm.visible_instance_count = 0
		var mi := MultiMeshInstance3D.new()
		mi.name = "SkieursTires%d" % k
		mi.top_level = true
		mi.multimesh = mm
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)
		mi.global_transform = Transform3D.IDENTITY
		_tires_mmi.append(mi)


## Prise de la perche par un skieur tiré : la rondelle est amenée aux hanches sur PRISE_TIRE × recul de course de la
## pince ; l'écart pince − skieur atteint le recul après 2 × recul (ESTIMÉ : ~1,5 s à 3 m/s).
const PRISE_TIRE: float = 0.8


## Course de la pince depuis le nez de la gare aval (début du brin montant), m.
func course_prise(s: float) -> float:
	if _zones.is_empty():
		return INF
	return fposmod(s - float(_zones[0][1]), longueur_boucle)


## Écart horizontal pince − skieur après une course u de la pince depuis la prise (skieur à l'arrêt, puis accéléré
## uniformément jusqu'à la vitesse du câble) : u − u²/4R, puis R au-delà de 2R.
static func ecart_prise(u: float, recul: float) -> float:
	if u >= 2.0 * recul:
		return recul
	u = maxf(u, 0.0)
	return u - u * u / (4.0 * recul)


## Rail de décrochage des téléskis à enrouleurs (TKE, archets), en gare amont (retour d'essai du 17/12/2026 : la perche
## était lâchée sans rail) : barre qui part des hanches du skieur au point de lâcher (le nez de la gare, la pince au-dessus
## de lui) et monte jusqu'à la place de la rondelle (de l'archet) au repos, sous la pince, avant la poulie. Lâchée, la
## perche y glisse pendant que l'enrouleur rappelle la corde ; libre au bout du rail. Cotes ESTIMÉES.
const L_RAIL_LACHER: float = 4.0


func rail_lacher() -> bool:
	return teleski() and famille != "perche_debrayable" and _zones.size() > 1


## Course de la pince sur le rail (m), du nez de la gare amont à la fin du rail (avant la poulie).
func l_rail_lacher() -> float:
	return clampf(l_gare - 1.5, 2.0, L_RAIL_LACHER)


## Course de la pince depuis le nez de la gare amont (m ; négative avant).
func course_amont(s: float) -> float:
	var d: float = fposmod(s - float(_zones[1][0]), longueur_boucle)
	return d - longueur_boucle if d > longueur_boucle * 0.5 else d


## Point du rail de décrochage (repère de la ligne) à la fraction k : 0, aux hanches du skieur tiré au nez de la gare
## (RECUL_PERCHE derrière la pince) ; 1, rondelle au repos sous la pince en fin de rail (perche rentrée dans la
## goulotte de l'enrouleur : VehiculeRemontee.TKE_REPOS, puis la perche, TKE_PERCHE).
func point_rail_lacher(k: float, recul: float = RemonteesDomaine.RECUL_PERCHE) -> Vector3:
	var L: float = longueur_h()
	var xm: float = _x_brin(true)
	var lr: float = l_rail_lacher()
	var za: float = -L + recul + TractionTeleski.RETRAIT
	var a: Vector3 = Vector3(xm, _sol(xm, za) + 0.02 + TractionTeleski.HAUTEUR, za)
	var b: Vector3 = Vector3(xm, terrain(L) + H_CABLE_GARE + pente_arrivee_tkd() * lr - VehiculeRemontee.TKE_REPOS - VehiculeRemontee.TKE_PERCHE, -L - lr)
	return a.lerp(b, clampf(k, 0.0, 1.0))


## Fraction du rail parcourue par la rondelle après une course w de la pince : elle rattrape la pince (écart R → 0),
## à la vitesse de la pince au début et à la fin du rail.
func k_rail_lacher(w: float, r: float = RemonteesDomaine.RECUL_PERCHE) -> float:
	var lr: float = l_rail_lacher()
	return clampf((w + r * smoothstep(0.0, lr, w)) / (lr + r), 0.0, 1.0)


func _sol_skieur(p: Vector3, relief: ReliefBuilder) -> float:
	if relief != null:
		return relief.hauteur_sol(p.x, p.z)
	var loc: Vector3 = global_transform.affine_inverse() * p
	return (global_transform * Vector3(loc.x, terrain(clampf(-loc.z, 0.0, longueur_h())), loc.z)).y


func _maj_skieurs_perches() -> void:
	if not is_inside_tree():
		return
	var cam: Camera3D = get_viewport().get_camera_3d()
	if cam == null:
		return
	# (la ligne reconstruite libère ses enfants : on les refait)
	if _tires_mmi.is_empty() or not is_instance_valid(_tires_mmi[0]):
		_tires_mmi.clear()
		_tires_tendues.clear()
		_preparer_tires()
	var p_cam: Vector3 = cam.global_position
	var portee: float = minf(VehiculeRemontee.portee_passagers(), 110.0)
	var rd: Node = get_parent()
	var relief: ReliefBuilder = rd.get("relief") if rd != null else null
	var tbar: bool = famille == "perche_tbar"
	var n_c: Array = [0, 0, 0]
	var vues: Dictionary = {}
	tires_positions.clear()
	tires_pinces.clear()
	tires_indices.clear()
	var autres: Dictionary = {}          # véhicule -> recul d'un autre joueur sur cette perche
	if RemonteesDomaine.compagnons.is_valid():
		for c in RemonteesDomaine.compagnons.call(self):
			if float(c[2]) > 0.2:
				autres[int(c[0])] = float(c[2])
	for i in range(_vehicules.size()):
		if i == perche_joueur:
			continue
		if not is_instance_valid(_vehicules[i][0]):
			continue
		var v: VehiculeRemontee = _vehicules[i][0]
		if v == null or not v.visible:
			continue
		var s: float = _vehicules[i][1]
		var d_cam: float = v.global_position.distance_to(p_cam)
		var z_s: String = String(zone(s)[0])
		if d_cam > portee and z_s == "ligne":
			if PercheMeca.tendre_au_loin(self, v, i, s, relief, tbar, d_cam):
				vues[i] = true
			continue
		if z_s != "ligne":
			# rail de décrochage de la gare amont : la perche lâchée par son skieur y glisse, la corde se ré-enroule,
			# jusqu'à sa place au repos sous la pince ; libre au bout du rail (PercheMeca)
			if z_s == "gare_amont" and _tires_tendues.has(i) and rail_lacher():
				var w: float = course_amont(s)
				if w >= 0.0 and w < l_rail_lacher():
					var rl: float = v.traction.x if v.traction != null and v.traction.pret else RemonteesDomaine.RECUL_PERCHE
					var kr: float = k_rail_lacher(w, rl)
					v.tendre_perche(v.to_local(global_transform * point_rail_lacher(kr, rl)), 1.0 - smoothstep(0.0, 0.4, kr))
					vues[i] = true
			continue
		# brin MONTANT seulement (retour d'utilisateur, 23/11/2026 : « des skieurs auto en descente de TKE et TKD,
		# pas possible de descendre avec ça ») : par le sens de la boucle (vers −Z, l'amont), pas par le signe de
		# x, qui bascule là où l'axe de la ligne est décalé (virage) ou la poulie excentrée (TKD)
		var tg: Vector3 = _point_cable(s)[1]
		if tg.z >= -0.1 * tg.length():
			# (elle redescend : son prochain passager sera tiré au sort au prochain départ)
			if _pax_veh.has(i):
				_pax_veh[i][0] = false
			continue
		if not _au_magasin.is_empty() and float(_au_magasin[i]) >= 0.0:
			continue
		if autres.has(i):
			# autre joueur du salon : son corps est dessiné par le réseau, la perche se tend jusque derrière lui
			var pa: Vector3 = v.global_transform * Vector3(0, 0, float(autres[i]))
			pa.y = _sol_skieur(pa, relief) + 0.02 + TractionTeleski.HAUTEUR
			v.tendre_perche(v.to_local(pa) + Vector3(0, 0, TractionTeleski.RETRAIT))
			vues[i] = true
			continue
		var n: int = passagers(i, true)
		if n <= 0:
			continue
		# (derrière la pince dans l'axe du véhicule, comme le skieur joueur : la perche ne pivote que dans ce plan)
		var arriere: Vector3 = PercheMeca.arriere_tire(self, v)
		# écart et traction calculés (TractionTeleski) ; prise (retour d'essai du 17/12/2026) : au départ, le skieur attend
		# sous la pince, tire la perche à lui, puis l'agrès le met en marche
		var u: float = course_prise(s)
		var tr: TractionTeleski = PercheMeca.suivre_traction(self, v, s, relief, n if tbar else 1, u)
		var pos: Vector3 = v.global_position + arriere * tr.x
		pos.y = _sol_skieur(pos, relief) + 0.02
		var cible: Vector3 = v.to_local(pos + arriere * TractionTeleski.RETRAIT + Vector3.UP * TractionTeleski.HAUTEUR)
		# (l'appui part de sa place au repos : tiré jusque sous les fesses sur les premiers mètres)
		var pris: float = smoothstep(0.0, PRISE_TIRE * RemonteesDomaine.RECUL_PERCHE, u)
		if not _tires_tendues.has(i):
			v.bout_prise = v.bout_perche()
		v.tendre_perche(v.bout_prise.lerp(cible, pris), pris)
		vues[i] = true
		var cap: float = atan2(arriere.x, arriere.z)
		var lat: Vector3 = Vector3(cos(cap), 0.0, -sin(cap))
		for k2 in range(mini(n, 2 if tbar else 1)):
			var o: Vector3 = pos + lat * ((0.38 if k2 == 0 else -0.38) if tbar and n > 1 else 0.0)
			var b: Basis = Basis(Vector3.UP, cap)
			var cle: int = 0 if hash([i, k2]) % 4 != 0 else 1
			if n_c[cle] < TIRES_MAX:
				(_tires_mmi[cle] as MultiMeshInstance3D).multimesh.set_instance_transform(n_c[cle], Transform3D(b, o))
				n_c[cle] += 1
			if n_c[2] < TIRES_MAX:
				(_tires_mmi[2] as MultiMeshInstance3D).multimesh.set_instance_transform(n_c[2], Transform3D(b, o))
				n_c[2] += 1
				tires_positions.append(o)
				tires_pinces.append(v.global_position)
				tires_indices.append(i)
	# perches lâchées par un skieur dessiné (sorties de la portée, arrivées) : repliées
	for i2 in _tires_tendues.keys():
		if not vues.has(i2) and int(i2) != perche_joueur and int(i2) < _vehicules.size() and is_instance_valid(_vehicules[int(i2)][0]):
			(_vehicules[int(i2)][0] as VehiculeRemontee).longueur_perche(0.0)
	_tires_tendues = vues
	for k3 in range(3):
		(_tires_mmi[k3] as MultiMeshInstance3D).multimesh.visible_instance_count = n_c[k3]


## Rames et cabines où l'on entre à pied (Funival, téléphériques) : passagers dessinés écartés de la caméra et du
## skieur quand ils sont dedans (VehiculeRemontee.degager_passagers).
static var r_degage_pax: float = 1.1


func _degager_autour(v: VehiculeRemontee, p_cam: Vector3) -> void:
	var pts: Array = []
	var sk: Node3D = null
	var m: Node = null
	if is_inside_tree():
		m = get_tree().root.get_node_or_null("Main")
		if m == null:
			m = get_tree().current_scene
	if m != null and m.get("skieur") is Node3D:
		sk = m.get("skieur")
	var inv: Transform3D = v.global_transform.affine_inverse()
	var a: AABB = AABB(Vector3(-4.0, -6.0, -24.0), Vector3(8.0, 12.0, 48.0))    # (rame du Funival, cabine du TPH)
	for q in [p_cam, sk.global_position + Vector3(0, 1.0, 0) if sk != null else Vector3.INF]:
		var ql: Vector3 = inv * (q as Vector3) if (q as Vector3) != Vector3.INF else Vector3.INF
		if ql != Vector3.INF and a.grow(1.0).has_point(ql):
			pts.append(ql)
	v.degager_passagers(pts, r_degage_pax if not pts.is_empty() else 0.0)


## Passagers dessinés des véhicules proches (VehiculeRemontee.poser_passagers), toutes les 0,3 s : ceux que la
## ligne a tirés pour le véhicule (passagers), personne dans la gare où l'on descend (montants en gare amont,
## descendants en gare aval).
var _pax_dessin_t: float = 0.0
const PAX_CREATION_US: int = 2000


func _maj_passagers_dessines(delta: float) -> void:
	if teleski():
		_maj_skieurs_perches()
		return
	_pax_dessin_t += delta
	if _pax_dessin_t < 0.1:
		return
	_pax_dessin_t = 0.0
	var cam: Camera3D = get_viewport().get_camera_3d() if is_inside_tree() else null
	if cam == null:
		return
	var p_cam: Vector3 = cam.global_position
	var portee: float = VehiculeRemontee.portee_passagers() + 30.0
	var xm: float = signf(_x_brin(true))
	# (création des passagers étalée : 40 véhicules d'un coup à la fin d'une construction, 15 à 31 ms d'une image —
	# relevé du cœur, 5070 Ti, 17/11/2026 ; PAX_CREATION_US au plus par image, la suite à l'image suivante)
	var t0: int = Time.get_ticks_usec()
	var reste: bool = false
	for i in range(_vehicules.size()):
		if not is_instance_valid(_vehicules[i][0]):
			continue
		var v: VehiculeRemontee = _vehicules[i][0]
		if v == null or not v.visible or v.global_position.distance_to(p_cam) > portee:
			continue
		if v.passagers_a_creer() and Time.get_ticks_usec() - t0 > PAX_CREATION_US:
			reste = true
			continue
		var montee: bool = _cote(v.position) == xm
		var z: String = String(zone(float(_vehicules[i][1]))[0])
		var n: int = passagers(i, montee)
		if (z == "gare_amont" and montee) or (z == "gare_aval" and not montee):
			n = 0
			# (télésiège, en haut : assis jusqu'au point où l'on se lève — SkieursPistes._sortie_amont y pose les mêmes)
			if montee and not famille.begins_with("cabine") and not vaetvient() and float(zone(float(_vehicules[i][1]))[1]) < x_debarquement(false):
				n = passagers(i, true)
		elif ((z == "gare_aval" and montee) or (crete != null and z == "gare_amont" and not montee)) \
				and not famille.begins_with("cabine") and not vaetvient():
			# en bas : assis une fois la ligne d'arrêt passée, quand le rang de la file y arrive
			var zv: Array = zone(float(_vehicules[i][1]))
			if float(zv[1]) < x_arret(float(zv[2])):
				n = 0
		if famille.begins_with("cabine") and z != "ligne":
			n = a_bord_cabine(i)
		v.poser_passagers(n, hash([String(name), i]))
		var assis: Array = _places_joueurs(i, v)
		v.degager_passagers(assis, 0.25 if not assis.is_empty() else 0.0)
	if reste:
		_pax_dessin_t = 0.3


## Places des joueurs (le nôtre, ceux du salon) dans le véhicule i, repère des passagers dessinés : personne d'autre n'y
## est dessiné.
func _places_joueurs(i: int, v: VehiculeRemontee) -> Array:
	var out: Array = []
	var rd: RemonteesDomaine = get_parent() as RemonteesDomaine
	if rd == null:
		return out
	var l: Array = []
	if rd.a_bord.size() >= 5 and rd.a_bord[0] == self and int(rd.a_bord[1]) == i:
		l.append([int(rd.a_bord[2]), bool(rd.a_bord[4])])
	if RemonteesDomaine.compagnons.is_valid():
		for k in rd._places_prises(self, i):
			l.append([int(k), false])
			if v.cabine:
				l.append([int(k), true])
	for e in l:
		var b: Basis = Basis(Vector3.UP, PI) if e[1] else Basis.IDENTITY
		out.append(v.place_assise(e[0], e[1]) - (v.pivot if v._susp != null else Vector3.ZERO) + b * Vector3(0, 0, SkieurJoueur.RECUL_ASSIS))
	return out


## Télécabine, 3S en gare : passagers à bord de la cabine i. On sort un à un dans la première moitié de la gare, on entre
## un à un dans la seconde, portes ouvertes (retour d'essai PC/PWA du 02/12/2026). SkieursPistes dessine les mêmes gens
## sur le quai, aux mêmes abscisses (x_montee_cabine, x_descente_cabine).
## Intermédiaire à arrêt réel (nz) : les deux sur le quai court, portes ouvertes — on descend, puis on monte.
func x_descente_cabine(l: float, nz: String = "") -> Vector2:
	if nz != "" and arret_inter(nz):
		return Vector2(L_FREIN + PORTES_ARRET, L_FREIN + QUAI_ARRET * 0.5)
	var a: float = L_FREIN + 2.0
	return Vector2(a, maxf(a + 1.0, minf(a + 6.0, l * 0.46)))


func x_montee_cabine(l: float, nz: String = "") -> Vector2:
	if nz != "" and arret_inter(nz):
		return Vector2(L_FREIN + QUAI_ARRET * 0.5, fin_quai_arret() - PORTES_ARRET)
	var b: float = l - L_FREIN - 2.0
	return Vector2(minf(b - 1.0, maxf(b - 6.0, l * 0.54)), b)


## Passagers qu'aura le véhicule i au prochain départ dans ce sens, sans tirage (même calcul que passagers()).
func prevus_sens(i: int, montee: bool) -> int:
	var e: Array = _pax_veh.get(i, [])
	if not e.is_empty() and bool(e[0]) == montee:
		return int(e[2])
	var tour: int = (int(e[1]) + 1) if not e.is_empty() else int(OccupationRemontees.heure() * 6.0)
	return OccupationRemontees.occupants(self, places_vehicule(), i, tour, montee)


## Véhicule du tronçon voisin qui sort de l'intermédiaire avec le véhicule i de la zone nz (`synchroniser`) : [ligne, i].
func successeur_inter(i: int, nz: String) -> Array:
	var aval: bool = nz == "gare_aval"
	var h: LigneRemontee = lien(aval)
	if h == null or _tab_s.is_empty() or h._tab_s.is_empty():
		return []
	var T: float = (_tab_s.size() - 1) * 0.05
	var Th: float = (h._tab_s.size() - 1) * 0.05
	var reste: float = fposmod(_t_de_s(float(_zones[0 if aval else 1][1])) - _t_de_s(float(_vehicules[i][1])), T)
	var t_sortie_h: float = h._t_de_s(float(h._zones[1 if aval else 0][1]))
	var best: int = -1
	var dmin: float = 2.0
	for j in range(h._vehicules.size()):
		var d: float = absf(fposmod(t_sortie_h - h._t_de_s(float(h._vehicules[j][1])), Th) - reste)
		if d < dmin:
			dmin = d
			best = j
	return [h, best] if best >= 0 else []


## Intermédiaire à arrêt réel, véhicule i qui la traverse dans la zone nz : [à bord en arrivant, restés à bord, à bord au
## départ]. Une
## part descend (un sur trois, ESTIMÉ), d'autres montent : au départ, autant que le véhicule du tronçon voisin qui prend
## le relais (successeur_inter) — pas de saut du nombre de passagers dessinés au relais.
func echange_inter(i: int, nz: String) -> Vector3i:
	var monte: bool = monte_en_gare(i, nz)
	var n_in: int = passagers(i, monte)
	var e: Array = _pax_veh.get(i, [0, 0, 0])
	var restent: int = 0
	for k in range(n_in):
		restent += int(posmod(hash([String(name), i, int(e[1]), k]), 3) != 0)
	var n_out: int = restent
	var suc: Array = successeur_inter(i, nz)
	if not suc.is_empty():
		n_out = (suc[0] as LigneRemontee).prevus_sens(int(suc[1]), monte)
	return Vector3i(n_in, mini(restent, n_out), n_out)


func a_bord_cabine(i: int) -> int:
	var z: Array = zone(float(_vehicules[i][1]))
	var aval: bool = String(z[0]) == "gare_aval"
	var x: float = float(z[1])
	var l: float = float(z[2])
	if traverse(i) and _lie_zone(z[0]):
		var monte: bool = monte_en_gare(i, z[0])
		if not arret_inter(z[0]):
			return passagers(i, monte)          # (traversée sans arrêt : personne ne descend)
		var ech: Vector3i = echange_inter(i, z[0])
		var restent: int = ech.y
		var dd: Vector2 = x_descente_cabine(l, z[0])
		var mm: Vector2 = x_montee_cabine(l, z[0])
		if x < mm.x:
			return int(round(lerpf(float(ech.x), float(restent), clampf((x - dd.x) / (dd.y - dd.x), 0.0, 1.0))))
		return int(round(lerpf(float(restent), float(ech.z), clampf((x - mm.x) / (mm.y - mm.x), 0.0, 1.0))))
	if x < l * 0.5:
		var d: Vector2 = x_descente_cabine(l)
		return int(round(passagers(i, not aval) * (1.0 - clampf((x - d.x) / (d.y - d.x), 0.0, 1.0))))
	var m: Vector2 = x_montee_cabine(l)
	return int(round(passagers(i, aval) * clampf((x - m.x) / (m.y - m.x), 0.0, 1.0)))


func _maj_occupation(delta: float) -> void:
	_occ_t += delta
	if _occ_t < 30.0:
		return
	_occ_t = 0.0
	var om: float = OccupationRemontees.taux(self, true)
	var od: float = OccupationRemontees.taux(self, false)
	if crete != null:
		# (affluence d'une montée depuis chaque gare, sur la part du brin où l'on est assis)
		od = om * crete.part(false)
		om *= crete.part(true)
	if absf(om - float(_occ[0])) < 0.005 and absf(od - float(_occ[1])) < 0.005:
		return
	_occ = [om, od]
	_occupation_changee()


## Part des places occupées à la distance d de la gare aval, sur ce brin (GareAlpha : longueur de câble prise par la charge).
func occupation_en(d: float, montee: bool) -> float:
	if crete == null:
		return occupation(montee)
	return occupation(montee) / maxf(crete.part(montee), 0.01) if crete.chargee_en(d, montee) else 0.0


## Nouvelle occupation moyenne : la flèche des brins (nuanceur du câble, pinces) et le noyau C++ (pendule,
## charges) la reçoivent.
func _occupation_changee() -> void:
	if _tension <= 0.0:
		return
	_w_veh = _w_charge()
	for m in _mats_charges():
		m.set_shader_parameter("w_m", _w_veh[0])
		m.set_shader_parameter("w_d", _w_veh[1])
	if _noyau != null and _noyau.has_method("set_constantes"):
		_noyau.set_constantes({"charge_montee": OccupationRemontees.PAX_KG * places_vehicule() * occupation(true),
			"poids_montee": _poids_vehicule(true) / _tension, "poids_descente": _poids_vehicule(false) / _tension,
			"w_montee": float(_w_veh[0]), "w_descente": float(_w_veh[1])})


## Flèche due à la charge du moment (monocâbles) : la géométrie précalculée est celle de la charge de référence
## (OCCUPATION en montée, vide en descente) ; l'écart de charge répartie Δw creuse (ou relève) chaque portée
## d'une parabole Δw·(d − x1)(x2 − d)/(2H), à tension constante (lest ou vérins). Plafonnée, brin par brin, à
## ce que laisse la garde au sol de la portée la plus juste (_dw_max) : la ligne réelle est calculée pour
## passer pleine, la nôtre l'est à la référence.
var _dw_max: Array = [INF, INF]


func _flechit_a_la_charge() -> bool:
	return not teleski() and not tricable() and not vaetvient()


func _w_charge() -> Array:
	if not _flechit_a_la_charge() or _tension <= 0.0:
		return [0.0, 0.0]
	var k: float = OccupationRemontees.PAX_KG * places_vehicule() * 9.81 / maxf(espacement, 8.0)
	var dwm: float = minf(k * (occupation(true) - OCCUPATION), float(_dw_max[0]))
	var dwd: float = minf(k * (occupation(false) - (OCCUPATION if d_crete > 0.0 else 0.0)), float(_dw_max[1]))
	# (comptée vers le HAUT dans _fleche, le nuanceur et le noyau : f = −w·(d − x1)(x2 − d)/2 ; un surcroît de
	# charge relevait le câble au lieu de le creuser, 18/11/2026)
	return [-dwm / _tension, -dwd / _tension]


func _calculer_dw_max() -> void:
	_dw_max = [INF, INF]
	if not _flechit_a_la_charge() or _n_appuis < 2:
		return
	for b in range(2):
		var montee: bool = b == 0
		var m: float = INF
		for j in range(_n_appuis - 1):
			var x1: float = _appuis[j]
			var x2: float = _appuis[j + 1]
			if x2 - x1 < 5.0:
				continue
			for t in [0.25, 0.5, 0.75]:
				var d: float = lerpf(x1, x2, t)
				var marge: float = y_cable(d, montee) - terrain(d) - _garde_exigee(d)
				m = minf(m, 2.0 * _tension * maxf(marge, 0.0) / ((d - x1) * (x2 - d)))
		_dw_max[b] = m


## Masse en mouvement de la ligne (kg) : véhicules, passagers, câble (boucle entière).
func masse_en_mouvement() -> float:
	return _masse_base() + OccupationRemontees.PAX_KG * places_vehicule() * (occupation(true) + occupation(false)) * _n_par_brin()


func _n_par_brin() -> float:
	return float(maxi(_vehicules.size(), 1)) * 0.5


func _masse_base() -> float:
	var L: float = longueur_h()
	return float(maxi(_vehicules.size(), 1)) * masse_vehicule() + 2.0 * L * 0.0039 * diametre_cable * diametre_cable


## Freinage d'urgence (m/s²) : le frein donne A_URGENCE à la charge de référence (OCCUPATION en montée, vide en
## descente) ; plus chargée en montée, la ligne s'arrête plus court (la pesanteur aide), plus lourde, plus long.
## Au-dessus de A_GENOU_FREIN, frein régulé : jamais plus de A_DECEL_MAX (il allait jusqu'à 2 × A_URGENCE, 3 m/s²).
func a_urgence() -> float:
	if teleski() or _vehicules.is_empty():
		return A_URGENCE
	var fr: Array = _forces_freinage()
	var f_frein: float = A_URGENCE * float(fr[0]) - float(fr[1])
	return a_regulee(maxf((f_frein + float(fr[2])) / masse_en_mouvement(), 0.5 * A_URGENCE))


## [masse en mouvement de référence (kg), force de la pesanteur sur la charge de référence qui pousse le câble en
## avant (N), force de la pesanteur sur la charge du moment qui le retient (N)] — brin montant plein à OCCUPATION,
## brin descendant vide pour la référence.
func _forces_freinage() -> Array:
	var L: float = longueur_h()
	var dh: float = terrain(L) - terrain(0.0)
	var sin_p: float = dh / maxf(sqrt(L * L + dh * dh), 1.0)
	var pax_brin: float = OccupationRemontees.PAX_KG * places_vehicule() * _n_par_brin()      # kg, brin plein
	if crete != null:
		# (chaque versant chargé retient le câble : les deux dénivelés s'ajoutent)
		var k: float = pax_brin * 9.81 * crete.denivele() / maxf(L, 1.0)
		return [_masse_base() + pax_brin * OCCUPATION, k * OCCUPATION, k * (occupation(true) + occupation(false))]
	return [_masse_base() + pax_brin * OCCUPATION, pax_brin * OCCUPATION * 9.81 * sin_p,
		pax_brin * (occupation(true) - occupation(false)) * 9.81 * sin_p]


## Décélération régulée : telle quelle jusqu'à a_max − (A_DECEL_MAX − A_GENOU_FREIN), puis rapprochée de a_max sans
## l'atteindre (croissante : plus de charge en montée freine toujours un peu plus).
static func a_regulee(a: float, a_max: float = A_DECEL_MAX) -> float:
	var b: float = A_DECEL_MAX - A_GENOU_FREIN
	var genou: float = a_max - b
	if a <= genou:
		return a
	return genou + b * tanh((a - genou) / b)


## Arrêt normal (m/s²) : rampe A_ARRET du variateur, tenue tant que la force de freinage qu'elle demande reste sous
## CAPACITE_ARRET fois celle de la référence ; sinon (charge lourde en descente : la pesanteur pousse le câble) la
## décélération que donne la pleine capacité, au moins 0,15 m/s². En montée chargée, le variateur retient : A_ARRET.
func a_arret() -> float:
	if teleski() or _vehicules.is_empty():
		return A_ARRET
	var fr: Array = _forces_freinage()
	var m: float = masse_en_mouvement()
	var f_cap: float = CAPACITE_ARRET * maxf(A_ARRET * float(fr[0]) - float(fr[1]), A_ARRET * float(fr[0]) * 0.5)
	var f_voulue: float = A_ARRET * m - float(fr[2])
	if f_voulue <= f_cap:
		return A_ARRET
	return clampf((f_cap + float(fr[2])) / m, 0.15, A_ARRET)


## Vent : UN champ pour tout le jeu, Meteo.vent_monde (bancs sans écran : le vent d'avant, 6 m/s à rafales en sommes de
## sinus, sans hasard). Prise au vent : VehiculeRemontee.cxs_vent ; air : Meteo.rho.
static var vent_actif: bool = true
static func vent_monde(t: float, altitude: float = Meteo.altitude_vue) -> Vector3:
	if not vent_actif:
		return Vector3.ZERO
	# (météo du jeu, Meteo : réelle, grand beau ou neige ; bancs sans écran : le vent d'avant, ci-dessous)
	if Meteo.actif:
		return Meteo.vent_monde(t, altitude)
	var v: float = 6.0 + 2.5 * sin(0.13 * t) + 1.5 * sin(0.71 * t + 1.0) + 1.0 * sin(1.9 * t + 2.0)
	var cap: float = deg_to_rad(120.0 + 15.0 * sin(0.021 * t))     # vers le sud-est
	return Vector3(sin(cap), 0.0, -cos(cap)) * maxf(v, 0.0)


var _vent_local: Vector3 = Vector3.ZERO


var _rho_air: float = Meteo.RHO_REF
var _k2_air: Vector2 = Vector2.ZERO


## ½·ρ·Cx·S (kg/m) de travers et de face du véhicule moyen du brin montant (modules C++ d'avant le 27/12/2026 : un seul
## pour la ligne ; le module du jour a la prise de chaque véhicule, _maj_air_vehicules).
func _aire_vent2() -> Vector2:
	if teleski() or _vehicules.is_empty():
		return Vector2.ZERO
	var v0: VehiculeRemontee = _vehicules[0][0]
	return (v0.cxs_vent(0) + (v0.cxs_vent(places_vehicule()) - v0.cxs_vent(0)) * occupation(true)) * 0.5 * _rho_air


func _aire_vent() -> float:
	return _aire_vent2().x


func _maj_vent() -> void:
	var alt: float = global_position.y + y_cable(longueur_h() * 0.5, true)
	_rho_air = Meteo.rho(alt)
	_k2_air = _aire_vent2()
	var t: float = Time.get_ticks_msec() / 1000.0
	_champ_vent = []
	if Meteo.actif and vent_actif:
		# (champ : les rafales courent le long de la ligne avec le vent moyen, au lieu de saisir tous les véhicules ensemble)
		var m: Array = Meteo.vent_moyen(t, alt)
		var av: Vector3 = Meteo.avance_rafales()
		var inv: Basis = global_basis.inverse()
		_champ_vent = [inv * (m[0] as Vector3), m[1], m[2], t - global_position.dot(av), inv * av]
		_vent_local = vent_en(Vector3(0.0, 0.0, -longueur_h() * 0.5))
	else:
		_vent_local = global_basis.inverse() * vent_monde(t, alt)


## Champ de vent du moment dans le repère de la ligne : [direction, moyen, rafales − moyen, t à l'origine de la ligne,
## avance des rafales (s/m)] ; vide : vent uniforme (_vent_local). Même calcul que NoyauRemontee.vent_en.
var _champ_vent: Array = []


func vent_en(p: Vector3) -> Vector3:
	if _champ_vent.is_empty():
		return _vent_local
	return (_champ_vent[0] as Vector3) * maxf(float(_champ_vent[1])
		+ float(_champ_vent[2]) * Meteo.rafale(float(_champ_vent[3]) - p.dot(_champ_vent[4])), 0.0)


## Air de chaque véhicule pour le noyau C++ : prise au vent de travers et de face, passagers — ce que _placer donne à
## VehiculeRemontee.poser_air. Refait deux fois par seconde (le nombre de passagers ne change qu'en gare, à l'abri).
var _air_t: float = 99.0
func _maj_air_vehicules(delta: float) -> void:
	_air_t += delta
	if _air_t < 0.5 or _noyau == null or teleski() or _vehicules.is_empty() or not _noyau.has_method("set_air_vehicules"):
		return
	_air_t = 0.0
	var tr: PackedFloat32Array = PackedFloat32Array()
	var fa: PackedFloat32Array = PackedFloat32Array()
	var ch: PackedFloat32Array = PackedFloat32Array()
	for a in [tr, fa, ch]:
		a.resize(_vehicules.size())
	var xm: float = signf(_x_brin(true))
	for i in range(_vehicules.size()):
		var pax: int = passagers(i, _cote(_point_cable(float(_vehicules[i][1]))[0]) == xm)
		var k: Vector2 = (_vehicules[i][0] as VehiculeRemontee).cxs_vent(pax) * 0.5 * _rho_air
		tr[i] = k.x
		fa[i] = k.y
		ch[i] = OccupationRemontees.PAX_KG * pax
	_noyau.set_air_vehicules(tr, fa, ch, VehiculeRemontee.AIR_MAX)


static func reglages_de(cle_ligne: String) -> Dictionary:
	return (DonneesStation.table("REGLAGES").get(cle_ligne, {}) as Dictionary).duplicate(true)


## Pose les réglages de la ligne de fiche `D` (« places » de la fiche compris).
func prendre_reglages(D: Dictionary) -> void:
	reglages = reglages_de(String(D.get("cle", "")))
	if D.has("places") and not reglages.has("places"):
		reglages["places"] = D["places"]


## Ruisseaux (OpenStreetMap) qui passent sous la ligne : abscisses d (m).
var ruisseaux: PackedFloat32Array = PackedFloat32Array()


# --- boucle des véhicules ----------------------------------------------------------

# --- tronçons jumelés (Bollin–Fresse, configuration d'avant 2019) -----------------
## Deux tronçons, chacun son câble, et un siège sur deux qui passe de l'un à
## l'autre par un aiguillage à la gare intermédiaire (remontees-mecaniques.net :
## « un siège sur deux de Bollin monte à Fresse ») ; en bas, double contour :
## une file et une zone d'embarquement par destination (retour d'utilisateur,
## 24/10/2026 : « je veux l'ancienne config »).
## Rendu : les sièges impairs du tronçon bas sont ceux de Fresse. En gare
## intermédiaire, ils filent tout droit du nez de Bollin au nez de Fresse
## (montée) au lieu de faire le tour de la poulie ; les sièges du tronçon
## haut, en gare aval, filent du nez de Fresse au nez de Bollin (descente).
## À la sortie de gare, un siège de Bollin et un siège de Fresse, identiques,
## échangent leur place au même instant : les deux tronçons sont calés pour
## que leurs sorties coïncident (même période, `synchroniser`).
var jumelee: LigneRemontee = null
var role: String = ""                 # "bas" (Bollin) ou "haut" (Fresse)
## Jumelage CONTINU (lignes à plusieurs tronçons des stations déduites, 11/12/2026) : TOUS les véhicules traversent la
## gare intermédiaire, aucun ne fait demi-tour ; pas de double embarquement en bas, même période des deux côtés.
var continu: bool = false
## Tronçons voisins, par bout (Bollin–Fresse comme lignes continues ; une ligne au milieu de trois tronçons a les
## deux) : celui du dessous (on est son tronçon haut) et celui du dessus (on est son tronçon bas). `jumelee` et `role`
## restent ceux de Bollin–Fresse seul (double embarquement, un siège sur deux, mode séparé).
var jum_aval: LigneRemontee = null
var jum_amont: LigneRemontee = null
## Gare intermédiaire à ARRÊT RÉEL de ce côté (compléments `troncons` [bas, haut, "arret"] → gares.json « arrets » ;
## Jardin Alpin, Poma 1979 : une ligne, deux gares en ligne à quai court) : les cabines la traversent toujours, portes
## ouvertes, mais on y descend (on se lève ; resté immobile, on se rassoit quand elle repart) et on y monte, dans les
## deux sens. Sans elle (Saulire Express, Olympe, Pas du Lac), on reste à bord.
var arret_aval: bool = false
var arret_amont: bool = false
## Gare d'ANGLE de ce côté (compléments `troncons` [bas, haut, "angle"] → gares.json « angles » ; Grand Paradis : le câble
## tourne peu avant l'arrivée) : ni montée ni descente, pas de portillons ; les véhicules débrayés passent l'arrondi
## sans s'arrêter, à V_ANGLE au lieu de la vitesse d'embarquement, puis rembrayent.
var angle_aval: bool = false
var angle_amont: bool = false
## Vitesse des véhicules débrayés dans l'arrondi d'une gare d'angle (m/s, ESTIMÉ : « environ 2 m/s », pas de fiche).
const V_ANGLE: float = 2.0


func lien(aval: bool) -> LigneRemontee:
	var jm: LigneRemontee = jum_aval if aval else jum_amont
	return jm if jm != null and is_instance_valid(jm) else null


func jumele() -> bool:
	return jum_aval != null or jum_amont != null


func voisines() -> Array:
	var out: Array = []
	for jm in [jum_aval, jum_amont]:
		if jm != null and is_instance_valid(jm):
			out.append(jm)
	return out


## Toute la chaîne de tronçons, du bas vers le haut.
func chaine() -> Array:
	var b: LigneRemontee = self
	while b.lien(true) != null and b.lien(true) != self:
		b = b.lien(true)
	var out: Array = [b]
	while b.lien(false) != null and not (b.lien(false) in out):
		b = b.lien(false)
		out.append(b)
	return out


## La gare de la zone `nz` est-elle une intermédiaire (tronçon voisin de ce côté) ?
func _lie_zone(nz: String) -> bool:
	return lien(nz == "gare_aval") != null if nz in ["gare_aval", "gare_amont"] else false


## La gare de la zone `nz` est-elle une intermédiaire à arrêt réel (on y descend, on y monte) ?
func arret_inter(nz: String) -> bool:
	return _lie_zone(nz) and (arret_aval if nz == "gare_aval" else arret_amont)


## La gare de la zone `nz` est-elle une gare d'angle (passage débrayé, sans arrêt) ?
func angle_inter(nz: String) -> bool:
	return _lie_zone(nz) and (angle_aval if nz == "gare_aval" else angle_amont)


## Vitesse la plus basse dans la zone `nz` : celle de l'embarquement, ou du passage d'une gare d'angle.
func v_min_zone(nz: String) -> float:
	return maxf(v_embarquement, V_ANGLE) if angle_inter(nz) else v_embarquement


## Sens du véhicule i qui est dans la zone `nz` (vrai : il monte). À l'intermédiaire, le véhicule qui traverse garde
## son sens : celui du tronçon du dessous y arrive par sa gare amont et monte vers le tronçon du dessus.
func monte_en_gare(i: int, nz: String) -> bool:
	if traverse(i) and _lie_zone(nz):
		return nz == "gare_amont"
	return nz == "gare_aval"
const DECAL_CONTOUR: float = 3.6      # contour extérieur du double embarquement
## Gares de Bollin allongées : après les deux zones d'embarquement, le contour
## extérieur rejoint l'autre sur son rail, puis un seul lanceur (retour
## d'utilisateur, 25/10/2026 : « mettre le lanceur plus loin et un rail qui ramène
## les sièges de Fresse au début du lanceur »).
## 7,5 m (12 avant) : la jonction des deux contours (x_arret + 9 m) touche le début du lanceur, on accélère dès que la
## ligne est unique (retour d'essai du 03/12/2026 : « tes lanceurs sont trop longs »).
const ALLONGE_BAS: float = 7.5
var periode_imposee: float = 0.0      # s entre deux sièges, imposée par le jumelage
var _tab_s: PackedFloat32Array = PackedFloat32Array()   # s tous les 0,05 s (régime 1)
var _synchro: bool = false


## Gare aval du tronçon bas : élargie du contour extérieur (double
## embarquement : « deux fois plus large que les autres »).
func elargissement(aval: bool) -> float:
	# (seul le bas a le double contour ; les deux gares de l'intermédiaire sont normales, 02/12/2026)
	if jumelee == null or continu:
		return 0.0
	return DECAL_CONTOUR if (role == "bas" and aval) else 0.0


## Mode SÉPARÉ (02/12/2026) : les deux lignes indépendantes, les sièges restent sur chacune ; on descend à Bollin et on
## remonte dans Fresse. Par défaut, mode mixé. Le changement se fait lignes arrêtées (regler_separe).
var separe: bool = false


## "" si fait, sinon pourquoi pas.
func regler_separe(oui: bool) -> String:
	if jumelee == null or not is_instance_valid(jumelee):
		return "Pas de ligne jumelée"
	if sur_geste.is_valid():
		return "Pas possible en réseau : les deux lignes restent mixées"
	if regime() > 0.001 or jumelee.regime() > 0.001:
		return "Arrêter d'abord les deux lignes"
	separe = oui
	jumelee.separe = oui
	if not oui:
		(jumelee if role == "bas" else self).synchroniser()
	if _noyau != null:
		_noyau_vehicules(_noyau)
	if jumelee._noyau != null:
		jumelee._noyau_vehicules(jumelee._noyau)
	return ""


## Le siège i passe d'un tronçon à l'autre (siège de Fresse).
func traverse(i: int) -> bool:
	if not jumele() or separe:
		return false
	return continu or role == "haut" or i % 2 == 1


## Siège i sur le contour extérieur du double embarquement (gare aval de
## Bollin) : Fresse à droite, Bollin à gauche, face à la ligne (retour
## d'utilisateur, 24/10/2026), le contour extérieur étant du côté du brin montée.
func contour_exterieur(i: int) -> bool:
	if jumelee == null or role != "bas" or separe or continu:
		return false
	return traverse(i) == sens_droite


## Temps de parcours de la boucle à la vitesse v (régime 1).
## Faux dans une sous-classe qui redéfinit zone() et vitesse_en() (téléphérique).
func _boucle_standard() -> bool:
	return true


## (Même intégration que vitesse_en() pas à pas, sans ses listes : en ligne,
## les pas à vitesse constante s'enchaînent jusqu'à la zone suivante — Fresse
## figeait l'image 28 ms par tour, banc du 27/10/2026.)
func _temps_boucle(v: float) -> float:
	var s2: float = 0.0
	var t: float = 0.0
	if not _boucle_standard():
		# (sous-classe — téléphérique — : zone() et vitesse_en() redéfinies)
		var v0: float = vitesse
		vitesse = v
		while s2 < longueur_boucle and t < 7200.0:
			s2 += vitesse_en(s2) * 0.05
			t += 0.05
		vitesse = v0
		return t
	var pas_ligne: float = v * 0.05
	var vv: float = v * v
	var ve: float = vv - v_embarquement * v_embarquement
	var fx: bool = fixe()
	while s2 < longueur_boucle and t < 7200.0:
		var dans: bool = false
		var x: float = 0.0
		var l: float = 0.0
		var av: float = 0.0
		var vez: float = ve
		var suivante: float = INF
		for z in _zones:
			var z0: float = z[0]
			var z1: float = z[1]
			if s2 >= z0 and s2 <= z1:
				dans = true
				x = s2 - z0
				l = z1 - z0
				av = avance_lanceur(String(z[2]), l)
				var vm: float = v_min_zone(String(z[2]))
				vez = vv - vm * vm
				break
			if z0 > s2:
				suivante = minf(suivante, z0)
		if not dans or fx:
			# vitesse pleine (vitesse_en : « ligne », ou ligne fixe)
			if fx:
				suivante = INF
			s2 += pas_ligne
			t += 0.05
			while s2 < suivante and s2 < longueur_boucle and t < 7200.0:
				s2 += pas_ligne
				t += 0.05
			continue
		var tt: float = clampf(minf(x, maxf(l - x - av, 0.0)) / L_FREIN, 0.0, 1.0)
		var lisse: float = profil_lanceur(tt)
		s2 += sqrt(vv - vez * lisse) * 0.05
		t += 0.05
	return t


## Vitesse retouchée (quelques %) pour que la boucle dure un nombre entier
## de périodes (pair au tronçon bas : les sièges y alternent Bollin/Fresse).
## Vitesse calée gardée d'une construction à l'autre (le calcul coûte
## 0,2 s à Fresse ; une ligne démontée se reconstruit à l'approche).
static var _periodes: Dictionary = {}
## Caches partagés par toutes les lignes (_periodes, _trou_vide, _mats_capot, _miroirs) : remplis pendant la construction,
## qui tourne sur un fil par ligne (construction_en_fond) pendant que le fil principal en bâtit d'autres. Deux écritures
## à la fois dans un dictionnaire le corrompent : lu et écrit sous ce verrou, pour la seule recherche ou insertion (rien
## d'autre n'est appelé dessous : aucun autre verrou pris, aucune attente).
static var _caches_verrou: Mutex = Mutex.new()


func _caler_periode() -> void:
	if periode_imposee <= 0.0:
		return
	var cle: String = "%s|%f|%f" % [name, vitesse, periode_imposee]
	_caches_verrou.lock()
	var deja: Variant = _periodes.get(cle)
	_caches_verrou.unlock()
	if deja != null:
		vitesse = deja
		espacement = periode_imposee * vitesse
		return
	var T: float = _temps_boucle(vitesse)
	var n: int = maxi(2, int(round(T / periode_imposee)))
	if role == "bas" and n % 2 == 1 and not continu:
		n += 1
	var cible: float = n * periode_imposee
	var lo: float = vitesse * 0.8
	var hi: float = vitesse * 1.25
	for k in range(24):
		var m: float = (lo + hi) * 0.5
		if _temps_boucle(m) > cible:
			lo = m
		else:
			hi = m
		await _pause("période")          # (un tour de boucle par tranche)
	vitesse = (lo + hi) * 0.5
	espacement = periode_imposee * vitesse
	_caches_verrou.lock()
	_periodes[cle] = vitesse
	_caches_verrou.unlock()


func _construire_table() -> void:
	_tab_s = PackedFloat32Array()
	# (rempli à part puis posé d'un coup : personne ne lit une table à moitié faite pendant les pauses)
	var tab: PackedFloat32Array = PackedFloat32Array()
	var s2: float = 0.0
	var n: int = 0
	while s2 < longueur_boucle:
		tab.append(s2)
		s2 += vitesse_en(s2) * 0.05
		# (un pas toutes les 0,05 s sur toute la boucle : jusqu'à 23 ms d'un bloc, relevé du 07/11/2026)
		n += 1
		if n % 1500 == 0:
			await _pause("table de parcours")
	# Période imposée (tronçons jumelés) : la table dure EXACTEMENT un nombre entier de périodes. _caler_periode s'arrête à
	# la vitesse où le nombre de pas bascule : 1 mm de boucle en plus ou en moins (Bollin, 22/12/2026) y ajoutait un pas
	# de 0,05 s, et les sièges des deux tronçons se décalaient à l'échange (0,45 m, un peu plus à chaque siège).
	if periode_imposee > 0.0:
		var pas_p: float = periode_imposee / 0.05
		var n_vise: int = int(round(roundf(tab.size() / pas_p) * pas_p))
		if n_vise > 1 and n_vise != tab.size() and absi(n_vise - tab.size()) <= 4:
			while tab.size() < n_vise:
				tab.append(s2)
				s2 += vitesse * 0.05
			if tab.size() > n_vise:
				s2 = tab[n_vise]
				tab.resize(n_vise)
	# (le dernier pas, plus court que les autres, faisait sauter chaque véhicule de quelques cm par tour au raccord :
	# boucle ramenée à un nombre entier de pas, au plus un pas — 5 à 30 cm — réparti sur tout le tour)
	if s2 > 0.0:
		var k: float = longueur_boucle / s2
		for q in range(tab.size()):
			tab[q] *= k
	tab.append(longueur_boucle)
	_tab_s = tab
	if _noyau != null and _noyau.has_method("set_temps"):
		_noyau.set_temps(_tab_s)


func _t_de_s(s2: float) -> float:
	s2 = fposmod(s2, longueur_boucle)
	var lo: int = 0
	var hi: int = _tab_s.size() - 1
	while hi - lo > 1:
		var m: int = (lo + hi) / 2
		if _tab_s[m] <= s2:
			lo = m
		else:
			hi = m
	var u: float = (s2 - _tab_s[lo]) / maxf(_tab_s[hi] - _tab_s[lo], 1e-4)
	return (lo + u) * 0.05


func _s_de_t(t: float) -> float:
	var T: float = (_tab_s.size() - 1) * 0.05
	t = fposmod(t, T)
	var k: int = int(t / 0.05)
	var u: float = (t - k * 0.05) / 0.05
	return lerpf(_tab_s[k], _tab_s[mini(k + 1, _tab_s.size() - 1)], u)


## Tronçon haut : ses sièges recalés pour sortir de la gare intermédiaire
## au même instant que les sièges de Fresse du tronçon bas.
func synchroniser() -> void:
	var b: LigneRemontee = lien(true)
	if b == null or b._tab_s.is_empty() or _tab_s.is_empty():
		return
	var T_b: float = (b._tab_s.size() - 1) * 0.05
	var t_sortie_b: float = b._t_de_s(float(b._zones[1][1]))
	var tau: float = INF
	for i in range(0 if continu else 1, b._vehicules.size(), 1 if continu else 2):
		tau = minf(tau, fposmod(t_sortie_b - b._t_de_s(b._vehicules[i][1]), T_b))
	var t_sortie: float = _t_de_s(float(_zones[0][1]))
	for k in range(_vehicules.size()):
		# siège k : sort de la gare aval dans tau + k·période (passé : négatif)
		_vehicules[k][1] = _s_de_t(t_sortie - (tau + k * periode_imposee))
	_synchro = true
	rail_traversee(true)
	b.rail_traversee(false)
	if lien(false) != null:
		lien(false)._synchro = false      # (le tronçon du dessus se recale sur celui-ci)
	# positions recalées : le noyau repart d'elles (sa préparation complète, véhicules lointains et tables du calage
	# comprises, faisait 76 ms d'un bloc sur le fil principal à l'arrivée à Fresse, relevé du 07/11/2026)
	if _noyau != null:
		_noyau_vehicules(_noyau)


## Rail du contour extérieur (gare du bas de Bollin) : les sièges de Fresse
## y roulent, pince ouverte, de l'écart à la jonction avant le lanceur.
func _rail_contour() -> void:
	var s0: float = s_gare(true, 0.0)
	var l: float = longueur_zone(true)
	var pts: PackedVector3Array = PackedVector3Array()
	var x: float = 0.0
	while x <= l:
		var w: float = _w_contour(x, l)
		if w > 0.002:
			var s2: float = s0 + x
			var o: Vector3 = _dehors(s2)
			pts.append(point(s2)[0] + o * (DECAL_CONTOUR * w + 0.25) + Vector3(0, 0.01, 0))
		elif pts.size() > 2:
			break
		x += 0.5
	if pts.size() > 2:
		var n: Node3D = Node3D.new()
		n.name = "RailContour"
		_enfant(n)
		RemonteeKit.tube(n, pts, 0.045, "acier", 6)
		# suspentes du rail au carénage
		for k in range(0, pts.size(), 10):
			RemonteeKit.barre(n, pts[k], pts[k] + Vector3(0, Y_CAPOT + 0.9, 0), 0.05, "galva_pylone", 6)
			RemonteeKit.boite_en(n, Vector3(0.16, 0.10, 0.16), pts[k] + Vector3(0, 0.05, 0), "galva_pylone")
		# convoyeur à pneus sur le contour (croquis de l'utilisateur, point 37 : « en bas, convoyeur à pneus au
		# demi-tour + aiguillages ») : là où le contour est tout à fait écarté ; aiguillages à l'écart et à la jonction
		var chemin: PackedVector3Array = PackedVector3Array()
		var dehors: Array = []
		x = 0.0
		var x_ecart: float = -1.0
		var x_jonc: float = -1.0
		while x <= l:
			var w2: float = _w_contour(x, l)
			if w2 > 0.05 and x_ecart < 0.0:
				x_ecart = x
			if w2 < 0.05 and x_ecart >= 0.0 and x_jonc < 0.0:
				x_jonc = x
			if w2 > 0.9:
				var s3: float = s0 + x
				var o3: Vector3 = _dehors(s3)
				chemin.append(point(s3)[0] + o3 * (DECAL_CONTOUR * w2))
				dehors.append(o3)
			x += 0.31
		_convoyeur(n, chemin, dehors)
		for xa in [x_ecart, x_jonc]:
			if xa >= 0.0:
				var s4: float = s0 + xa
				var pt4: Array = point(s4)
				_aiguillage(n, (pt4[0] as Vector3), (pt4[1] as Vector3), _dehors(s4), xa == x_jonc)
		MeshMerge.merge(n, _pneus_conv_noeuds(), "Contour")
		_poser_pneus_conv()


## Pneus des convoyeurs (contour extérieur, traversée) : transformées au repos ; dessinés en une MultiMesh PAR GARE
## (_pneus_conv_mm, un appel par pièce) et tournés d'un bloc près de la gare (300 nœuds sinon, ~600 appels).
## (Une seule pour les deux gares de Bollin, sa portée se mesurait au centre de leur boîte, ~300 m plus haut : sur
## iPad, aux portées courtes, la ligne de déviation du bas n'avait plus que ses fourches — retour d'utilisateur du
## 08/12/2026. Et la liste n'était jamais vidée : une ligne démontée puis reconstruite y gardait ses anciens pneus.)
var _pneus_conv: Array = []
var _pneus_conv_mm: Array = []         # [MultiMesh, indices dans _pneus_conv, gare aval]
var _pneus_conv_a: float = 0.0


func _pneus_conv_noeuds() -> Array:
	return []


## Ligne démontée : ses pneus repartent avec elle ; la traversée de l'intermédiaire sera refaite au recalage.
func _vider_pneus_conv() -> void:
	_pneus_conv.clear()
	_pneus_conv_mm = []
	for jm in voisines():
		jm._synchro = false


## MultiMesh des pneus des convoyeurs (après le contour et la traversée), une par gare.
func _poser_pneus_conv() -> void:
	if _pneus_conv.is_empty():
		return
	var tmp: Node3D = Node3D.new()
	RemonteeKit.cylindre(tmp, R_PNEU, R_PNEU, 0.10, Transform3D.IDENTITY, "caoutchouc", 18)
	RemonteeKit.cylindre(tmp, 0.12, 0.12, 0.16, Transform3D.IDENTITY, "galva_pylone", 10)
	var am: ArrayMesh = ArrayMesh.new()
	for c in tmp.get_children():
		var mi: MeshInstance3D = c
		var arr: Array = mi.mesh.surface_get_arrays(0)
		am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		# (la pièce commune porte sa matière elle-même : sans elle, des disques gris — 02/12/2026)
		am.surface_set_material(am.get_surface_count() - 1, mi.material_override if mi.material_override != null else mi.mesh.surface_get_material(0))
	tmp.free()
	for old in _cont().get_children():
		if String(old.name).begins_with("PneusConvoyeurs"):
			old.free()
	_pneus_conv_mm = []
	var mi_l: float = -longueur_h() * 0.5
	for aval in [true, false]:
		var idx: PackedInt32Array = PackedInt32Array()
		for i in range(_pneus_conv.size()):
			if ((_pneus_conv[i] as Transform3D).origin.z > mi_l) == aval:
				idx.append(i)
		if idx.is_empty():
			continue
		var mm: MultiMesh = MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = am
		mm.instance_count = idx.size()
		for j in range(idx.size()):
			mm.set_instance_transform(j, _pneus_conv[idx[j]])
		var mmi: MultiMeshInstance3D = MultiMeshInstance3D.new()
		mmi.name = "PneusConvoyeursAval" if aval else "PneusConvoyeursAmont"
		mmi.multimesh = mm
		mmi.layers = 1 | Cabin.LAYER_VOIE
		_enfant(mmi)
		_pneus_conv_mm.append([mm, idx, aval])


## Convoyeur à pneus le long d'un chemin de véhicules (points tous les ~0,31 m, côté `dehors` de chaque point) : un
## pneu tous les 0,62 m, sous sa fourche, comme aux lanceurs, et une poutre haute.
func _convoyeur(n: Node3D, chemin: PackedVector3Array, dehors: Array) -> void:
	var haut: PackedVector3Array = PackedVector3Array()
	for k in range(0, chemin.size(), 2):
		var p: Vector3 = chemin[k]
		var o: Vector3 = dehors[k]
		var t: Vector3 = (chemin[mini(k + 1, chemin.size() - 1)] - chemin[maxi(k - 1, 0)])
		t.y = 0.0
		if t.length() < 1e-4:
			continue
		t = t.normalized()
		var c: Vector3 = p + o * _x_plaque() + Vector3(0, _y_plaque() + R_PNEU, 0)
		_pneus_conv.append(Transform3D(Basis(t, o, t.cross(o)).orthonormalized(), c))
		for sy in [-0.09, 0.09]:
			RemonteeKit.poutre(n, c + o * sy, c + o * sy + Vector3(0, R_PNEU + 0.16, 0), 0.05, 0.012, "galva_pylone", o)
		haut.append(c + Vector3(0, R_PNEU + 0.16, 0))
	if haut.size() >= 2:
		RemonteeKit.tube(n, haut, 0.07, "galva_pylone", 6)


## Aiguillage du rail des pinces : deux lames effilées qui s'écartent sur 3 m (vers `o` à l'écart, depuis `o` à la
## jonction), moteur rouge et sa tringle sur le côté.
func _aiguillage(n: Node3D, p: Vector3, t: Vector3, o: Vector3, jonction: bool) -> void:
	t.y = 0.0
	t = t.normalized()
	var gp: Dictionary = PinceCable.geo_ligne(self)
	var r: Vector3 = p + o * float(gp.get("x_galet", VehiculeRemontee.A108_X_GALET)) + Vector3(0, float(gp.get("y_galet",
		VehiculeRemontee.A108_Y_GALET)) - float(gp.get("r_galet", VehiculeRemontee.A108_R_GALET)) - 0.047, 0)
	var sens: float = -1.0 if jonction else 1.0
	var bout_droit: Vector3 = r + t * 3.0 * sens
	var bout_devie: Vector3 = r + t * 3.0 * sens + o * 0.35
	RemonteeKit.barre(n, r, bout_droit, 0.035, "acier", 6)
	RemonteeKit.barre(n, r + o * 0.02, bout_devie, 0.03, "acier_noir", 6)
	var m: Vector3 = r + t * 1.2 * sens + o * 0.75
	RemonteeKit.boite_en(n, Vector3(0.45, 0.30, 0.55), m, "rouge_val")
	RemonteeKit.barre(n, m - o * 0.2, r + t * 1.2 * sens + o * 0.1, 0.02, "acier", 5)


## Rail de la traversée de l'intermédiaire (posé quand les deux tronçons
## sont construits : il dépend de la géométrie des deux).
func rail_traversee(aval: bool) -> void:
	var nom: String = "RailTraverseeAval" if aval else "RailTraversee"
	var par: Node = _chantier if _chantier != null else self
	if par.get_node_or_null(nom) != null or get_node_or_null(nom) != null or lien(aval) == null:
		return
	_construire_traversee(aval)
	var T: Array = _trav[aval]
	var n: Node3D = Node3D.new()
	n.name = nom
	_enfant(n)
	var pts: PackedVector3Array = PackedVector3Array()
	var haut: PackedVector3Array = PackedVector3Array()
	for p in T[0]:
		pts.append(p + Vector3(0, 0.01, 0))
		haut.append(p + Vector3(0, Y_CAPOT + 0.9, 0))
	RemonteeKit.tube(n, pts, 0.045, "acier", 6)
	# poutre d'une gare à l'autre, sans poteau (02/12/2026 : « il n'y a pas des poteaux en plein milieu ») ; le rail y pend
	for k0 in range(haut.size() - 1):
		RemonteeKit.poutre(n, haut[k0], haut[k0 + 1], 0.30, 0.45, "galva_pylone", Vector3.UP)
	for k in range(0, pts.size(), 4):
		RemonteeKit.barre(n, pts[k], haut[k], 0.03, "acier", 5)
	var chemin: PackedVector3Array = PackedVector3Array()
	var dehors: Array = []
	var tot: float = (T[1] as PackedFloat32Array)[(T[1] as PackedFloat32Array).size() - 1]
	var o_prec: Vector3 = Vector3.ZERO
	var u: float = 0.0
	while u <= tot:
		var p0: Vector3 = _sur_pneus(u, aval)
		var p1: Vector3 = _sur_pneus(minf(u + 0.5, tot), aval)
		var t: Vector3 = Vector3(p1.x - p0.x, 0, p1.z - p0.z)
		if t.length() < 1e-3:
			u += 0.31
			continue
		t = t.normalized()
		var o: Vector3 = Vector3(t.z, 0, -t.x)
		if o_prec == Vector3.ZERO:
			# (côté des pneus : celui du rail d'où partent les sièges)
			var e_t: Array = _bouts_traversee(aval)
			if o.dot(_dehors(float(e_t[0][0]) + float(e_t[2]) - 1.0)) < 0.0:
				o = -o
		elif o.dot(o_prec) < 0.0:
			o = -o
		o_prec = o
		chemin.append(p0)
		dehors.append(o)
		u += 0.31
	_convoyeur(n, chemin, dehors)
	if chemin.size() > 4:
		var t0: Vector3 = (chemin[2] - chemin[0]).normalized()
		var t1: Vector3 = (chemin[chemin.size() - 1] - chemin[chemin.size() - 3]).normalized()
		_aiguillage(n, chemin[0], t0, dehors[0], false)
		_aiguillage(n, chemin[chemin.size() - 1], t1, dehors[dehors.size() - 1], true)
	MeshMerge.merge(n, _pneus_conv_noeuds(), "Traversee")
	for v in n.find_children("*", "VisualInstance3D", true, false):
		(v as VisualInstance3D).layers = 1 | Cabin.LAYER_VOIE          # (posé après la ligne : éclairé par le soleil)
	_poser_pneus_conv()


## Contour extérieur de la gare du bas : il s'écarte après le freinage,
## rejoint l'autre contour après la zone d'embarquement, avant le lanceur.
func _w_contour(x: float, l: float) -> float:
	var xa: float = x_arret(l)
	# (les deux lignes se séparent après le lanceur, juste avant le demi-tour : retour d'essai du 03/12/2026)
	return smoothstep(l_gare - 9.5, l_gare - 1.5, x) * (1.0 - smoothstep(xa + 2.0, xa + 9.0, x))


## Traversée de l'intermédiaire par les sièges de Fresse (repère de cette ligne). Deux gares normales tête-bêche
## (description du 02/12/2026) : le siège suit le rail de sa gare comme les autres jusqu'à l'amorce du demi-tour ;
## là, l'aiguillage l'envoie droit sur la ligne de pneus, qui rejoint l'autre gare à la fin de son demi-tour, puis son
## rail jusqu'au nez. Montée (tronçon bas) : nez de Bollin → nez de Fresse ; descente (tronçon haut) : l'inverse.
## Sur les deux parties communes, l'abscisse est celle de la boucle : les écarts avec les autres sièges sont gardés.
## Sur les pneus (_trav_pts), la vitesse raccorde sans saut celles des deux bouts.
## Par bout (vrai : gare aval) : [pneus (points), leurs abscisses cumulées, partie libre (points), abscisses].
var _trav: Dictionary = {}


## [zone de ce tronçon, zone de l'autre, abscisse du siège où commencent les pneus, distance à la fin où ils finissent]
func _bouts_traversee(aval: bool) -> Array:
	var jm: LigneRemontee = lien(aval)
	var z: Array = _zones[0] if aval else _zones[1]
	var zb: Array = jm._zones[1] if aval else jm._zones[0]
	var l: float = float(z[1]) - float(z[0])
	return [z, zb, minf(l_gare, l * 0.4) if aval else l_gare, jm.l_gare]


func _construire_traversee(aval: bool) -> void:
	var b: LigneRemontee = lien(aval)
	var xf: Transform3D = xf_monde.affine_inverse() * b.xf_monde
	var e: Array = _bouts_traversee(aval)
	var sa: float = float(e[0][0]) + float(e[2])
	var sb: float = float(e[1][1]) - float(e[3])
	var p0: Vector3 = point(sa)[0]
	var t0: Vector3 = (p0 - (point(sa - 0.5)[0] as Vector3)).normalized()
	var q0: Vector3 = xf * (b.point(sb)[0] as Vector3)
	var t1: Vector3 = ((xf * (b.point(sb + 0.5)[0] as Vector3)) - q0).normalized()
	var m: float = p0.distance_to(q0)
	var tp: PackedVector3Array = PackedVector3Array()
	for k in range(0, 41):
		tp.append(p0.bezier_interpolate(p0 + t0 * m * 0.4, q0 - t1 * m * 0.4, q0, float(k) / 40.0))
	var tc: PackedFloat32Array = PackedFloat32Array([0.0])
	for k2 in range(1, tp.size()):
		tc.append(tc[k2 - 1] + tp[k2].distance_to(tp[k2 - 1]))
	# partie libre : les pneus et le rail de Fresse, où ne passent que les sièges qui traversent (tous ceux de Fresse)
	var lp: PackedVector3Array = PackedVector3Array()
	if aval:
		for k3 in range(0, 13):
			lp.append(point(float(e[0][0]) + float(e[2]) * float(k3) / 12.0)[0])
	for k4 in range(1 if aval else 0, tp.size()):
		lp.append(tp[k4])
	if not aval:
		for k5 in range(1, 13):
			lp.append(xf * (b.point(sb + float(e[3]) * float(k5) / 12.0)[0] as Vector3))
	var lc: PackedFloat32Array = PackedFloat32Array([0.0])
	for k6 in range(1, lp.size()):
		lc.append(lc[k6 - 1] + lp[k6].distance_to(lp[k6 - 1]))
	_trav[aval] = [tp, tc, lp, lc]


static func _le_long(pts: PackedVector3Array, cum: PackedFloat32Array, d: float) -> Vector3:
	for k in range(1, pts.size()):
		if d <= cum[k]:
			var t: float = (d - cum[k - 1]) / maxf(cum[k] - cum[k - 1], 1e-4)
			return pts[k - 1].lerp(pts[k], clampf(t, 0.0, 1.0))
	return pts[pts.size() - 1]


## Point à la distance d (m) le long des pneus.
func _sur_pneus(d: float, aval: bool) -> Vector3:
	if not _trav.has(aval):
		_construire_traversee(aval)
	return _le_long(_trav[aval][0], _trav[aval][1], d)


func _sur_traversee(u: float, aval: bool) -> Vector3:
	if not _trav.has(aval):
		_construire_traversee(aval)
	var T: Array = _trav[aval]
	var e: Array = _bouts_traversee(aval)
	var l: float = float(e[0][1]) - float(e[0][0])
	var x: float = clampf(u, 0.0, 1.0) * l
	# rail de Bollin partagé avec les sièges qui font le demi-tour : même abscisse qu'eux
	if not aval and x <= float(e[2]):
		return point(float(e[0][0]) + x)[0]
	if aval and l - x <= float(e[3]):
		var jm: LigneRemontee = lien(true)
		var xf: Transform3D = xf_monde.affine_inverse() * jm.xf_monde
		return xf * (jm.point(float(e[1][1]) - (l - x))[0] as Vector3)
	var x0: float = 0.0 if aval else float(e[2])
	var lm: float = maxf(l - (float(e[3]) if aval else float(e[2])), 0.01)
	var lc: PackedFloat32Array = T[3]
	var tot: float = lc[lc.size() - 1]
	var w: float = (x - x0) / lm
	var pente: float = minf(lm / maxf(tot, 0.01), 2.5)
	var h: float = w * w * (3.0 - 2.0 * w) + pente * (w * (1.0 - w) * (1.0 - w) - w * w * (1.0 - w))
	return _le_long(T[2], lc, h * tot)


## Tronçons jumelés, véhicule i en gare : hors de la boucle de sa ligne (contour extérieur de la gare du bas,
## traversée de l'intermédiaire), là où _pos_vehicule s'écarte de point(). Les autres, le noyau les a déjà posés
## exactement comme _placer : les reposer en GDScript coûtait 0,41 ms par image à Bollin (relevé du 07/11/2026).
func _hors_boucle(i: int) -> bool:
	if not jumele():
		return false
	var s2: float = fposmod(_vehicules[i][1], longueur_boucle)
	var g: String = ""
	for z in _zones:
		if s2 >= float(z[0]) and s2 <= float(z[1]):
			g = String(z[2])
			break
	if role == "bas" and g == "gare_aval" and contour_exterieur(i) and jumelee.roule:
		return true
	return traverse(i) and _lie_zone(g) and lien(g == "gare_aval").roule


## Position (repère de la ligne) du véhicule i à l'abscisse s, jumelage compris.
func _pos_vehicule(i: int, s2: float) -> Vector3:
	var p: Vector3 = point(s2)[0]
	if not jumele():
		return p
	var z: Array = zone(s2)
	if role == "bas" and z[0] == "gare_aval" and contour_exterieur(i) and jumelee.roule:
		var x: float = z[1]
		var l: float = z[2]
		return p + _dehors(s2) * (DECAL_CONTOUR * _w_contour(x, l))
	if traverse(i) and _lie_zone(z[0]) and lien(z[0] == "gare_aval").roule:
		return _sur_traversee(float(z[1]) / maxf(float(z[2]), 0.01), z[0] == "gare_aval")
	return p


## Cap du véhicule i (tronçons jumelés) : corde de 3 m centrée sur lui. Sur la traversée de l'intermédiaire, corde prise
## sur la traversée seule, bornée à la zone : à 1,5 m de la sortie, le bout de corde hors zone tombait sur l'autre brin
## de ce tronçon et le siège pivotait (0,85 m d'une image à l'autre pour le skieur assis, gare d'angle du Grand Paradis,
## banc du 12/12/2026).
func _corde_jumele(i: int, s: float) -> Vector3:
	var z: Array = zone(s)
	if traverse(i) and _lie_zone(z[0]) and lien(z[0] == "gare_aval").roule:
		var lz: float = maxf(float(z[2]), 0.01)
		var av: bool = z[0] == "gare_aval"
		return _sur_traversee(minf(float(z[1]) + 1.5, lz) / lz, av) - _sur_traversee(maxf(float(z[1]) - 1.5, 0.0) / lz, av)
	return _pos_vehicule(i, s + 1.5) - _pos_vehicule(i, s - 1.5)


## Côté (signe de x) d'un point du repère de la ligne, compté depuis l'axe : sur une ligne à cabines coudée (pylône
## décalé, Panoramic au Gros Rognon, retour d'utilisateur du 10/12/2026 : « tu fais juste un pylône qui tourne »),
## au-delà du coude les deux brins sont du même côté de l'axe droit du repère. Téléskis aussi depuis le 27/12/2026 : à x
## brut, les sommets du câble des deux brins étaient rangés ensemble (_fleche_affichee) et chaque pince sautait de 1 à
## 8 m de haut en bas, tous les demi-mètres, sur toute la partie déportée de la ligne (« les perches des tkd sautent dans
## tous les sens en ligne »).
func _cote(p: Vector3) -> float:
	if axe_coude:
		return signf(p.x - decalage_axe(-p.z))
	return signf(p.x)


## Cap local de l'axe au droit de d (radians, 0 : droit vers l'amont ; positif : vers +X).
func cap_axe(d: float) -> float:
	if not axe_coude:
		return 0.0
	return atan2(decalage_montee(d + 1.0) - decalage_montee(d - 1.0), 2.0)


## Longueur de l'évasement du rail avant le demi-tour.
const L_EVASE: float = 6.0


## `pauses` : une pause tous les 64 points de la ligne (premier tracé, avant le précalcul des hauteurs du câble :
## 20 ms d'un bloc à l'Olympique, relevé du 10/11/2026).
func _construire_boucle(pauses: bool = false) -> void:
	_calculer_rot_aval()
	_preparer_raccords()
	if pauses:
		await _pause("boucle : raccords")
	_boucle = PackedVector3Array()
	_d_sommets = []
	_zones.clear()
	var L: float = longueur_h()
	var xm: float = _x_brin(true)
	var xd: float = _x_brin(false)
	var ya: float = terrain(0.0) + H_CABLE_GARE
	var yb: float = terrain(L) + H_CABLE_GARE
	var R: float = voie * 0.5
	# 1. gare aval : du nez de gare (brin descente) autour de la poulie au nez (brin montée)
	var s0: float = 0.0
	if famille == "perche_debrayable":
		# TKD : roue motrice haute et inclinée, décalée côté montée (x_poulie) ; brin retour sous la grande poulie
		var cx: float = x_poulie(true)
		var Rp: float = R_POULIE_TKD
		var sm: float = signf(xm)
		var th: float = atan(PENTE_TKD)
		var yr: float = ya + dz_roue_tkd()
		_tangence_c = []
		var pc: Vector3 = poulie_retour_tkd()
		var tg: Array = _tangence_retour_tkd()
		var w3: Vector3 = Vector3((tg[1] as Vector2).x, 0.0, (tg[1] as Vector2).y)
		var a_t: float = float(tg[2])
		# brin retour : du nez (relevé : leve_retour_tkd) jusque sous la grande poulie de renvoi, dans le plan du brin,
		# qui le remet dans le plan incliné de la roue
		_retour_tkd_c = Vector2(NAN, NAN)
		virages_tkd = {}
		var a_in: float = atan(_pente_retour_tkd())
		_ajouter(Vector3(_x_brin(false) + decalage_descente(0.0), y_cable(0.0, false), 0.0))
		for k in range(0, 7):
			var a1: float = lerpf(a_in, th, float(k) / 6.0)
			_ajouter(vers_ligne_aval(Vector3(pc.x, pc.y - cos(a1) * Rp, pc.z) - w3 * (sin(a1) * Rp)))
		# montée vers la roue (tangent au point a_t), puis demi-tour dans le plan incliné (l'arrière plus haut) :
		# π − a_t d'enroulement
		_ajouter(vers_ligne_aval(Vector3(cx - cos(a_t) * Rp * sm, yr + sin(a_t) * Rp * sin(th), l_gare + sin(a_t) * Rp * cos(th))))
		for k in range(1, 24):
			var a0: float = lerpf(a_t, PI, float(k) / 24.0)
			var r: float = sin(a0) * Rp
			_ajouter(vers_ligne_aval(Vector3(cx - cos(a0) * Rp * sm, yr + r * sin(th), l_gare + r * cos(th))))
		_ajouter(vers_ligne_aval(Vector3(xm, yr, l_gare)))
		# brin montée : droit, le long du magasin, jusqu'au nez
		var nb: int = 14
		for k in range(1, nb + 1):
			var z: float = l_gare * (1.0 - float(k) / nb)
			_ajouter(vers_ligne_aval(Vector3(xm, ya + PENTE_TKD * z, z)))
		_zones.append([s0, _longueur(), "gare_aval"])
	else:
		_boucle_gare_aval(xm, xd, ya, R)
	if pauses:
		await _boucle_ligne(pauses, L, xm, xd, yb, R)
	else:
		_boucle_ligne(pauses, L, xm, xd, yb, R)


func _boucle_gare_aval(xm: float, xd: float, ya: float, R: float) -> void:
	var s0: float = 0.0
	_ajouter(Vector3(xd, ya, 0.0))
	var Rt: float = rayon_tour(true)
	var evase: bool = Rt > R + 0.001
	if evase:
		for k in range(0, 13):
			var ze: float = l_gare - L_EVASE * (1.0 - k / 12.0)
			_ajouter(Vector3(signf(xd) * lerpf(R, Rt, smoothstep(0.0, 1.0, k / 12.0)), ya, ze))
	else:
		_ajouter(Vector3(xd, ya, l_gare))
	for k in range(1, 24):
		var a: float = PI * float(k) / 24.0
		# demi-tour par l'arrière de la gare (+Z), de xd vers xm
		_ajouter(Vector3(-cos(a) * Rt * signf(xm), ya, l_gare + sin(a) * Rt))
	if evase:
		for k in range(0, 13):
			var ze2: float = l_gare - L_EVASE * (k / 12.0)
			_ajouter(Vector3(signf(xm) * lerpf(Rt, R, smoothstep(0.0, 1.0, k / 12.0)), ya, ze2))
	else:
		_ajouter(Vector3(xm, ya, l_gare))
	_ajouter(Vector3(xm, ya, 0.0))
	_zones.append([s0, _longueur(), "gare_aval"])


func _boucle_ligne(pauses: bool, L: float, xm: float, xd: float, yb: float, R: float) -> void:
	# 2. brin montée
	var d: float = _pas_ligne(0.0)
	if _yc_boucle.size() == 4:
		var dm: PackedFloat64Array = _yc_boucle[0]
		var ym: PackedFloat64Array = _yc_boucle[1]
		for j in range(dm.size()):
			_ajouter(VirageTkd.point(self, true, dm[j], Vector3(xm + decalage_montee(dm[j]), ym[j], -dm[j])))
	else:
		var n_m: int = 0
		while d < L:
			_ajouter(VirageTkd.point(self, true, d, Vector3(xm + decalage_montee(d), y_cable(d), -d)))
			d += _pas_ligne(d)
			n_m += 1
			if pauses and n_m % 8 == 0:
				await _pause("boucle : tracé")
	_ajouter(Vector3(xm, yb, -L))
	# 3. gare amont (TKD : dans le plan incliné du câble qui arrive — pente_arrivee_tkd — : pas d'angle au nez)
	var s1: float = _longueur()
	var pa: float = pente_arrivee_tkd()
	var tha: float = atan(pa)
	var yc: float = yb + pa * l_gare
	_ajouter(Vector3(xm, yc, -L - l_gare))
	for k in range(1, 24):
		var a2: float = PI * float(k) / 24.0
		_ajouter(Vector3(cos(a2) * R * signf(xm), yc + sin(a2) * R * sin(tha), -L - l_gare - sin(a2) * R * cos(tha)))
	_ajouter(Vector3(xd, yc, -L - l_gare))
	_ajouter(Vector3(xd, yb, -L))
	_zones.append([s1, _longueur(), "gare_amont"])
	# 4. brin descente, jusqu'au nez de la gare aval (le point de départ)
	d = L - _pas_ligne(L, -1.0)
	if _yc_boucle.size() == 4:
		var dd: PackedFloat64Array = _yc_boucle[2]
		var yd: PackedFloat64Array = _yc_boucle[3]
		for j2 in range(dd.size()):
			_ajouter(VirageTkd.point(self, false, dd[j2], Vector3(xd + decalage_descente(dd[j2]) + decalage_axe(dd[j2]), yd[j2], -dd[j2])))
	else:
		var n_d: int = 0
		while d > 0.0:
			_ajouter(VirageTkd.point(self, false, d, Vector3(xd + decalage_descente(d) + decalage_axe(d), y_cable(d, false), -d)))
			d -= _pas_ligne(d, -1.0)
			n_d += 1
			if pauses and n_d % 8 == 0:
				await _pause("boucle : tracé")
	longueur_boucle = _longueur() + _boucle[_boucle.size() - 1].distance_to(_boucle[0])


## Hauteurs du câble des deux brins aux abscisses de _construire_boucle, calculées d'avance par tranches (la
## boucle d'un bloc : jusqu'à 33 ms aux Lanches, relevé du 07/11/2026) ; mêmes abscisses, mêmes appels.
var _yc_boucle: Array = []


func _precalculer_boucle() -> void:
	_yc_boucle = []
	virages_tkd = {}
	var L: float = longueur_h()
	var dm: PackedFloat64Array = PackedFloat64Array()
	var ym: PackedFloat64Array = PackedFloat64Array()
	var dd: PackedFloat64Array = PackedFloat64Array()
	var yd: PackedFloat64Array = PackedFloat64Array()
	var d: float = _pas_ligne(0.0)
	while d < L:
		dm.append(d)
		ym.append(y_cable(d))
		d += _pas_ligne(d)
		if ym.size() % 150 == 0:
			await _pause("boucle")
	d = L - _pas_ligne(L, -1.0)
	while d > 0.0:
		dd.append(d)
		yd.append(y_cable(d, false))
		d -= _pas_ligne(d, -1.0)
		if yd.size() % 150 == 0:
			await _pause("boucle")
	_yc_boucle = [dm, ym, dd, yd]


## Poulies de virage des téléskis à perches débrayables (VirageTkd._table) : refaites à chaque tracé de la boucle.
var virages_tkd: Dictionary = {}


## Pas du tracé de la boucle ; `sens` +1 : en montant, −1 : en descendant (TKD : arrêté sur les points des poulies de virage).
func _pas_ligne(d: float, sens: float = 1.0) -> float:
	var p: float = _pas_ligne_ordinaire(d)
	return VirageTkd.pas(self, d, sens, p) if famille == "perche_debrayable" else p


## Pas d'échantillonnage du câble en ligne : fin dans les raccords des nez.
func _pas_ligne_ordinaire(d: float) -> float:
	var L: float = longueur_h()
	if tricable():
		if d < NEZ_3S + 1.0 or d > L - NEZ_3S - 1.0:
			return 0.5
		for p in pylones:
			var bs: Vector2 = bouts_sabot_3s(p)
			if d > bs.x - RACCORD_SABOT_3S - 1.0 and d < bs.y + RACCORD_SABOT_3S + 1.0:
				return 0.5
		return 3.0
	if d < 2.0 * _h_nez[0] + 1.0 or d > L - 2.0 * _h_nez[1] - 1.0:
		return 0.5
	# fin aussi dans les raccords des pylônes
	for l_r in _raccords:
		for r in l_r:
			if absf(d - float(r[0])) < float(r[1]) + 3.0:
				return 0.5
	return 3.0


func _ajouter(p: Vector3) -> void:
	if _boucle.size() > 0:
		_cumul.append(_cumul[_cumul.size() - 1] + _boucle[_boucle.size() - 1].distance_to(p))
	else:
		_cumul = PackedFloat32Array([0.0])
	_boucle.append(p)


func _longueur() -> float:
	return _cumul[_cumul.size() - 1] if _cumul.size() > 0 else 0.0


## Point et direction (horizontale) de la boucle à l'abscisse s, pour un
## véhicule : le câble lui-même ne plonge pas (voir `_plongee`).
func point(s: float) -> Array:
	var r: Array = _point_cable(s)
	var dy: float = _plongee(s)
	if dy != 0.0:
		r[0] = (r[0] as Vector3) + Vector3(0, dy, 0)
	return r


## Embarquement des télésièges, comme dans les vraies gares : on attend
## derrière les PORTILLONS, ils s'ouvrent après le passage d'un siège, on
## avance jusqu'à la LIGNE D'ARRÊT et le siège suivant arrive par derrière.
## Pour passer au-dessus des portillons fermés, les sièges contournent la
## poulie 0,85 m plus haut et « plongent » à hauteur d'assise juste après
## eux (retour d'utilisateur, 22/10/2026).
## (plus de « plongée » : le rail reste au même niveau sur toute la gare,
## poulie comprise — retour d'utilisateur, 22/10/2026)
const PLONGEE: float = 0.0
## Le câble tourne sur une poulie un peu plus petite que la voie : rentré par
## les galets de déviation, il laisse passer les pinces débrayées autour.
const RETRAIT_POULIE: float = 0.45
const Z_DEVIATION: float = 2.5


## Arrivée d'un TKD (retour d'essai PC du 29/11/2026 : « les arrivées des TKD, refais-les d'après des photos, et ne mets
## pas d'angle fantôme du câble ») : sur les photos et le schéma Poma (poulie flottante, remontees-mecaniques.net), la
## roue d'arrivée est inclinée dans le plan des deux brins qui arrivent. Pente (m/m, > 0 : le câble monte vers l'amont)
## du câble au nez de la gare amont, moyenne des deux brins (chaînettes du dernier pylône au nez : pas de raccord aux
## téléskis) ; le câble la garde dans la gare jusqu'à la roue, inclinée d'autant. Bornée à ±0,4.
func pente_arrivee_tkd() -> float:
	if famille != "perche_debrayable":
		return 0.0
	var L: float = longueur_h()
	var e: float = minf(3.0, L * 0.25)
	var pm: float = (y_cable(L) - y_cable(L - e)) / e
	var pd: float = (y_cable(L, false) - y_cable(L - e, false)) / e
	return clampf((pm + pd) * 0.5, -0.4, 0.4)


## Hauteur de la roue d'arrivée d'un TKD au-dessus de la hauteur de câble en gare (m).
func dz_arrivee_tkd() -> float:
	return pente_arrivee_tkd() * l_gare


func dz_roue_tkd() -> float:
	return PENTE_TKD * l_gare


## Pente (vers l'arrière, dy/dz) du brin retour entre le nez et la grande poulie : celle du câble droit qui vient
## du premier pylône, tangent au bas de la poulie.
func _pente_retour_tkd() -> float:
	return _retour_tkd().y


## Point du câble d'un brin en d, repère de la ligne (comme le tracé de la boucle).
func _point_brin(d: float, montee: bool) -> Vector3:
	if montee:
		return Vector3(_x_brin(true) + decalage_montee(d), y_cable(d), -d)
	return Vector3(_x_brin(false) + decalage_descente(d) + decalage_axe(d), y_cable(d, false), -d)


## Relevé du brin retour d'un TKD au-dessus de son tracé brut (bancs, diagnostics).
func leve_retour_tkd(d: float) -> float:
	var i1: int = premier_retour()
	if i1 < 0 or d >= float(pylones[i1]["d"]):
		return 0.0
	return y_cable(d, false) - _y_cable_brut(d, false) - surhausse_retour_tkd(d)


## Diamètres relevés [aval, amont] quand les deux poulies diffèrent (reportage de l'appareil).


## Rayon du demi-tour des véhicules : ils contournent la poulie d'au moins le
## retrait. Sur une ligne dont la poulie vaut la voie, la gare s'évase pour cela.
func rayon_tour(aval: bool) -> float:
	var R: float = voie * 0.5
	if not DonneesStation.table("DIAMETRES_POULIES").has(String(name)):
		return R
	return maxf(R, rayon_poulie(aval) + RETRAIT_POULIE)


func rayon_poulie(aval: bool = true) -> float:
	if aval and famille == "perche_debrayable":
		return R_POULIE_TKD
	if fixe():
		return voie * 0.5           # le câble porte les sièges : poulie = voie
	if DonneesStation.table("DIAMETRES_POULIES").has(String(name)):
		return float(DonneesStation.table("DIAMETRES_POULIES")[String(name)][0 if aval else 1]) * 0.5
	return voie * 0.5 - RETRAIT_POULIE


func x_arret(l: float) -> float:
	if fixe():
		return l_gare + PI * voie * 0.5 + 1.0   # juste après le demi-tour
	if jumelee != null and role == "bas" and not continu:
		return l - L_FREIN - 2.0 - ALLONGE_BAS
	return l - L_FREIN - 2.0          # ligne d'arrêt, encore à vitesse d'embarquement


## Abscisse (dans la zone de gare) où l'on se lève du siège.
## (Bollin, en haut : au milieu du demi-tour, à 90° de la montée, hors du passage des sièges de Fresse — 02/12/2026.)
func x_debarquement(aval: bool = true) -> float:
	if jumelee != null and role == "bas" and not aval:
		return l_gare + (longueur_zone(false) - 2.0 * l_gare) * 0.5
	return l_gare - 3.0 if fixe() else L_FREIN + 1.0


func x_portillons(l: float) -> float:
	return x_arret(l) - 2.2


func _plongee(s: float) -> float:
	if PLONGEE == 0.0 or famille.begins_with("cabine") or famille.begins_with("perche"):
		return 0.0
	var z: Array = zone(s)
	if z[0] == "ligne":
		return 0.0
	var x: float = z[1]
	var l: float = z[2]
	var monte: float = smoothstep(L_FREIN + 2.0, L_FREIN + 4.5, x)        # après le débarquement
	var descend: float = 1.0 - smoothstep(x_portillons(l) + 0.4, x_arret(l) - 0.5, x)
	return PLONGEE * monte * descend


func _point_cable(s: float) -> Array:
	s = fposmod(s, longueur_boucle)
	var n: int = _boucle.size()
	if s >= _cumul[n - 1]:
		var a: Vector3 = _boucle[n - 1]
		var b: Vector3 = _boucle[0]
		var u: float = (s - _cumul[n - 1]) / maxf(longueur_boucle - _cumul[n - 1], 0.001)
		return [a.lerp(b, u), (b - a)]
	var lo: int = 0
	var hi: int = n - 1
	while hi - lo > 1:
		var m: int = (lo + hi) / 2
		if _cumul[m] <= s:
			lo = m
		else:
			hi = m
	var u2: float = (s - _cumul[lo]) / maxf(_cumul[hi] - _cumul[lo], 0.001)
	return [_boucle[lo].lerp(_boucle[hi], u2), _boucle[hi] - _boucle[lo]]


## Dans quelle gare (et où) se trouve l'abscisse s : [zone, x depuis l'entrée, longueur de zone].
func zone(s: float) -> Array:
	s = fposmod(s, longueur_boucle)
	for z in _zones:
		if s >= z[0] and s <= z[1]:
			return [z[2], s - float(z[0]), float(z[1]) - float(z[0])]
	return ["ligne", 0.0, 0.0]


## Avance du lanceur de sortie (m) : l'accélération commence d'autant plus tôt et finit d'autant avant le nez.
## Intermédiaire de Bollin, vers le bas : dès que la ligne est unique, après l'aiguillage (retour d'essai du 03/12/2026).
## (Sans cette fonction dans le module C++, 0 des deux côtés : les deux calculs restent les mêmes.)
static var _avance_possible: int = -1


func avance_lanceur(nom_zone: String, l: float = -1.0) -> float:
	# (les deux tronçons : sur le rail commun, les sièges des deux files ont la même vitesse)
	if not _lie_zone(nom_zone):
		return 0.0
	if _avance_possible < 0:
		_avance_possible = int(not ClassDB.class_exists("NoyauRemontee") or ClassDB.class_has_method("NoyauRemontee", "set_avances"))
	var a: float = ALLONGE_BAS
	# intermédiaire à arrêt réel : quai court, la cabine repart dès la fin du quai (QUAI_ARRET)
	if l > 0.0 and arret_inter(nom_zone):
		a = maxf(a, l - L_FREIN - fin_quai_arret())
	return a * float(_avance_possible)


## Intermédiaire à ARRÊT RÉEL (Jardin Alpin, quai court) : partie lente réduite au quai (portes, descente puis montée),
## la cabine repart aussitôt (avance_lanceur). Avant le 12/12/2026, celle d'un terminus : 82 s par arrêt, 563 s au banc
## pour 451 réels (RM.net). ESTIMÉ, calé sur la fiche : 59,5 s au-delà de longueur / vitesse pour les deux arrêts.
const QUAI_ARRET: float = 4.0          # m à vitesse d'embarquement après le freinage (ESTIMÉ)
const PORTES_ARRET: float = 0.5        # m pour ouvrir, autant pour fermer (ESTIMÉ)


func fin_quai_arret() -> float:
	return L_FREIN + QUAI_ARRET


## Vitesse à l'abscisse s : pleine vitesse en ligne ; en gare, freinage à
## décélération constante jusqu'à la vitesse d'embarquement, puis
## accélération avant la sortie.
func vitesse_en(s: float) -> float:
	var z: Array = zone(s)
	if z[0] == "ligne" or fixe() or pulsee():
		return vitesse
	# sur toute la longueur du lanceur, la vitesse suit profil_lanceur (avant le 14/11/2026, un
	# « smootherstep ») : dérivée nulle aux deux bouts, donc accélération
	# nulle à l'entrée et à la sortie, continue et régulière entre les deux —
	# pas d'à-coup à l'entrée du lanceur ni à l'embrayage (retour d'utilisateur, 22/10/2026)
	var x: float = z[1]
	var l: float = z[2]
	# (profil sur l'énergie cinétique v² : la décélération est la plus forte
	# au milieu du lanceur, pas près de l'entrée où la vitesse est grande)
	var t: float = clampf(minf(x, maxf(l - x - avance_lanceur(String(z[0]), l), 0.0)) / L_FREIN, 0.0, 1.0)
	var lisse: float = profil_lanceur(t)
	var vm: float = v_min_zone(String(z[0]))
	return sqrt(vitesse * vitesse - (vitesse * vitesse - vm * vm) * lisse)


## Part de l'énergie cinétique perdue à la fraction t du lanceur : décélération constante au milieu,
## raccordée en douceur (rampes « smoothstep » sur 20 % à chaque bout : accélération et à-coup continus).
## Pic 1,25 × la moyenne au lieu de 1,875 × avec l'ancien « smootherstep » (audit du 14/11/2026 :
## 2,55 m/s² au Vallon, 2,92 au 3S, pour 1 à 1,5 dans les vraies gares) — sans allonger les gares.
const RAMPE_LANCEUR: float = 0.2


static func profil_lanceur(t: float) -> float:
	var r: float = RAMPE_LANCEUR
	t = clampf(t, 0.0, 1.0)
	var f: float
	if t < r:
		var u: float = t / r
		f = r * (u * u * u - 0.5 * u * u * u * u)
	elif t <= 1.0 - r:
		f = 0.5 * r + (t - r)
	else:
		var u2: float = (1.0 - t) / r
		f = (1.0 - r) - r * (u2 * u2 * u2 - 0.5 * u2 * u2 * u2 * u2)
	return f / (1.0 - r)


# --- gares, pylônes, câble ----------------------------------------------------------

func _gare(aval: bool) -> void:
	var g: Node3D = Node3D.new()
	g.name = "GareAval" if aval else "GareAmont"
	var L: float = longueur_h()
	var y0: float = terrain(0.0 if aval else L)
	var zc: float = z_poulie(aval)     # axe de la poulie (funitel : derrière le demi-tour des cabines)
	var znez: float = 0.0 if aval else -L
	g.position = Vector3(0, y0, 0)
	if aval and rot_aval != 0.0:
		g.rotation.y = rot_aval
	_enfant(g)
	var dz: float = zc - znez
	var zm: float = (zc + znez) * 0.5 + signf(dz) * 4.0
	var long_g: float = absf(dz) + voie * 0.5 + 3.5 + 5.0      # + aire d'attente derrière la poulie
	# dalle et quais
	# plate-forme : quai (et rampe d'accès côté portillons) sur un
	# terrassement de neige damée dont chaque talus descend jusqu'au terrain
	# réel (retour d'utilisateur, 23/10/2026 : « le soubassement de toutes tes
	# gares, c'est n'importe quoi » — des troncs de pyramide de 6,4 m de
	# profondeur fixe, qui sortaient en surplomb quand le terrain plongeait)
	# (téléski : pas de quai, la gare est posée sur la neige)
	# gare déjà bâtie par la station (édifice : Panoramic Mont-Blanc à l'Aiguille du Midi) : la poulie seule
	var batie: String = String(reglage("gare_batie", ""))
	var deja_batie: bool = batie == "les_deux" or batie == ("aval" if aval else "amont")
	if not teleski() and not deja_batie:
		var tri_t: PackedVector3Array = await _terrassement(aval)
		var mt: MeshInstance3D = await _mesh_terrassement(tri_t, y0, _socle_gare(aval), ReliefBuilder.niveau_palier(String(name), aval))
		g.add_child(mt)
		if mt.has_meta("socle"):
			# (frère, pas enfant : la fusion de la gare libère le terrassement avant de reprendre ses enfants)
			g.add_child(mt.get_meta("socle"))
			mt.remove_meta("socle")
	await _pause("gare : terrassement")
	# carénage en gélule sur colonnes, cabine du conducteur (photos des
	# gares BMF du Marmottes Express, retour d'utilisateur, 23/10/2026)
	if deja_batie:
		pass
	elif tricable():
		_gare_3s(g, znez, zc, aval)
	elif teleski():
		TeleskiGare.new(self).construire(g, aval, znez, zc)
	elif style_gare() == "bmf":
		_capot(g, znez, zc, aval)
		_cabine_conducteur(g, znez, dz, aval)
	else:
		# carénage du constructeur (Doppelmayr, Poma, Garaventa, fixes…)
		var gc: GareCarenage = GareCarenage.new(self)
		gc.elarg = elargissement(aval)
		gc.aval = aval
		# télésièges débrayables (photos du 25/12/2026) : gare ancienne à toit en berceau, habillage des gares récentes
		if GareTsd.ancienne(self):
			GareTsd.new(self, gc).tonneau(g, znez, zc)
		else:
			gc.construire(g, znez, zc, style_gare())
			if GareTsd.recente(self):
				GareTsd.new(self, gc).habiller(g, znez, zc)
		if famille.begins_with("cabine"):
			# (intermédiaire d'une ligne continue : un seul bâtiment, celui du tronçon du dessous)
			if not (continu and aval and lien(true) != null):
				if chalet_moderne():
					# (23/12/2026, demande d'utilisateur : « tu remplaces nos trucs par ce bâtiment, haut et bas, TCD
					# et TSD modernes ») le chalet contemporain remplace le grand chalet de gare
					_cabine_conducteur(g, znez, dz, aval)
				else:
					gc.batiment(g, aval)          # le bâtiment de la gare remplace la cabine du conducteur
		else:
			_cabine_conducteur(g, znez, dz, aval)
	if tricable():
		# 3S : pas de poulie au demi-tour — les cabines tournent sur leur rail,
		# le tracteur file derrière, vers la tension (aval) ou la motrice (amont)
		await _pause("gare : carénage")
		Machinerie3S.new(self).equipements(g, aval)
		await _pause("gare : machinerie 3S")
		Machinerie3S.new(self).maillage_quais(g, aval)
		await _pause("gare : quais 3S")
		MeshMerge.merge(g, [], "Gare")
		return
	await _pause("gare : carénage")
	# poulie de demi-tour (motrice en amont, retour-tension en aval)
	var R: float = voie * 0.5
	# la roue tourne (nœud à part) ; arbre et bâti restent dans la gare
	var cp: Vector3 = Vector3(x_poulie(aval), H_CABLE_GARE + (Y_HAUT_FUNITEL if funitel() else 0.0), zc)
	if gare_oeuf() != null:
		cp.y -= GareOeuf.CHUTE          # (câble plongé sous les pinces ouvertes)
	var pivot: Node3D = g
	var bas_roue: Basis = Basis.IDENTITY
	if famille == "perche_debrayable":
		if aval:
			# TKD : roue haute, inclinée vers l'avant dans l'axe du brin montée
			cp.y += dz_roue_tkd()
			bas_roue = Basis(Vector3.RIGHT, -atan(PENTE_TKD))
		else:
			# arrivée : roue dans le plan du câble qui arrive (pente_arrivee_tkd), comme la poulie flottante Poma
			cp.y += dz_arrivee_tkd()
			bas_roue = Basis(Vector3.RIGHT, atan(pente_arrivee_tkd()))
		pivot = Node3D.new()
		pivot.name = "Inclinaison"
		pivot.transform = Transform3D(bas_roue, cp)
		g.add_child(pivot)
	var roue: Node3D = Node3D.new()
	roue.name = "Poulie"
	roue.position = cp if pivot == g else Vector3.ZERO
	pivot.add_child(roue)
	_poulie(roue, Vector3.ZERO, rayon_poulie(aval), aval)
	await _pause("gare : poulie, pièces")
	var fixes: Array = roue.get_children().slice(_coupe_poulie)
	for n in fixes:
		roue.remove_child(n)
		if alpha != null and alpha.aval == aval:
			continue
		pivot.add_child(n)
		if pivot == g:
			(n as Node3D).position += cp
	if alpha != null and alpha.aval == aval:
		alpha.prendre_poulie(roue, fixes)
	MeshMerge.merge(roue, [], "Roue")
	await _pause("gare : poulie")
	# vitesse du câble en ligne, au rayon de la gorge ; sens de la boucle
	_poulies.append([roue, signf(_x_brin(true)) * vitesse / rayon_poulie(aval)])
	if funitel():
		# deux poulies côte à côte, décalées de l'écart des câbles, la seconde un peu plus bas (_boucles_tracteur) ;
		# arbre et bâti sur l'axe de la première
		roue.position.x += E_FUNITEL * 0.5
		for n2 in fixes:
			(n2 as Node3D).position.x += E_FUNITEL * 0.5
		var roue2: Node3D = roue.duplicate() as Node3D
		roue2.name = "Poulie2"
		roue2.position = roue.position + Vector3(-E_FUNITEL, -DY_POULIE_FUNITEL, 0.0)
		pivot.add_child(roue2)
		_poulies.append([roue2, signf(_x_brin(true)) * vitesse / rayon_poulie(aval)])
	# galets de déviation (axe vertical) : ils rentrent le câble de la voie
	# de ligne au diamètre de la poulie, juste après le nez de la gare
	for sx in ([] if fixe() or rayon_poulie(aval) >= voie * 0.5 - 0.01 else [-1.0, 1.0]):
		for k in range(3):
			var zd: float = znez + signf(dz) * (Z_DEVIATION + 0.7 * k)
			# sous le câble, côté intérieur : là où il s'enroule (convexe)
			var xd: float = sx * (_x_rentre(Z_DEVIATION + 0.7 * k, aval) - 0.21 - diametre_cable * 0.0005)
			var yd: float = H_CABLE_GARE - (GareOeuf.plongee(Z_DEVIATION + 0.7 * k) if gare_oeuf() != null else 0.0)
			RemonteeKit.galet(g, Vector3(xd, yd, zd), 0.21)
			(g.get_child(g.get_child_count() - 1) as Node3D).transform.basis = Basis(Vector3.FORWARD, 0.0).scaled(Vector3.ONE * 0.21 / RollerMesh.R_BANDE)
			RemonteeKit.boite_en(g, Vector3(0.22, 0.04, 0.30), Vector3(xd, yd + 0.16, zd), "galva_pylone")
			RemonteeKit.boite_en(g, Vector3(0.10, 1.4, 0.10), Vector3(xd, yd + 0.86, zd), "galva_pylone")
	# ligne d'embarquement (bande jaune) côté montée en aval, côté descente en amont
	if teleski():
		# (et les poulies verticales des TKD, qui tournent : TeleskiGare._poulie_verticale)
		var garder: Array = [g.get_node("Inclinaison") if g.has_node("Inclinaison") else g.get_node("Poulie")]
		for c in g.get_children():
			if String(c.name).begins_with("PoulieVerticale"):
				garder.append(c)
		MeshMerge.merge(g, garder, "Gare")
		return
	var xb: float = _x_brin(aval)
	var l_th: float = 2.0 * l_gare + PI * voie * 0.5
	# (télésièges : plus de bande jaune, c'est le tapis et son « STOP » qui marquent l'arrêt — demande
	# d'utilisateur du 06/11/2026)
	if famille.begins_with("cabine") and not GareTcdModerne.quai_releve(self):
		# (seuil de 5 cm, pied sous le sol : à 2 cm du relief nivelé, il lui disputait l'affichage — banc_sols_gares)
		RemonteeKit.boite_en(g, Vector3(voie * 0.5 + 0.8, 0.15, 0.12), Vector3(xb * 0.6, -0.025, znez + signf(dz) * (l_th - x_arret(l_th) + 0.5)), "jaune_securite")
	# (funitel : la seconde poulie aussi hors de la fusion — fondue dans le maillage fixe de la gare, son nœud tournait
	# à vide et elle restait immobile ; retour d'essai du 14/12/2026 : « il n'y en a qu'une qui tourne »)
	var tournent: Array = [g.get_node("Inclinaison") if g.has_node("Inclinaison") else g.get_node("Poulie")]
	if g.has_node("Poulie2"):
		tournent.append(g.get_node("Poulie2"))
	if g.has_node("ChariotAlpha"):
		tournent.append(g.get_node("ChariotAlpha"))
	MeshMerge.merge(g, tournent, "Gare")


## Quais d'une télécabine débrayable (retour d'utilisateur du 28/11/2026 : « aux gares des TCD, il y a des quais à
## l'extérieur du virage des cabines, un peu comme le 3S » ; photos du TCD10 du Vallon, remontees-mecaniques.net :
## « la zone d'embarquement se situe tout le long du contour », gare de plain-pied) : une bande de béton au niveau du
## plancher des cabines, à l'EXTÉRIEUR de leur chemin (côté portes), de la fin du freinage au lanceur, autour du
## demi-tour compris ; nez jaune côté cabines, à QUAI_JEU de leur flanc.
const QUAI_DEMI_CABINE: float = 1.10
const GareTcdModerne: GDScript = preload("res://scripts/gare_tcd_moderne.gd")      # télécabines modernes : quai et fosse
const GareTsd: GDScript = preload("res://scripts/gare_tsd.gd")                    # télésièges débrayables : deux époques
const GareTsfRenvoi: GDScript = preload("res://scripts/gare_tsf_renvoi.gd")       # télésièges fixes : renvoi du haut
const Cabanes: GDScript = preload("res://scripts/cabanes_remontees.gd")           # cabane motrice, tableau ouvert / fermé
const Abords: GDScript = preload("res://scripts/abords_remontees.gd")             # cordes, banderoles, bornes, tourniquets
const QUAI_JEU: float = 0.15
const QUAI_LARGEUR: float = 3.2
const QUAI_NEZ: float = 0.30


func _quais_cabine(g: Node3D, aval: bool) -> void:
	if tricable() or famille == "cabine_tph" or famille == "cabine_funi":
		return
	if GareTcdModerne.quai_releve(self):
		GareTcdModerne.quais(self, g, aval)
		return
	var s0: float = s_gare(aval, 0.0)
	var l: float = longueur_zone(aval)
	# (retour d'essai PC du 29/11/2026 : « le quai en gare, il faut qu'il soit en hauteur pour être au même niveau que
	# le plancher des cabines, et il est recouvert d'un caoutchouc noir avec des trous ronds, truc standard ») : dessus
	# au plancher intérieur des cabines à quai (0,20 m au-dessus du bas de la caisse : 0,15 m ici, mesuré en jeu), nez
	# vertical jaune côté cabines, dalles de caoutchouc noir à pastilles, flanc extérieur ; collisions (une marche que
	# le pas franchit, SkieurJoueur.MARCHE_MAX)
	var y: float = H_CABLE_GARE - (VehiculeRemontee.h_susp_cabine_ligne(String(name), famille, places_tc()) + 0.10 + 2.25) + 0.20
	var faces: PackedVector3Array = PackedVector3Array()
	var bandes: Array = [[QUAI_DEMI_CABINE + QUAI_JEU, QUAI_DEMI_CABINE + QUAI_JEU + QUAI_NEZ, "jaune_securite"],
		[QUAI_DEMI_CABINE + QUAI_JEU + QUAI_NEZ, QUAI_DEMI_CABINE + QUAI_JEU + QUAI_LARGEUR, "caoutchouc_pastilles"]]
	for bd in bandes:
		var st: SurfaceTool = SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var prec: Array = []
		var x: float = L_FREIN - 1.0
		var interieur: bool = bd[2] == "jaune_securite"
		while x <= l - L_FREIN + 1.01:
			var p: Vector3 = _point_cable(s0 + x)[0]
			var o: Vector3 = _dehors(s0 + x)
			var a: Vector3 = Vector3(p.x, 0, p.z) + o * float(bd[0])
			var b: Vector3 = Vector3(p.x, 0, p.z) + o * float(bd[1])
			var e: Array = [Vector3(a.x, y, a.z), Vector3(b.x, y, b.z), Vector3(a.x, 0.0, a.z), Vector3(b.x, 0.0, b.z)]
			if not prec.is_empty():
				var quads: Array = [[prec[0], e[0], e[1], prec[1]]]
				# nez (côté cabines) sur la bande jaune, flanc extérieur sur la bande de caoutchouc
				quads.append([prec[2], e[2], e[0], prec[0]] if interieur else [prec[1], e[1], e[3], prec[3]])
				for qd in quads:
					for t in [[qd[0], qd[1], qd[2]], [qd[0], qd[2], qd[3]]]:
						var nrm: Vector3 = ((t[1] as Vector3) - t[0]).cross((t[2] as Vector3) - t[0])
						var ordre: Array = t
						var vers: Vector3 = Vector3.UP if absf(nrm.y) > 0.5 * nrm.length() else o * (-1.0 if interieur else 1.0)
						if nrm.dot(vers) > 0.0:
							ordre = [t[0], t[2], t[1]]
						for v in ordre:
							st.set_normal(vers)
							st.add_vertex(v)
							faces.append(v)
			prec = e
			x += 0.5
		var mi: MeshInstance3D = MeshInstance3D.new()
		mi.name = "Quai" if not interieur else "NezQuai"
		mi.mesh = MeshMerge.valider(st)
		mi.material_override = RemonteeKit.mat(bd[2])
		g.add_child(mi)
	if not faces.is_empty():
		var corps: StaticBody3D = StaticBody3D.new()
		corps.name = "CollisionsQuai"
		corps.collision_layer = CollisionsJeu.COUCHE_DECOR
		corps.collision_mask = 0
		var cs: CollisionShape3D = CollisionShape3D.new()
		var cc: ConcavePolygonShape3D = ConcavePolygonShape3D.new()
		cc.set_faces(faces)
		cc.backface_collision = true
		cs.shape = cc
		corps.add_child(cs)
		g.add_child(corps)


# --- plate-forme de gare -----------------------------------------------------------

const PENTE_RAMPE: float = 0.10     # rampe d'accès côté portillons (10 %)
## Longueur de la rampe d'accès derrière chaque gare [aval, amont] : posée
## par RemonteesDomaine d'après le relief, pour que la piste arrive à
## niveau du quai côté portillons (retour d'utilisateur, 23/10/2026).
var rampes: Array = [0.0, 0.0]
## Distance du nez de la gare au bout du quai, côté portillons.
func bout_quai() -> float:
	var long_g: float = l_gare + voie * 0.5 + 8.5
	return (l_gare * 0.5 + 4.0) + long_g * 0.5


## Bords du quai : [demi-largeur à gauche (x−), à droite (x+), pente du
## talus à gauche, à droite (base / hauteur)]. Télésiège : côté ARRIVÉE, le
## quai s'arrête 1,6 m après le couloir des sièges et descend en pente douce
## (1 pour 6) : le skieur qui se lève glisse dessus, hors du chemin du siège
## (retour d'utilisateur, 23/10/2026).
const PENTE_DEBARQUEMENT: float = 6.0
const L_DESCENTE: float = 4.0         # longueur de la descente de débarquement (m)


func _bords_quai(aval: bool) -> Array:
	var hw: float = (voie + 10.0) * 0.5 + elargissement(aval)
	var bq: Array = [hw, hw, PENTE_TALUS, PENTE_TALUS]
	if famille.begins_with("siege"):
		var cote: int = 1 if _x_brin(not aval) > 0.0 else 0
		bq[cote] = voie * 0.5 + 1.6
		bq[cote + 2] = PENTE_DEBARQUEMENT
	return bq
## Talus de neige damée raccordé en pente douce (environ 16°) : à 32°, les
## gares semblaient posées sur des troncs de pyramide (retour d'utilisateur,
## 25/10/2026 : « les plates-formes des gares, c'est pas comme ça en vrai »).
const PENTE_TALUS: float = 3.5      # base / hauteur


var _terrassements: Dictionary = {}


## Le pied du pylône en d est-il sur une piste ? (faux hors du jeu : cuissons, bancs sans domaine)
func _sur_une_piste(d: float, t: float) -> bool:
	# (appelé pendant la construction, parfois sur un autre fil : domaine et repère relevés au lancement)
	return _domaine_pistes != null and not _domaine_pistes.hors_piste(xf_monde * Vector3(0, t, -d))


## Terrassement d'une gare (triangles, repère de la ligne) : dessus du quai
## et de la rampe d'accès, puis un talus le long de chaque bord, qui
## descend selon sa pente jusqu'à rencontrer le terrain (échantillonné tous
## les 50 cm) et s'y enfonce de 40 cm. Mis en cache : sert au maillage et
## à la collision.
## Longueur horizontale maximale d'un talus (au-delà : mur jusqu'au sol).
const TALUS_MAX: float = 20.0
## Gares posées sur un socle bâti plutôt que sur un remblai de neige : talus coupé court, puis mur raide
## jusqu'au sol, flancs dans le matériau du socle. Vallon de l'Iseran, aval : gare accolée à l'arrivée du
## Fornet sur l'éperon rocheux (bâtiment « Iseran », photos RM.net du Fornet) ; son remblai de neige
## descendait de 13 m sur 77 m de large (le « prisme blanc »).
## Le Vallon et l'arrivée du Fornet sont de plain-pied sur un palier commun (ReliefBuilder.PALIERS).


func _socle_gare(aval: bool) -> Array:
	return (DonneesStation.table("SOCLES_GARES").get(String(name), {}) as Dictionary).get(aval, [])


func _terrassement(aval: bool) -> PackedVector3Array:
	if _terrassements.has(aval):
		return _terrassements[aval]
	var L: float = longueur_h()
	var y0: float = terrain(0.0 if aval else L)
	var zc: float = z_poulie(aval)
	var znez: float = 0.0 if aval else -L
	var dz: float = zc - znez
	var zm: float = (zc + znez) * 0.5 + signf(dz) * 4.0
	var long_g: float = absf(dz) + voie * 0.5 + 3.5 + 5.0
	if tricable():
		# salle de la tension (aval) ou des machines (amont) derrière le demi-tour
		var plus: float = Machinerie3S.FOND_GARE - (voie * 0.5 + 3.0)
		long_g += plus
		zm += signf(dz) * plus * 0.5
	var trou: Array = Machinerie3S.new(self).fosse(aval) if tricable() else []
	var sgr: float = signf(dz)                         # vers l'arrière de la gare
	var z_av: float = zm - sgr * long_g * 0.5
	var z_ar: float = zm + sgr * long_g * 0.5
	var lr: float = float(rampes[0 if aval else 1])
	var bq: Array = _bords_quai(aval)
	var xg: float = -float(bq[0])
	var xd: float = float(bq[1])
	# abscisses le long de la gare, de l'avant au bout de la rampe
	var zs: Array = []
	var n_q: int = int(ceil(long_g))
	for k in range(n_q + 1):
		zs.append(z_av + sgr * long_g * float(k) / n_q)
	if lr > 0.5:
		var n_r: int = int(ceil(lr))
		for k in range(1, n_r + 1):
			zs.append(z_ar + sgr * lr * float(k) / n_r)
	var haut := func(z: float) -> float:
		var au_dela: float = (z - z_ar) * sgr
		return y0 - maxf(au_dela, 0.0) * PENTE_RAMPE
	# pente douce (débarquement) sur L_DESCENTE m au plus, puis talus normal :
	# sinon, sur un terrain plus raide qu'elle, elle ne le rejoignait jamais
	var socle: Array = _socle_gare(aval)
	var t_max: float = float(socle[1]) if not socle.is_empty() else TALUS_MAX
	# (`avant` : dernier point du talus encore au-dessus du sol. Le talus y passe avant de plonger sous le relief : tiré
	# droit du sommet au pied, 0,4 m sous le sol, il coupait le relief sous un angle de quelques pour cent quand la
	# pente douce longeait le terrain, et les deux neiges étaient confondues sur une bande de plus d'un mètre de large
	# tout le long de la gare — banc_sols_gares, 20 à 30 m² par gare à Zermatt et à Poutran)
	var avant: Array = [Vector3.ZERO]
	var pied := func(p: Vector3, n: Vector3, pente: float) -> Vector3:
		var l_douce: float = L_DESCENTE if pente > PENTE_TALUS and socle.is_empty() else 0.0
		var t: float = 0.0
		var y: float = p.y
		avant[0] = p
		var releves: Array = []          # [t, hauteur du talus, sol] aux points encore au-dessus du sol
		while t < t_max + l_douce:
			var q: Vector3 = p + n * t
			y = p.y - minf(t, l_douce) / pente - maxf(t - l_douce, 0.0) / PENTE_TALUS
			var g: float = _sol(q.x, q.z)
			if y <= g:
				# (relief modelé le long du talus — pièce de plain-pied, son raccord suit la même pente : c'est le
				# talus tiré droit jusqu'au pied qui s'en écarte le plus vite ; on garde celui des deux qui rase le
				# sol, à moins de 3 cm, sur la plus petite longueur)
				var t_av0: float = Vector2(avant[0].x - p.x, avant[0].z - p.z).length()
				var rase_droit: float = 0.0
				var rase_avant: float = 0.0
				releves.append([t, g - 0.4, g])
				for k in range(1, releves.size()):
					var ra: Array = releves[k - 1]
					var rb: Array = releves[k]
					var lg_k: float = float(rb[0]) - float(ra[0])
					# [écart au sol au début, à la fin] du tronçon : talus tiré droit, puis talus par le dernier point
					for cas in [[lerpf(p.y, g - 0.4, float(ra[0]) / t) - float(ra[2]), lerpf(p.y, g - 0.4, float(rb[0]) / t) - float(rb[2]), true],
							[float(ra[1]) - float(ra[2]), float(rb[1]) - float(rb[2]), false]]:
						var d0: float = cas[0]
						var d1: float = cas[1]
						var part: float = (1.0 if absf(d0) < 0.03 else 0.0) if absf(d1 - d0) < 1e-4 \
							else maxf(minf(maxf(d0, d1), 0.03) - maxf(minf(d0, d1), -0.03), 0.0) / absf(d1 - d0)
						if bool(cas[2]):
							rase_droit += part * lg_k
						elif float(rb[0]) <= t_av0 + 0.01:
							rase_avant += part * lg_k
				if rase_droit < rase_avant - 0.05:
					avant[0] = p
				return Vector3(q.x, g - 0.4, q.z)
			releves.append([t, y, g])
			# (6 cm au moins au-dessus du sol : à 15 % de pente, le dernier demi-mètre le rasait encore)
			var pente_ici: float = 1.0 / (pente if t < l_douce else PENTE_TALUS)
			var t_av: float = maxf(t - maxf(0.06 - (y - g), 0.0) / pente_ici, 0.0)
			var q_av: Vector3 = p + n * t_av
			avant[0] = Vector3(q_av.x, p.y - minf(t_av, l_douce) / pente - maxf(t_av - l_douce, 0.0) / PENTE_TALUS, q_av.z)
			t += 0.5
		# le terrain tombe plus vite que le talus : au lieu d'un plateau de
		# 60 m en porte-à-faux au-dessus de la pente (retour d'utilisateur,
		# 27/10/2026 : « terrassements surdimensionnés »), un mur raide jusqu'au sol
		var q2: Vector3 = p + n * t
		return Vector3(q2.x, _sol(q2.x, q2.z) - 0.4, q2.z)
	var tri: PackedVector3Array = PackedVector3Array()
	var quad := func(a: Vector3, b: Vector3, c: Vector3, d: Vector3) -> void:
		for t3 in [[a, b, c], [a, c, d]]:
			if ((t3[1] as Vector3) - (t3[0] as Vector3)).cross((t3[2] as Vector3) - (t3[0] as Vector3)).length_squared() > 1e-8:
				tri.append_array(PackedVector3Array(t3))
	# talus entre deux stations [sommet, pied, dernier point au-dessus du sol] : jusqu'à ce point, puis la plongée
	var pan := func(e0: Array, e1: Array) -> void:
		var m0: Vector3 = e0[2]
		var m1: Vector3 = e1[2]
		if m0.distance_to(e0[0]) < 0.01 and m1.distance_to(e1[0]) < 0.01:
			quad.call(e0[0], e1[0], e1[1], e0[1])
			return
		quad.call(e0[0], e1[0], m1, m0)
		quad.call(m0, m1, e1[1], e0[1])
	# dessus (percé de la fosse de la machinerie au 3S)
	if not trou.is_empty():
		var zt0: float = trou[2]
		var zt1: float = trou[3]
		for zt in [zt0, zt1]:
			if not zs.has(zt):
				zs.append(zt)
		zs.sort_custom(func(a: float, b: float) -> bool: return (a - b) * sgr < 0.0)
	for k in range(zs.size() - 1):
		var z0: float = zs[k]
		var z1: float = zs[k + 1]
		var zmid: float = (z0 + z1) * 0.5
		if not trou.is_empty() and zmid > float(trou[2]) and zmid < float(trou[3]):
			for bx in [[xg, float(trou[0])], [float(trou[1]), xd]]:
				quad.call(Vector3(bx[0], haut.call(z0), z0), Vector3(bx[1], haut.call(z0), z0), Vector3(bx[1], haut.call(z1), z1), Vector3(bx[0], haut.call(z1), z1))
			continue
		quad.call(Vector3(xg, haut.call(z0), z0), Vector3(xd, haut.call(z0), z0), Vector3(xd, haut.call(z1), z1), Vector3(xg, haut.call(z1), z1))
	# talus latéraux
	var bords: Array = [[xg, Vector3.LEFT, float(bq[2])], [xd, Vector3.RIGHT, float(bq[3])]]
	var pieds_cote: Array = []
	for bd in bords:
		var pts: Array = []
		for z in zs:
			var p: Vector3 = Vector3(bd[0], haut.call(z), z)
			var pd: Vector3 = pied.call(p, bd[1], bd[2])
			pts.append([p, pd, avant[0]])
			await _pause("gare : terrassement")      # (Leissières : 0,2 s d'un bloc sur PC)
		for k in range(pts.size() - 1):
			pan.call(pts[k], pts[k + 1])
		pieds_cote.append(pts)
	# talus des deux bouts (avant, bout de la rampe), et coins
	for bout in [[0, -sgr], [zs.size() - 1, sgr]]:
		var z: float = zs[bout[0]]
		var n: Vector3 = Vector3(0, 0, bout[1])
		var nx: int = int(ceil(xd - xg))
		var pts2: Array = []
		for k in range(nx + 1):
			var p: Vector3 = Vector3(lerpf(xg, xd, float(k) / nx), haut.call(z), z)
			var pd2: Vector3 = pied.call(p, n, PENTE_TALUS)
			pts2.append([p, pd2, avant[0]])
			await _pause("gare : terrassement")
		for k in range(pts2.size() - 1):
			pan.call(pts2[k], pts2[k + 1])
		# coins : du sommet aux pieds des deux talus voisins
		var g0: Array = pieds_cote[0][bout[0]]
		var d0: Array = pieds_cote[1][bout[0]]
		for cn in [[pts2[0], g0], [pts2[pts2.size() - 1], d0]]:
			var eb: Array = cn[0]
			var ec: Array = cn[1]
			quad.call(eb[0], eb[2], ec[2], ec[2])
			quad.call(eb[2], ec[2], ec[1], eb[1])
	_terrassements[aval] = tri
	return tri


## Maillage du terrassement (neige damée, double face, normales vers le
## haut et l'extérieur), dans le repère de la gare (posée à y0).
func _mesh_terrassement(tri: PackedVector3Array, y0: float, socle: Array = [], y_palier: float = NAN) -> MeshInstance3D:
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var palier: bool = not is_nan(y_palier)        # (altitude de la table PALIERS où la gare est posée)
	var bas_palier: float = 0.12
	var au_dessus: float = y_origine + y0 - y_palier       # (y_origine : la gare se bâtit hors du fil principal, position interdite)
	if palier and au_dessus > -0.02 and au_dessus < 0.15:
		bas_palier = au_dessus + ReliefBuilder.SOUS_PALIER + 0.12
	# hors palier aussi, le relief est souvent nivelé jusqu'à la gare (pièce de plain-pied, la sienne ou celle d'une gare
	# jumelée) : il passait à 1,5 cm du dessus, confondu avec lui sur 6 à 30 m² (banc_sols_gares : Zermatt, Poutran,
	# Vallon de l'Iseran). Même règle que sur un palier : là où le relief affiché est au niveau du dessus sur un quart
	# au moins de sa surface, le dessus passe 12 cm sous le plus bas de ce relief (0,40 m au plus).
	var bas_plat: float = bas_palier if palier else 0.05
	var n_tot: int = 0
	var n_pres: int = 0
	var r_min: float = INF
	var du_dessus: Dictionary = {}
	# (gare au niveau de son palier : tout le terrassement reste abaissé d'un bloc, comme mesuré le 26/12/2026 — relief
	# plat tout autour, ses talus ne sortent nulle part)
	var tout_abaisse: bool = palier and au_dessus > -0.02 and au_dessus < 0.15
	for k in range(0, tri.size(), 3):
		var ta: Vector3 = tri[k]
		var tb: Vector3 = tri[k + 1]
		var td: Vector3 = tri[k + 2]
		# (sommets du dessus et de la rampe : eux seuls sont abaissés, pas les talus — abaissé lui aussi, le dernier
		# point d'un talus au-dessus du sol repassait dessous et le talus recoupait le relief en biseau)
		if absf((tb - ta).cross(td - ta).normalized().y) > 0.99:
			for tv in [ta, tb, td]:
				du_dessus[tv] = true
		if absf(ta.y - tb.y) > 0.001 or absf(ta.y - td.y) > 0.001:
			continue
		if k > 0 and k % 60 == 0:
			await _pause("gare : terrassement, relief")
		var nd: int = clampi(int(ceil(maxf(ta.distance_to(tb), maxf(tb.distance_to(td), td.distance_to(ta))) / 3.0)), 1, 8)
		for i in range(nd + 1):
			for j in range(nd + 1 - i):
				var q: Vector3 = ta + (tb - ta) * (float(i) / nd) + (td - ta) * (float(j) / nd)
				var r: float = _sol(q.x, q.z) - (q.y - bas_plat)
				n_tot += 1
				if absf(r) < 0.10:
					n_pres += 1
				if r > -0.20 and r < 0.10:
					r_min = minf(r_min, r)
	if n_tot > 0 and n_pres * 4 >= n_tot:
		bas_plat = clampf(bas_plat - r_min + 0.12, bas_plat, 0.40)
	# socle bâti : flancs (faces peu inclinées vers le haut) dans son matériau, dessus enneigé
	var st_f: SurfaceTool = null
	if not socle.is_empty():
		st_f = SurfaceTool.new()
		st_f.begin(Mesh.PRIMITIVE_TRIANGLES)
	var c: Vector3 = Vector3.ZERO
	for p in tri:
		c += p
	c /= maxf(tri.size(), 1)
	for k in range(0, tri.size(), 3):
		# (pause tous les 1 500 triangles : 20 ms d'un bloc à l'Olympique, relevé du 07/11/2026)
		if k > 0 and k % 4500 == 0:
			await _pause("gare : terrassement, maillage")
		var a: Vector3 = tri[k]
		var b: Vector3 = tri[k + 1]
		var d: Vector3 = tri[k + 2]
		var n: Vector3 = (b - a).cross(d - a).normalized()
		var m: Vector3 = (a + b + d) / 3.0
		var ref: Vector3 = Vector3.UP + Vector3(m.x - c.x, 0, m.z - c.z).normalized() * 0.5
		if n.dot(ref) < 0.0:
			n = -n
		# Godot : face avant dans le sens HORAIRE vue de la normale — sinon la
		# face est vue de dos et sa normale retournée (talus noirs)
		var ordre: Array = [a, b, d] if (b - a).cross(d - a).dot(n) < 0.0 else [a, d, b]
		var s_t: SurfaceTool = st_f if st_f != null and n.y < 0.6 else st
		# dessus du terrassement 5 cm sous son niveau : là où le relief est nivelé jusqu'au quai (pièces de plain-pied),
		# les deux surfaces étaient confondues et se disputaient l'affichage (plaques grises au pied de l'Aiguille Percée)
		# (gare sur un palier : le relief aplani au niveau du quai est la seule surface, le dessus passe 12 cm dessous —
		# à 5 cm, les deux se recoupaient à plat au bord du palier, banc_sols_gares)
		# (le relief du palier est SOUS_PALIER sous le niveau de la table, la gare parfois quelques centimètres au-dessus :
		# le dessus reste 12 cm sous ce relief ; gare nettement plus haute que le palier : 12 cm sous elle, comme avant)
		var bas: float = bas_plat if s_t == st else 0.0
		for v in ordre:
			s_t.set_normal(n)
			s_t.add_vertex(v - Vector3(0, y0 + (bas if (tout_abaisse or du_dessus.has(v)) else 0.0), 0))
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.name = "Terrassement"
	var m2: StandardMaterial3D = (RemonteeKit.mat("neige_damee") as StandardMaterial3D).duplicate()
	m2.cull_mode = BaseMaterial3D.CULL_DISABLED
	await _pause("gare : terrassement, maillage")
	mi.mesh = MeshMerge.valider(st)
	mi.material_override = m2
	# PC : la neige du relief elle-même (photo, neige, pistes, ombrage, été / hiver) ; la neige damée, blanche et
	# éclairée, faisait de chaque quai une dalle d'un blanc net aux bords francs sur la neige gris bleuté du relief
	# (tour des gares du 16/11/2026 : Rogoney, Cema, Madeleine, Merles, Marmottes Express…)
	var m_rel: ShaderMaterial = _neige_du_relief()
	if m_rel != null:
		mi.material_override = m_rel
	if st_f != null:
		var mf: MeshInstance3D = MeshInstance3D.new()
		mf.name = "Socle"
		mf.mesh = MeshMerge.valider(st_f)
		var m3: StandardMaterial3D = (RemonteeKit.mat(String(socle[0])) as StandardMaterial3D).duplicate()
		m3.cull_mode = BaseMaterial3D.CULL_DISABLED
		mf.material_override = m3
		mi.set_meta("socle", mf)
	return mi


## Matériau du sol du relief pour le dessus des terrassements (PC) : celui des pièces fines, sans trou ; null sur le
## web ou hors du jeu (cuissons, bancs sans relief).
static var _trou_vide: ImageTexture = null


func _neige_du_relief() -> ShaderMaterial:
	if OS.has_feature("web") or relief_trous == null or not is_instance_valid(relief_trous):
		return null
	var mt: Variant = relief_trous.get("_mat_terrain")
	if mt == null or not (mt is ShaderMaterial):
		return null
	_caches_verrou.lock()
	var trou: ImageTexture = _trou_vide
	_caches_verrou.unlock()
	if trou == null:
		var img: Image = Image.create(1, 1, false, Image.FORMAT_L8)
		img.fill(Color.BLACK)
		var neuf: ImageTexture = ImageTexture.create_from_image(img)
		_caches_verrou.lock()
		if _trou_vide == null:
			_trou_vide = neuf
		trou = _trou_vide
		_caches_verrou.unlock()
	var m: ShaderMaterial = (mt as ShaderMaterial).duplicate()
	m.set_shader_parameter("piece", 1.0)
	m.set_shader_parameter("trous", trou)
	m.set_shader_parameter("emprise", Vector4(-1.0e6, -1.0e6, 1.0e6, 1.0e6))
	relief_trous.call("_hiver_mat", m, true)
	return m


# --- carénage de gare ------------------------------------------------------------

## Dessous du carénage au-dessus du câble (au-dessus de la poutre des pneus).
const Y_CAPOT: float = 1.25
const H_CAPOT: float = 2.9          # du dessous au faîte
const D_CAPOT: float = 1.35         # débord du carénage au-delà de la voie des véhicules


## Profil du carénage : [r, h] du bas extérieur au faîte (superellipse :
## flancs presque droits, toit bombé, comme une gélule).
func _profil_capot(Ro: float) -> Array:
	var out: Array = []
	var n: int = 14
	for i in range(n + 1):
		var a: float = PI * 0.5 * float(i) / n
		var c: float = pow(cos(a), 2.0 / 3.2)
		var sn: float = pow(sin(a), 2.0 / 3.2)
		out.append([Ro * c, H_CAPOT * sn])
	return out


static var _mats_capot: Dictionary = {}


func _mat_capot(nom: String) -> Material:
	_caches_verrou.lock()
	var deja: Material = _mats_capot.get(nom)
	_caches_verrou.unlock()
	if deja != null:
		return deja
	var m: StandardMaterial3D = (RemonteeKit.mat(nom) as StandardMaterial3D).duplicate()
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	# (deux fils l'ont fabriqué à la fois : le premier rangé sert à tous)
	_caches_verrou.lock()
	if not _mats_capot.has(nom):
		_mats_capot[nom] = m
	var res: Material = _mats_capot[nom]
	_caches_verrou.unlock()
	return res


## Les deux gares d'une intermédiaire (haut de Bollin, bas de Fresse ; tronçons d'une ligne continue) : un seul bâtiment.
## (lignes continues : carénages Poma aussi, demande du 11/12/2026 ; le style est celui du premier tronçon, style_gare)
func gare_continue(aval: bool) -> bool:
	if continu:
		return lien(aval) != null and style_gare() in ["doppelmayr_uni", "poma_classique", "poma_moderne", "garaventa"]
	return jumelee != null and style_gare() == "doppelmayr_uni" and jumelee.style_gare() == "doppelmayr_uni" and ((role == "bas" and not aval) or (role == "haut" and aval))


## Carénage BMF : coque blanche en gélule du nez de la gare jusqu'au-delà de
## la poulie, bout arrondi (en plan) vitré de grandes vitres sombres, flancs
## percés de hublots, nom de la ligne ; dessous plat avec la fente où
## passent les suspentes ; posé sur deux colonnes rondes, l'une sous la
## poulie (arbre vertical), l'autre au milieu du quai.
func _capot(g: Node3D, znez: float, zc: float, aval: bool) -> void:
	var sg: float = signf(zc - znez)
	var R: float = voie * 0.5
	var Ro: float = R + D_CAPOT
	var y0: float = H_CABLE_GARE + Y_CAPOT
	var z0: float = znez - sg * 0.6
	var prof: Array = _profil_capot(Ro)
	var st: Dictionary = {}
	var quad := func(mat: String, q: Array) -> void:
		if not st.has(mat):
			var s0: SurfaceTool = SurfaceTool.new()
			s0.begin(Mesh.PRIMITIVE_TRIANGLES)
			s0.set_smooth_group(0)
			st[mat] = s0
		var s1: SurfaceTool = st[mat]
		for v in [q[0], q[1], q[2], q[0], q[2], q[3]]:
			s1.add_vertex(v)
	var h_vitre0: float = 0.18
	var h_vitre1: float = H_CAPOT * 0.74
	# partie droite : la section balayée de z0 à zc, flancs blancs
	for sx in [-1.0, 1.0]:
		for i in range(prof.size() - 1):
			var a: Array = prof[i]
			var b: Array = prof[i + 1]
			quad.call("blanc_plaque", [Vector3(sx * a[0], y0 + a[1], z0), Vector3(sx * b[0], y0 + b[1], z0),
				Vector3(sx * b[0], y0 + b[1], zc), Vector3(sx * a[0], y0 + a[1], zc)])
	# bout arrondi : le profil tourne de 180° autour de l'axe de la poulie ;
	# grande verrière sombre sur la bande centrale
	var nphi: int = 28
	for k in range(nphi):
		var p0: float = PI * float(k) / nphi
		var p1: float = PI * float(k + 1) / nphi
		for i in range(prof.size() - 1):
			var a2: Array = prof[i]
			var b2: Array = prof[i + 1]
			var pt := func(r: float, h: float, phi: float) -> Vector3:
				return Vector3(r * cos(phi), y0 + h, zc + sg * r * sin(phi))
			var hm: float = (float(a2[1]) + float(b2[1])) * 0.5
			var mat: String = "vitre_teintee" if hm > h_vitre0 and hm < h_vitre1 and k > 1 and k < nphi - 2 else "blanc_plaque"
			quad.call(mat, [pt.call(a2[0], a2[1], p0), pt.call(b2[0], b2[1], p0), pt.call(b2[0], b2[1], p1), pt.call(a2[0], a2[1], p1)])
	# dessous : bord extérieur (au-delà de la fente des suspentes) et
	# plafond intérieur ; la fente suit la boucle des véhicules
	var r_in: float = R - 0.55
	var r_out: float = R + 0.60
	for sx in [-1.0, 1.0]:
		quad.call("blanc_plaque", [Vector3(sx * r_out, y0, z0), Vector3(sx * Ro, y0, z0), Vector3(sx * Ro, y0, zc), Vector3(sx * r_out, y0, zc)])
	quad.call("blanc_plaque", [Vector3(-r_in, y0, z0), Vector3(r_in, y0, z0), Vector3(r_in, y0, zc), Vector3(-r_in, y0, zc)])
	for k in range(nphi):
		var p0b: float = PI * float(k) / nphi
		var p1b: float = PI * float(k + 1) / nphi
		var c0: Vector3 = Vector3(cos(p0b), 0, sg * sin(p0b))
		var c1: Vector3 = Vector3(cos(p1b), 0, sg * sin(p1b))
		var o: Vector3 = Vector3(0, y0, zc)
		quad.call("blanc_plaque", [o + c0 * r_out, o + c0 * Ro, o + c1 * Ro, o + c1 * r_out])
		quad.call("blanc_plaque", [o, o + c0 * r_in, o + c1 * r_in, o])
	var mesh: ArrayMesh = ArrayMesh.new()
	for mat in st.keys():
		var s2: SurfaceTool = st[mat]
		s2.index()
		s2.generate_normals()
		MeshMerge.valider(s2, mesh)
		mesh.surface_set_material(mesh.get_surface_count() - 1, _mat_capot(mat))
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.name = "Capot"
	mi.mesh = mesh
	g.add_child(mi)
	# montants de la verrière, lisse basse et bandeau sous le toit
	var r_at := func(h: float) -> float:
		for i in range(prof.size() - 1):
			if h <= float(prof[i + 1][1]):
				var t: float = (h - float(prof[i][1])) / maxf(float(prof[i + 1][1]) - float(prof[i][1]), 0.001)
				return lerpf(float(prof[i][0]), float(prof[i + 1][0]), t)
		return 0.0
	for k in range(8):
		var phi: float = PI * (0.08 + 0.84 * float(k) / 7.0)
		var pts: PackedVector3Array = PackedVector3Array()
		for j in range(7):
			var h: float = lerpf(h_vitre0, h_vitre1, float(j) / 6.0)
			var r: float = r_at.call(h) + 0.02
			pts.append(Vector3(r * cos(phi), y0 + h, zc + sg * r * sin(phi)))
		RemonteeKit.tube(g, pts, 0.035, "blanc_plaque", 6)
	# hublots sombres et bandeau du nom le long des flancs
	var hh: float = 1.55
	var rh: float = r_at.call(hh)
	var lz: float = absf(zc - z0)
	var n_h: int = int(lz / 3.2)
	for sx in [-1.0, 1.0]:
		for k in range(n_h):
			var zh: float = z0 + sg * (2.0 + 3.2 * k)
			RemonteeKit.boite_en(g, Vector3(0.04, 0.42, 0.95), Vector3(sx * (rh + 0.005), y0 + hh, zh), "noir_mat")
		var rb: float = r_at.call(0.55)
		RemonteeKit.boite_en(g, Vector3(0.03, 0.30, lz * 0.55), Vector3(sx * (rb + 0.01), y0 + 0.55, (z0 + zc) * 0.5), "plaque_bleue")
		if nom_ligne == "":
			continue
		var lab: MeshInstance3D = RemonteeKit.texte_fige(g, nom_ligne.to_upper(), 96, 0.0028, Color(1, 1, 1))
		lab.position = Vector3(sx * (rb + 0.03), y0 + 0.55, (z0 + zc) * 0.5)
		lab.rotation.y = sx * PI * 0.5           # lisible de l'extérieur
	# bord de l'ouverture côté ligne : un cadre qui suit le profil
	var cadre: PackedVector3Array = PackedVector3Array()
	for i in range(prof.size()):
		cadre.append(Vector3(float(prof[i][0]), y0 + float(prof[i][1]), z0))
	for i in range(prof.size() - 2, -1, -1):
		cadre.append(Vector3(-float(prof[i][0]), y0 + float(prof[i][1]), z0))
	RemonteeKit.tube(g, cadre, 0.06, "blanc_plaque", 6)
	# colonnes rondes évasées en tête : sous la poulie, et au milieu du quai
	for zcol in [zc, (znez + zc) * 0.5 - sg * 1.0]:
		var hcol: float = (H_CABLE_GARE - 0.35) if zcol == zc else y0
		RemonteeKit.cylindre(g, 0.50, 0.50, hcol - 0.8, Transform3D(Basis.IDENTITY, Vector3(0, (hcol - 0.8) * 0.5, zcol)), "blanc_plaque", 24)
		RemonteeKit.cylindre(g, 0.50, 0.95, 0.8, Transform3D(Basis.IDENTITY, Vector3(0, hcol - 0.4, zcol)), "blanc_plaque", 24)


## Nom de la ligne sans le type (« TSD6 du Glacier (Glacier Express) » →
## « Glacier ») : celui des portiques et des carénages.
func nom_court() -> String:
	var re: RegEx = RegEx.create_from_string("^(TS|TC|TK|TPH)[A-Z0-9]*\\s+(de la |de l'|de l’|des |du |de )?")
	var t: String = re.sub(nom_ligne, "")
	var p: int = t.find(" (")
	if p > 0:
		t = t.substr(0, p)
	return t.strip_edges()


## Nom affiché au portique d'entrée (Bollin–Fresse jumelés : les deux).
func titre() -> String:
	if role == "bas" and jumelee != null:
		return "%s – %s" % [nom_court(), jumelee.nom_court()]
	return nom_court()


## Famille de carénage des gares, d'après le constructeur et l'année
## (photos des gares du domaine, reportages remontees-mecaniques.net).
## Gare du haut d'un télésiège fixe dessinée en retour à potence (GareCarenage._fixe_potence, photos du 15/12/2026,
## prises au sommet d'une ligne dont la motrice est en bas) : constructeurs alpins hors de ceux dont les gares fixes ont été dessinées sur leurs propres photos
## (Montaval, Skirail, GMM, Ingélo, Poma, Liftengineering : poutre noire et local de la motrice, inchangés), et sans
## modèle de gares imposé par la station.
func retour_en_potence() -> bool:
	if not famille.begins_with("siege_fixe") or String(reglage("modele_gares", "")) != "":
		return false
	var c: String = constructeur.to_lower()
	for k in ["montaval", "skirail", "gmm", "montaz", "ingelo", "ingélo", "poma", "liftengineering"]:
		if c.contains(k):
			return false
	return true


## TKD dessiné d'après les photos du 15/12/2026 (retour suspendu : TeleskiGare._retour_suspendu ; pylônes :
## PyloneRemontee._details_tkd_2026) : constructeurs hors de ceux dont les TKD ont été dessinés sur leurs propres
## photos (Montaval, Transcâble, Montaz-Mautino, Ingélo, Bühler : inchangés).
func tkd_dessin_2026() -> bool:
	if famille != "perche_debrayable":
		return false
	var c: String = constructeur.to_lower()
	for k in ["montaval", "transc", "montaz", "ingelo", "ingélo", "bühler"]:
		if c.contains(k):
			return false
	return true


func style_gare() -> String:
	# ligne continue : un seul appareil, le style du premier tronçon partout (les tronçons du haut n'ont souvent ni
	# constructeur ni année relevés : deux styles se faisaient face à l'intermédiaire de Saulire Express)
	var base: LigneRemontee = self
	while base.continu and base.jum_aval != null and base.jum_aval != self:
		base = base.jum_aval
	return GareCarenage.style_pour(base.constructeur, base.annee, famille)


## Gare du 3S de l'Olympique (photos des deux gares, reportage
## remontees-mecaniques.net) : grand bâtiment rectangulaire, soubassement et
## piliers d'angle en pierre, grandes verrières sur les côtés et au fond,
## toit sombre débordant, bandeau noir au nom de la ligne ; ouvert côté
## ligne au-dessus des cabines ; dedans, la charpente rouge qui porte les
## rails et les lanceurs autour de la poulie.
func _emprise_3s(aval: bool) -> Array:
	var L: float = longueur_h()
	var znez: float = 0.0 if aval else -L
	var sg: float = 1.0 if aval else -1.0
	var zc: float = znez + sg * l_gare
	var z_av: float = znez - sg * 1.0
	var z_ar: float = zc + sg * Machinerie3S.FOND_GARE
	var hx: float = voie * 0.5 + 3.4
	var hr: float = H_CABLE_GARE + 3.4
	return [hx, z_av, z_ar, hr, sg]


## Baie de porte des gares du 3S, dans les murs latéraux : [z0, z1].
func porte_3s(aval: bool) -> Array:
	var zc: float = l_gare if aval else -longueur_h() - l_gare
	var sg: float = 1.0 if aval else -1.0
	var zp: float = zc - sg * 3.0
	return [zp - sg * 1.5, zp + sg * 1.5]


func _gare_3s(g: Node3D, znez: float, zc: float, aval: bool) -> void:
	var e: Array = _emprise_3s(aval)
	var hx: float = e[0]
	var z_av: float = e[1]
	var z_ar: float = e[2]
	var hr: float = e[3]
	var sg: float = e[4]
	var zm: float = (z_av + z_ar) * 0.5
	var lz: float = absf(z_ar - z_av)
	# dalle de béton de la salle, sous les quais, autour de la fosse (sinon la neige du terrassement y entrait)
	# (en haut aussi pour une gare à l'allure propre : salle fermée de béton, la neige et ses traces de ski en
	# couvraient le sol — vues du 26/12/2026 ; la ligne d'origine garde sa salle ouverte sur la neige)
	if aval or String(reglage("style_gare", "")) != "":
		var fo: Array = Machinerie3S.new(self).fosse(aval)
		var z0_d: float = minf(z_av, z_ar)
		var z1_d: float = maxf(z_av, z_ar)
		var x0_f: float = float(fo[0])
		var x1_f: float = float(fo[1])
		var z0_f: float = clampf(float(fo[2]), z0_d, z1_d)
		var z1_f: float = clampf(float(fo[3]), z0_d, z1_d)
		for bd in [[-hx, x0_f, z0_d, z1_d], [x1_f, hx, z0_d, z1_d], [x0_f, x1_f, z0_d, z0_f], [x0_f, x1_f, z1_f, z1_d]]:
			if float(bd[1]) - float(bd[0]) > 0.01 and float(bd[3]) - float(bd[2]) > 0.01:
				RemonteeKit.boite_en(g, Vector3(float(bd[1]) - float(bd[0]), 0.06, float(bd[3]) - float(bd[2])),
					Vector3((float(bd[0]) + float(bd[1])) * 0.5, 0.0, (float(bd[2]) + float(bd[3])) * 0.5), "beton")
	# allure de la gare (réglage « style_gare ») : toit, parements et teintes dans Habillage3S
	var style: String = String(reglage("style_gare", ""))
	var m_h: Array = Habillage3S.matieres(style, aval)                    # piliers, soubassement, fronton ; parois pleines
	var m_p: String = m_h[0]
	var m_b: String = m_h[1]
	if style != "":
		Habillage3S.toit(self, g, style, aval, hx, hr, z_av, z_ar, sg)
	elif aval:
		for sx in [-1.0, 1.0]:
			RemonteeKit.boite_en(g, Vector3(0.14, 2.0, lz + 0.2), Vector3(sx * (hx + 0.07), hr - 1.0, zm), "bois_fonce")
		RemonteeKit.boite_en(g, Vector3(2.0 * hx, 2.0, 0.14), Vector3(0, hr - 1.0, z_av - sg * 0.07), "bois_fonce")
		var pente_t: float = deg_to_rad(28.0)
		var hp: float = (hx * 0.5 + 0.8) * tan(pente_t)
		for c in [-0.5, 0.5]:
			var xc: float = c * hx                       # faîtage de chaque chalet
			for side in [-1.0, 1.0]:
				var w: float = (hx * 0.5 + 0.9) / cos(pente_t)
				var ctr: Vector3 = Vector3(xc + side * (hx * 0.5 + 0.9) * 0.5, hr + hp * 0.5, zm)
				RemonteeKit.boite(g, Vector3(w, 0.22, lz + 1.8), Transform3D(Basis(Vector3.BACK, -side * pente_t), ctr), "toit_brun")
			for zg in [z_av - sg * 0.05, z_ar + sg * 0.05]:
				_pignon(g, xc - hx * 0.5, xc + hx * 0.5, hr, hp, zg, "bois_fonce")
	else:
		RemonteeKit.boite_en(g, Vector3(2.0 * hx + 1.6, 0.35, lz + 1.6), Vector3(0, hr + 0.175, zm), "peinture_anthracite")
		RemonteeKit.boite_en(g, Vector3(2.0 * hx + 1.7, 0.9, 0.12), Vector3(0, hr - 0.45, z_av - sg * 0.86), "cabine_noire")
		for sx in [-1.0, 1.0]:
			RemonteeKit.boite_en(g, Vector3(0.12, 0.9, lz + 1.7), Vector3(sx * (hx + 0.86), hr - 0.45, zm), "cabine_noire")
		# panneaux solaires en sheds sur le toit
		var nz: int = int(lz / 2.6)
		for k in range(nz):
			var zk: float = lerpf(z_av, z_ar, (k + 0.5) / nz)
			RemonteeKit.boite(g, Vector3(2.0 * hx - 1.0, 0.05, 1.9), Transform3D(Basis(Vector3.RIGHT, -sg * 0.45), Vector3(0, hr + 0.75, zk)), "panneau_solaire")
	if nom_ligne != "":
		var lab: MeshInstance3D = RemonteeKit.texte_fige(g, "Téléphérique de l'Olympique" if nom_ligne.find("Olympique") >= 0 \
				else nom_ligne, 140, 0.0045, Color(1, 1, 1))
		lab.position = Vector3(0, hr - 0.45, z_av - sg * 0.93)
		lab.rotation.y = 0.0 if sg < 0.0 else PI
	# piliers d'angle et trumeaux en pierre, soubassement en pierre,
	# verrières entre eux (côtés et fond) ; ouvert côté ligne
	var piliers: Array = []
	for sx in [-1.0, 1.0]:
		var n_p: int = int(ceil(lz / 7.0))
		for k in range(n_p + 1):
			piliers.append(Vector3(sx * hx, 0, lerpf(z_av, z_ar, float(k) / n_p)))
	for k in range(1, 4):
		piliers.append(Vector3(lerpf(-hx, hx, float(k) / 4.0), 0, z_ar))
	for p in piliers:
		RemonteeKit.boite_en(g, Vector3(1.1, hr, 1.1), p + Vector3(0, hr * 0.5, 0), m_p)
	# verrières le long de la salle d'embarquement ; derrière le demi-tour, la
	# salle de la tension (aval) ou des machines (amont), bardée, sans vitres
	var z_cl: float = zc + sg * (voie * 0.5 + 3.0)
	var lz_v: float = absf(z_cl - z_av)
	var zm_v: float = (z_av + z_cl) * 0.5
	var lz_m: float = absf(z_ar - z_cl)
	var zm_m: float = (z_cl + z_ar) * 0.5
	# portes : une baie de 3 m dans chaque mur latéral, au droit du
	# demi-tour où l'on embarque (retour d'utilisateur, 25/10/2026 : « entrées des
	# gares — on passe à travers les murs »)
	var zp: Array = porte_3s(aval)
	for sx in [-1.0, 1.0]:
		for seg in [[z_av, zp[0]], [zp[1], z_ar]]:
			var la: float = absf(float(seg[1]) - float(seg[0]))
			RemonteeKit.boite_en(g, Vector3(0.5, 1.0, la), Vector3(sx * hx, 0.5, (float(seg[0]) + float(seg[1])) * 0.5), m_p)
		for seg2 in [[z_av, zp[0]], [zp[1], z_cl]]:
			var lb: float = absf(float(seg2[1]) - float(seg2[0]))
			RemonteeKit.boite_en(g, Vector3(0.06, hr - 1.0, lb), Vector3(sx * hx, 1.0 + (hr - 1.0) * 0.5, (float(seg2[0]) + float(seg2[1])) * 0.5), "vitre_teintee")
		# baie : linteau, montants, seuil, panneau
		var zpm: float = (float(zp[0]) + float(zp[1])) * 0.5
		RemonteeKit.boite_en(g, Vector3(0.5, hr - 2.6, 3.2), Vector3(sx * hx, 2.6 + (hr - 2.6) * 0.5, zpm), m_p)
		for zz in zp:
			RemonteeKit.boite_en(g, Vector3(0.6, 2.6, 0.2), Vector3(sx * hx, 1.3, float(zz)), "noir_mat")
		var lab: MeshInstance3D = RemonteeKit.texte_fige(g, "ENTRÉE\nSORTIE", 40, 0.004, Color(0.55, 0.05, 0.08))
		lab.position = Vector3(sx * (hx + 0.27), 3.0, zpm)
		lab.rotation.y = sx * PI * 0.5
		var n_m: int = int(lz_v / 1.8)
		for k in range(n_m + 1):
			var zz: float = lerpf(z_av, z_cl, float(k) / n_m)
			RemonteeKit.boite_en(g, Vector3(0.10, hr - 1.0, 0.08), Vector3(sx * hx, 1.0 + (hr - 1.0) * 0.5, zz), "noir_mat")
		RemonteeKit.boite_en(g, Vector3(0.10, 0.10, lz_v), Vector3(sx * hx, 1.0 + (hr - 1.0) * 0.5, zm_v), "noir_mat")
		RemonteeKit.boite_en(g, Vector3(0.25, hr - 1.0, lz_m), Vector3(sx * hx, 1.0 + (hr - 1.0) * 0.5, zm_m), m_b)
	RemonteeKit.boite_en(g, Vector3(2.0 * hx, 1.0, 0.5), Vector3(0, 0.5, z_ar), m_p)
	RemonteeKit.boite_en(g, Vector3(2.0 * hx, hr - 1.0, 0.25), Vector3(0, 1.0 + (hr - 1.0) * 0.5, z_ar), m_b)
	# cloison entre la salle d'embarquement et la machinerie : deux trumeaux
	# de part et d'autre du passage des câbles, imposte au-dessus
	var rp3: float = rayon_poulie()
	for sx2 in [-1.0, 1.0]:
		var xa: float = rp3 + 1.3
		RemonteeKit.boite_en(g, Vector3(hx - xa, hr, 0.3), Vector3(sx2 * (xa + hx) * 0.5, hr * 0.5, z_cl), m_p)
	# (imposte au-dessus des grandes poulies bleues de renvoi, à cheval sur la cloison côté aval : elles tournaient
	# dans l'imposte — retour d'essai PC/PWA du 01/12/2026 : « les poulies bleues en bas du 3S tournent dans le
	# plafond » ; sommet des poulies à y_plafond − 1,05, imposte 0,25 m au-dessus)
	var y_imp: float = H_CABLE_GARE + 1.4
	if aval:
		y_imp = maxf(y_imp, hr - 0.2 - Machinerie3S.H_RENVOIS + 0.25)
	RemonteeKit.boite_en(g, Vector3(2.0 * (rp3 + 1.3), hr - y_imp, 0.3), Vector3(0, hr - (hr - y_imp) * 0.5, z_cl), m_p)
	# fronton côté ligne, au-dessus du passage des cabines
	var h_pass: float = H_CABLE_GARE + 1.6
	RemonteeKit.boite_en(g, Vector3(2.0 * hx, hr - h_pass, 0.5), Vector3(0, h_pass + (hr - h_pass) * 0.5, z_av), m_p)
	# gros pilier rond au centre du demi-tour, sous l'anneau rouge (vidéos :
	# anthracite en bas, blanc à bande grise en haut)
	var hpil: float = Y_CAPOT + H_CABLE_GARE + 0.2
	RemonteeKit.cylindre(g, 1.1, 1.1, hpil, Transform3D(Basis.IDENTITY, Vector3(0, hpil * 0.5, zc)), Habillage3S.pilier(style, aval), 32)
	if not aval and style == "":
		RemonteeKit.cylindre(g, 1.12, 1.12, 2.0, Transform3D(Basis.IDENTITY, Vector3(0, 1.0, zc)), "peinture_anthracite", 32)
	RemonteeKit.boite_en(g, Vector3(0.9, H_CABLE_GARE - 0.4, 0.9), Vector3(0, (H_CABLE_GARE - 0.4) * 0.5, (znez + zc) * 0.5), Habillage3S.charpente(style))
	# sabots de nez (vidéos de la ligne) : de chaque côté, un long caisson
	# gris sort du bâtiment en porte-à-faux sous les porteurs et suit leur
	# arrondi jusqu'à la ligne ; au bout, de grandes béquilles inclinées
	# posées au sol devant la gare, entretoisées entre les deux voies
	# (retour d'utilisateur, 25/10/2026 : « faut faire les supports métalliques
	# qui permettent l'arrondi du câble à l'entrée des gares »)
	# Deux JOUES par voie, une sous chaque porteur (gorge sur le dessus, au ras du câble), et le tracteur dans la
	# fente entre elles, sur ses galets (retour d'utilisateur du 28/11/2026 : « le câble du 3S a tendance à rentrer
	# à l'intérieur des supports qui sont en sortie des gares » — le caisson plein de 0,9 m, centré sur la voie,
	# englobait le tracteur, 0,42 m sous les porteurs ; même dessin qu'aux gares du Fornet le 12/11)
	var L3: float = longueur_h()
	var d_bout: float = NEZ_3S + 1.0
	var ext: Array = []
	var e_p: float = VehiculeRemontee.E_PORTEURS_3S * 0.5
	# (joues amincies par le bas, le dessus et sa gorge inchangés — retour d'essai PC/PWA du 01/12/2026 : « le support
	# des câbles du 3S est trop épais, réduis son épaisseur par le bas mais garde le haut qui est bien dessiné » ;
	# 0,8 m avant ; les galets du tracteur pendent dessous dans des chapes)
	var h_j: float = 0.45
	for sx3 in [-1.0, 1.0]:
		var xb: float = sx3 * voie * 0.5
		var montee3: bool = sx3 == signf(_x_brin(true))
		var pts: Array = []
		for k3 in range(15):
			var dd: float = lerpf(-6.0, d_bout, float(k3) / 14.0)      # depuis le nez, vers la ligne
			var dl: float = dd if aval else L3 - dd
			var yc: float = y_cable(clampf(dl, 0.0, L3), montee3) if dd > 0.0 else terrain(0.0 if aval else L3) + H_CABLE_GARE
			pts.append(Vector3(xb, yc - g.position.y - 0.55, -dl))
		for k4 in range(pts.size() - 1):
			var pa: Vector3 = pts[k4] + Vector3(0, 0.55, 0)          # axe des porteurs
			var pb: Vector3 = pts[k4 + 1] + Vector3(0, 0.55, 0)
			for side in [-1.0, 1.0]:
				var oj: Vector3 = Vector3(side * e_p, -0.03 - h_j * 0.5, 0)
				RemonteeKit.poutre(g, pa + oj, pb + oj, 0.24, h_j, "peinture_gris")
				var og: Vector3 = Vector3(side * e_p, -0.04, 0)
				RemonteeKit.poutre(g, pa + og, pb + og, 0.11, 0.03, "acier_noir")    # gorge garnie
			# galets du tracteur dans la fente, axe d'une joue à l'autre ; entretoise dessous
			if k4 % 2 == 0:
				var pm: Vector3 = (pa + pb) * 0.5
				var yg: float = pm.y + VehiculeRemontee.Y_TRACTEUR_3S - diametre_cable * 0.0005 - 0.15
				RemonteeKit.galet(g, Vector3(xb, yg, pm.z), 0.15)
				RemonteeKit.cylindre(g, 0.02, 0.02, 2.0 * e_p, Transform3D(Basis(Vector3.FORWARD, PI * 0.5), Vector3(xb, yg, pm.z)), "acier_noir", 8)
				var y_bas_j: float = pm.y - 0.03 - h_j
				if yg - 0.05 < y_bas_j:
					# chapes : sous chaque joue, une plaque descend jusqu'à l'axe du galet
					for side2 in [-1.0, 1.0]:
						var hc: float = y_bas_j - (yg - 0.06)
						RemonteeKit.boite_en(g, Vector3(0.04, hc, 0.26), Vector3(xb + side2 * e_p, y_bas_j - hc * 0.5, pm.z), "peinture_gris")
				else:
					RemonteeKit.boite_en(g, Vector3(2.0 * e_p + 0.24, 0.10, 0.20), Vector3(xb, y_bas_j + 0.05, pm.z), "peinture_gris")
		ext.append(pts[pts.size() - 1])
		# béquilles depuis le sol ENTRE les deux voies (retour d'utilisateur,
		# 27/10/2026 : posées de part et d'autre de chaque voie, on les
		# traversait en cabine et à pied), au bout et au milieu du porte-à-faux :
		# un pied côté intérieur, incliné vers le caisson
		for p4 in [pts[pts.size() - 1], pts[pts.size() - 4]]:
			var zp4: float = (p4 as Vector3).z + sg * 3.0
			# poteau droit hors du gabarit des cabines (2 m de l'axe de la voie),
			# bras horizontal sous le caisson
			var xs: float = xb - sx3 * minf(voie * 0.5 - 0.6, 2.0)
			var ys4: float = _sol(xs, zp4) - g.position.y
			var y_bras: float = (p4 as Vector3).y + 0.55 - 0.03 - h_j - 0.14
			RemonteeKit.poutre(g, Vector3(xs, ys4, zp4), Vector3(xs, y_bras, zp4), 0.32, 0.32, "galva_pylone")
			RemonteeKit.poutre(g, Vector3(xs, y_bras, zp4), Vector3(xb, y_bras, zp4), 0.28, 0.28, "galva_pylone")
			RemonteeKit.boite_en(g, Vector3(0.9, 0.5, 0.9), Vector3(xs, ys4 - 0.1, zp4), "beton")
	# entretoise entre les deux voies, au bout
	var y_ent: float = 0.55 - 0.03 - h_j - 0.25
	RemonteeKit.poutre(g, (ext[0] as Vector3) + Vector3(0, y_ent, 0), (ext[1] as Vector3) + Vector3(0, y_ent, 0), 0.35, 0.5, "galva_pylone")


## Pignon triangulaire (x0..x1 à la base y, sommet + h au milieu), plan z.
func _pignon(g: Node3D, x0: float, x1: float, y: float, h: float, z: float, m: String) -> void:
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var a: Vector3 = Vector3(x0, y, z)
	var b: Vector3 = Vector3(x1, y, z)
	var c: Vector3 = Vector3((x0 + x1) * 0.5, y + h, z)
	for tri in [[a, b, c, Vector3.BACK], [a, c, b, Vector3.FORWARD]]:
		for k in range(3):
			st.set_normal(tri[3])
			st.add_vertex(tri[k])
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.mesh = MeshMerge.valider(st)
	mi.material_override = RemonteeKit.mat(m)
	g.add_child(mi)


## Fosses de l'Olympique (contrepoids, motrice) : le relief y est percé tant
## que la ligne est construite (posé par RemonteesDomaine).
var relief_trous: ReliefBuilder = null


func _percer_fosses() -> void:
	if relief_trous == null or not tricable():
		return
	var m: Machinerie3S = Machinerie3S.new(self)
	for aval in [true, false]:
		var f: Array = m.fosse(aval)
		var bb: Rect2 = Rect2()
		var prem: bool = true
		for x in [f[0], f[1]]:
			for z in [f[2], f[3]]:
				var w: Vector3 = global_transform * Vector3(float(x), 0.0, float(z))
				if prem:
					bb = Rect2(w.x, w.z, 0.0, 0.0)
					prem = false
				else:
					bb = bb.expand(Vector2(w.x, w.z))
		relief_trous.percer("%s_%s" % [name, "aval" if aval else "amont"], bb)


func _reboucher_fosses() -> void:
	if relief_trous == null or not tricable():
		return
	for k in ["aval", "amont"]:
		relief_trous.reboucher("%s_%s" % [name, k])


## Charpente rouge du 3S : poutres-caissons autour de la boucle (elles
## portent les rails et les lanceurs), poteaux jusqu'au toit — après la
## boucle, qu'elles suivent.
func _charpente_3s(aval: bool) -> void:
	var g: Node3D = Node3D.new()
	g.name = "Charpente" + ("Aval" if aval else "Amont")
	g.position = Vector3(0, terrain(0.0 if aval else longueur_h()), 0)
	_enfant(g)
	var hr: float = _emprise_3s(aval)[3]
	var rouge: String = Habillage3S.charpente(String(reglage("style_gare", "")))
	for dx in [-1.1, 1.1]:
		var pts: PackedVector3Array = PackedVector3Array()
		var s0: float = s_gare(aval, -1.0)
		var l: float = longueur_zone(aval)
		var x: float = 0.0
		while x <= l + 2.0:
			var s1: float = s0 + x
			var p: Vector3 = _point_cable(s1)[0]
			var o: Vector3 = _dehors(s1)
			pts.append(p + o * dx + Vector3(0, Y_CAPOT + 0.15 - terrain(0.0 if aval else longueur_h()), 0))
			x += 1.0
		for k in range(pts.size() - 1):
			RemonteeKit.poutre(g, pts[k], pts[k + 1], 0.35, 0.55, rouge)
		var k2: int = 0
		while k2 < pts.size():
			RemonteeKit.poutre(g, pts[k2], Vector3(pts[k2].x, hr, pts[k2].z), 0.22, 0.22, rouge)
			k2 += 6
	MeshMerge.merge(g, [], "Charpente")


## Cabine du conducteur en pierre (photos des deux gares) : à côté du quai
## d'embarquement, côté extérieur, toit à deux pans en bardeaux sombres.
func _cabine_conducteur(g: Node3D, _znez: float, dz: float, aval: bool) -> void:
	var c: Vector3 = _pos_cabine_conducteur(aval)
	c.y = 0.0
	if not aval and Abords.hors_tignes() and (GareTsfRenvoi.ici(self, aval) or GareTsd.ancienne(self)):
		# portique de sortie, au-delà de la cabane (hors du quai et du chemin des sièges)
		var sxc: float = signf(_x_brin(aval))
		var op: Vector3 = c + Vector3(sxc * 2.9, 0, 0)
		Abords.portique_sortie(g, op, op + Vector3(sxc * 0.2, 0, -signf(dz) * 2.8), -sxc)
	if GareTsfRenvoi.ici(self, aval):
		GareTsfRenvoi.cabanon(g, c, signf(_x_brin(aval)), signf(dz))
	elif not aval and GareTsd.ancienne(self):
		Cabanes.motrice(self, g, c, signf(_x_brin(aval)), signf(dz))
	elif aval and GareTsd.ancienne(self):
		Cabanes.local_blanc(self, g, c, signf(_x_brin(aval)), signf(dz))
	elif chalet_moderne():
		_chalet_moderne(g, c, signf(_x_brin(aval)), signf(dz))
	else:
		_chalet(g, c, signf(_x_brin(aval)), signf(dz))
		if aval and Cabanes.hors_tignes():       # tableau « ouvert / fermé » sur le pignon tourné vers la file
			Cabanes.tableau(self, g, c + Vector3(0, 1.75, signf(dz) * 1.84), 0.0 if dz > 0.0 else PI)


## Installation récente (année connue, 2005 ou après) : chalet d'opérateur contemporain, aux deux gares des télésièges
## et des télécabines ; sinon le petit chalet à deux pans (télésièges) ou le grand chalet de gare (télécabines). Année
## inconnue : l'ancien.
const ANNEE_CHALET_MODERNE: int = 2005
const CHALET_MODERNE: Vector3 = Vector3(3.2, 2.75, 5.4)       # profondeur, hauteur des murs, longueur (m)


func chalet_moderne() -> bool:
	return annee >= ANNEE_CHALET_MODERNE


## Chalet d'opérateur contemporain, d'après photo d'utilisateur (23/12/2026, « joli chalet de remontée mécanique ») :
## bardage de mélèze clair à lames verticales, toit plat débordant à rive anthracite qui se retourne en arrondi sur un
## pignon et descend jusqu'au sol, auvent à chevrons apparents de l'autre côté (porte dessous), bandeau vitré d'angle
## vers le quai (intérieur éclairé : « vitre_chalet »), corbeaux de bois sous la rive, projecteur, totem noir au nom
## de la remontée, neige sur le toit. Vitre du côté opposé à xb ; auvent vers la poulie (sg), totem vers l'arrivée.
func _chalet_moderne(g: Node3D, c: Vector3, xb: float, sg: float) -> void:
	const LX: float = CHALET_MODERNE.x
	const H: float = CHALET_MODERNE.y
	const LZ: float = CHALET_MODERNE.z
	const DEB: float = 0.30          # débord de la rive, devant et derrière
	const AUV: float = 1.5           # auvent
	const E_TOIT: float = 0.24
	const R: float = 0.45            # rayon intérieur du retour arrondi
	const E_PEAU: float = 0.14
	var gris: String = "peinture_anthracite"
	var f: float = -xb
	c += Vector3(xb * 0.1, 0, 0)
	var lt: float = LX + 2.0 * DEB
	RemonteeKit.boite_en(g, Vector3(LX + 0.04, 0.12, LZ + 0.04), c + Vector3(0, 0.06, 0), gris)
	RemonteeKit.boite_en(g, Vector3(LX, H - 0.12, LZ), c + Vector3(0, 0.12 + (H - 0.12) * 0.5, 0), "bardage_clair")
	# toit plat, de l'arrondi au bout de l'auvent ; sous-face et chevrons de l'auvent en bois
	var z0: float = -sg * (LZ * 0.5 - R)
	var z1: float = sg * (LZ * 0.5 + AUV)
	RemonteeKit.boite_en(g, Vector3(lt, E_TOIT, absf(z1 - z0)), c + Vector3(0, H + E_TOIT * 0.5, (z0 + z1) * 0.5), gris)
	RemonteeKit.boite_en(g, Vector3(lt - 0.10, 0.04, AUV - 0.05), c + Vector3(0, H - 0.02, sg * (LZ * 0.5 + AUV * 0.5)), "bardage_clair")
	for i in range(7):
		var xc: float = -lt * 0.5 + 0.12 + (lt - 0.24) * i / 6.0
		RemonteeKit.boite_en(g, Vector3(0.08, 0.16, AUV - 0.10 - 0.05 * absf(i - 3.0)), c + Vector3(xc, H - 0.12, sg * (LZ * 0.5 + AUV * 0.5 - 0.03 * absf(i - 3.0))), "bois_meleze")
	# retour arrondi de la rive sur le pignon côté arrivée, puis peau jusqu'au sol
	var ro: float = R + E_PEAU
	var yc: float = H + E_TOIT - ro
	const N_ARC: int = 6
	for i in range(N_ARC):
		var a: float = (i + 0.5) * PI * 0.5 / N_ARC
		var p: Vector3 = c + Vector3(0, yc + cos(a) * (ro - E_PEAU * 0.5), z0 - sg * sin(a) * (ro - E_PEAU * 0.5))
		RemonteeKit.boite(g, Vector3(lt, E_PEAU, ro * PI * 0.5 / N_ARC * 1.06), Transform3D(Basis(Vector3.RIGHT, -sg * a), p), gris)
	RemonteeKit.boite_en(g, Vector3(lt, yc, E_PEAU), c + Vector3(0, yc * 0.5, z0 - sg * (ro - E_PEAU * 0.5)), gris)
	# neige sur le toit
	RemonteeKit.coussin(g, Vector3(lt - 0.06, 0.34, absf(z1 - z0) + 0.30), Transform3D(Basis.IDENTITY, c + Vector3(0, H + E_TOIT + 0.16, (z0 + z1) * 0.5 - sg * 0.12)), "neige_damee", 0.15)
	# corbeaux de bois sous la rive, côté quai
	for i in range(4):
		RemonteeKit.boite_en(g, Vector3(0.20, 0.24, 0.14), c + Vector3(f * (LX * 0.5 + 0.10), H - 0.12, -sg * (LZ * 0.5 - 0.9) + sg * i * 1.15), "bois_meleze")
	# bandeau vitré d'angle : façade côté quai, retour sur le pignon de l'auvent
	const Y_V: float = 1.55
	const H_V: float = 1.15
	const L_V: float = 3.5
	const L_RET: float = 1.1
	var zv: float = sg * (LZ * 0.5 - L_V * 0.5)
	var xf_: float = f * LX * 0.5
	RemonteeKit.boite_en(g, Vector3(0.06, H_V + 0.14, L_V + 0.06), c + Vector3(xf_ + f * 0.02, Y_V, zv + sg * 0.03), gris)
	RemonteeKit.boite_en(g, Vector3(0.03, H_V, L_V - 0.08), c + Vector3(xf_ + f * 0.045, Y_V, zv), "vitre_chalet")
	for k in [-0.5, 0.5, 1.5]:
		RemonteeKit.boite_en(g, Vector3(0.05, H_V, 0.07), c + Vector3(xf_ + f * 0.055, Y_V, zv + sg * (k - 0.5) * (L_V / 3.0) + sg * L_V / 6.0), gris)
	RemonteeKit.boite_en(g, Vector3(0.12, 0.05, L_V + 0.16), c + Vector3(xf_ + f * 0.05, Y_V - H_V * 0.5 - 0.09, zv), "bois_meleze")
	var zp: float = sg * LZ * 0.5
	RemonteeKit.boite_en(g, Vector3(L_RET + 0.06, H_V + 0.14, 0.06), c + Vector3(xf_ - f * L_RET * 0.5 + f * 0.03, Y_V, zp + sg * 0.02), gris)
	RemonteeKit.boite_en(g, Vector3(L_RET - 0.08, H_V, 0.03), c + Vector3(xf_ - f * L_RET * 0.5, Y_V, zp + sg * 0.045), "vitre_chalet")
	RemonteeKit.boite_en(g, Vector3(0.09, H_V + 0.14, 0.09), c + Vector3(xf_ + f * 0.03, Y_V, zp + sg * 0.03), gris)
	# porte sous l'auvent
	RemonteeKit.boite_en(g, Vector3(1.02, 2.12, 0.04), c + Vector3(-f * 0.75, 0.12 + 1.06, zp + sg * 0.02), gris)
	RemonteeKit.boite_en(g, Vector3(0.88, 2.02, 0.05), c + Vector3(-f * 0.75, 0.12 + 1.03, zp + sg * 0.03), "bois_meleze")
	RemonteeKit.boite_en(g, Vector3(0.03, 0.03, 0.12), c + Vector3(-f * 0.42, 1.15, zp + sg * 0.09), "acier")
	# projecteur au-dessus du bandeau vitré
	RemonteeKit.boite_en(g, Vector3(0.07, 0.16, 0.22), c + Vector3(xf_ + f * 0.06, Y_V + H_V * 0.5 + 0.22, zv - sg * 0.6), gris)
	# totem noir au nom de la remontée, contre la façade, vers l'arrivée
	const H_TOT: float = 2.3
	const L_TOT: float = 0.82
	var pt: Vector3 = c + Vector3(xf_ + f * 0.10, 0.25 + H_TOT * 0.5, -sg * (LZ * 0.5 - 0.75))
	RemonteeKit.boite_en(g, Vector3(0.07, H_TOT, L_TOT), pt, "noir_mat")
	RemonteeKit.boite_en(g, Vector3(0.02, 0.10, 0.20), pt + Vector3(f * 0.036, 0.42, sg * 0.13), "vert_sol_machine")
	RemonteeKit.boite_en(g, Vector3(0.02, 0.10, 0.20), pt + Vector3(f * 0.036, 0.42, -sg * 0.13), "rouge_val")
	var mots: PackedStringArray = nom_ligne.to_upper().split(" ", false)
	var lignes_t: Array = []
	var cour: String = ""
	for mot in mots:
		if cour != "" and (cour + " " + mot).length() > 12:
			lignes_t.append(cour)
			cour = mot
		else:
			cour = mot if cour == "" else cour + " " + mot
	if cour != "":
		lignes_t.append(cour)
	lignes_t = lignes_t.slice(0, 3)
	var plus_long: int = 1
	for t in lignes_t:
		plus_long = maxi(plus_long, String(t).length())
	var px: float = minf(0.0020, (L_TOT - 0.12) / (plus_long * 64.0 * 0.62))
	for i in range(lignes_t.size()):
		var tx: MeshInstance3D = RemonteeKit.texte_fige(g, String(lignes_t[i]), 64, px, Color(0.95, 0.95, 0.95), HORIZONTAL_ALIGNMENT_CENTER, true)
		tx.transform = Transform3D(Basis(Vector3.UP, f * PI * 0.5), pt + Vector3(f * 0.04, 0.78 - i * px * 64.0 * 1.25, 0))


## Chalet du conducteur (gares) ou du perchman (sommet d'un télésiège de crête) : vitre du côté opposé à xb.
func _chalet(g: Node3D, c: Vector3, xb: float, sg: float) -> void:
	# petit chalet de bois (retour d'utilisateur, 04/11/2026) : soubassement de pierre, bardage, toit à deux pans
	const LX: float = 3.0
	const LZ: float = 3.6
	const H_MUR: float = 2.5
	const PENTE: float = 0.48
	var h_toit: float = LX * 0.5 * tan(PENTE)
	RemonteeKit.boite_en(g, Vector3(LX + 0.06, 0.5, LZ + 0.06), c + Vector3(0, 0.25, 0), "pierre")
	RemonteeKit.boite_en(g, Vector3(LX, H_MUR - 0.5, LZ), c + Vector3(0, 0.5 + (H_MUR - 0.5) * 0.5, 0), "bois_meleze")
	# lames du bardage
	for yl in [0.95, 1.4, 1.85, 2.3]:
		for sx in [-1.0, 1.0]:
			RemonteeKit.boite_en(g, Vector3(0.02, 0.03, LZ), c + Vector3(sx * (LX * 0.5 + 0.01), yl, 0), "bois_fonce")
			RemonteeKit.boite_en(g, Vector3(LX, 0.03, 0.02), c + Vector3(0, yl, sx * (LZ * 0.5 + 0.01)), "bois_fonce")
	# pignons
	for sz in [-1.0, 1.0]:
		for j in range(4):
			var yp: float = H_MUR + (j + 0.5) * h_toit / 4.0
			var demi_p: float = (H_MUR + h_toit - yp) / tan(PENTE)
			RemonteeKit.boite_en(g, Vector3(demi_p * 2.0, h_toit / 4.0 + 0.01, 0.10), c + Vector3(0, yp, sz * (LZ * 0.5 - 0.05)), "bois_meleze")
	# deux pans qui descendent du faîtage, avec débord
	for sx in [-1.0, 1.0]:
		var lp: float = (LX * 0.5 + 0.35) / cos(PENTE)
		var xm: float = sx * (LX * 0.5 + 0.35) * 0.5
		var pan: Transform3D = Transform3D(Basis(Vector3.BACK, -sx * PENTE), c + Vector3(xm, H_MUR + h_toit - absf(xm) * tan(PENTE) + 0.06, 0))
		RemonteeKit.boite(g, Vector3(lp, 0.10, LZ + 0.5), pan, "toit_brun")
	# grande vitre côté quai, porte côté aval
	RemonteeKit.boite_en(g, Vector3(0.05, 1.0, 2.2), c + Vector3(-xb * 1.52, 1.45, 0), "vitre_teintee")
	RemonteeKit.boite_en(g, Vector3(0.9, 2.0, 0.05), c + Vector3(0, 1.0, sg * -1.82), "bois_fonce")


## Le point `p` (monde), posé sur le relief, est-il sous le terrassement d'une des deux gares (dessus du quai, puis
## talus tant qu'il est plus haut que `p`), à `marge` m près ? Téléskis : jamais (pas de terrassement). Mêmes cotes que
## _terrassement, sans le calculer (la ligne voisine n'est souvent pas encore construite). Sert à la dépose « Aller
## à » : la gare aval du TCD de Checrouit, avancée de 11 m sur son axe (gares calées sur leur bâtiment, 17/12/2026),
## déposait le skieur sous le quai de la gare voisine de Maison Vieille, la tête dans sa dalle.
func sous_terrassement(p: Vector3, marge: float = 1.0) -> bool:
	if teleski():
		return false
	var q: Vector3 = global_transform.affine_inverse() * p
	var L: float = longueur_h()
	for aval in [true, false]:
		var y0: float = terrain(0.0 if aval else L)
		if q.y > y0 + 0.5 or q.y < y0 - 30.0:
			continue
		var talus: float = PENTE_TALUS * (y0 - q.y) + marge
		var znez: float = 0.0 if aval else -L
		var dz: float = z_poulie(aval) - znez
		var sgr: float = signf(dz)
		var long_g: float = absf(dz) + voie * 0.5 + 8.5
		var zm: float = (z_poulie(aval) + znez) * 0.5 + sgr * 4.0
		if tricable():
			var plus: float = Machinerie3S.FOND_GARE - (voie * 0.5 + 3.0)
			long_g += plus
			zm += sgr * plus * 0.5
		long_g += float(rampes[0 if aval else 1]) if rampes.size() == 2 else 0.0
		var za: float = zm - sgr * long_g * 0.5
		var zb: float = za + sgr * long_g
		var bq: Array = _bords_quai(aval)
		if q.x > -float(bq[0]) - talus and q.x < float(bq[1]) + talus \
				and q.z > minf(za, zb) - talus and q.z < maxf(za, zb) + talus:
			return true
	return false


func _pos_cabine_conducteur(aval: bool) -> Vector3:
	var L: float = longueur_h()
	var znez: float = 0.0 if aval else -L
	var sg: float = 1.0 if aval else -1.0
	var xb: float = signf(_x_brin(aval))
	# télécabine : à 4,5 m du capot, comme son ancien bâtiment de gare (le quai reste libre le long des cabines)
	var ecart: float = 4.5 + CHALET_MODERNE.x * 0.5 if famille.begins_with("cabine") and style_gare() != "bmf" else 1.8
	return Vector3(xb * (voie * 0.5 + D_CAPOT + ecart + elargissement(aval)), terrain(0.0 if aval else L), znez + sg * (minf(L_FREIN, l_gare * 0.4) + 3.0))


## Collisions fixes : pylônes (massif, fût, traverse) et gares (dalle,
## poteaux, bâti de poulie) ; les véhicules portent la leur.
var avec_collisions: bool = false
## Numéros d'exploitation décroissants depuis la gare aval (Leissières : P14 au départ).
var numeros_inverses: bool = false


func numero_pylone(i: int) -> int:
	return pylones.size() - i if numeros_inverses else i + 1


func _collisions_fixes() -> void:
	var corps: StaticBody3D = StaticBody3D.new()
	corps.name = "CollisionsLigne"
	corps.collision_layer = CollisionsJeu.COUCHE_DECOR
	corps.collision_mask = 0
	_enfant(corps)
	var boite := func(taille: Vector3, centre: Vector3) -> void:
		var cs: CollisionShape3D = CollisionShape3D.new()
		var b: BoxShape3D = BoxShape3D.new()
		b.size = taille
		cs.shape = b
		cs.position = centre
		corps.add_child(cs)
	if teleski():
		# fûts des potences, là où elles sont (virage : à côté de l'axe)
		for q in _pyl:
			var py: PyloneRemontee = q[0]
			if py.style != "teleski" or py.hauteur < 0.1:
				continue          # (hauteur nulle ou négative : rien à heurter)
			var cs1: CollisionShape3D = CollisionShape3D.new()
			var cy1: CylinderShape3D = CylinderShape3D.new()
			cy1.radius = 0.22
			cy1.height = py.hauteur
			cs1.shape = cy1
			cs1.position = py.position + Vector3(py.x_fut, py.hauteur * 0.5, 0)
			corps.add_child(cs1)
	for i in range(0 if teleski() else pylones.size()):
		var d: float = float(pylones[i]["d"])
		# (au sol affiché, comme le fût dessiné : sur le profil de la ligne, le massif du P7 de Brévières, au bord du
		# remblai du palier des Boisses, flottait 4 m au-dessus du sol — banc des garde-fous, 25/11/2026)
		var t: float = minf(terrain(d), _sol(0.0, -d))
		var h: float = _tetes[i] - t - (PyloneRemontee.DESSUS_TRAVERSE_COMPRESSION if _compression(pylones[i]) else _dessus_traverse())
		if tricable():
			h = _tetes[i] - t - 3.0
			boite.call(Vector3(clampf(h * 0.22, 4.0, 12.0), h, clampf(h * 0.22, 4.0, 12.0) * 0.6), Vector3(0, t + h * 0.5, -d))
			continue
		var e_c: float = 4.0
		var incl: float = 0.0 if pylones[i].get("croisement", false) else PyloneRemontee.inclinaison_pour(atan2(y_cable(d + e_c) - y_cable(d - e_c), 2.0 * e_c))
		var pd: Vector3 = _pied_pylone(d, t, h, incl)
		if pd == Vector3.ZERO:
			incl = 0.0
		var haut_c: Vector3 = Vector3(0, t + h, -d)
		var bas_c: Vector3 = Vector3(0, t, -d) + pd
		var base_c: Basis = Basis(Vector3.RIGHT, incl)
		var cs_m: CollisionShape3D = CollisionShape3D.new()
		var bm: BoxShape3D = BoxShape3D.new()
		bm.size = Vector3(2.4, 1.95, 2.4)      # aussi profond que le béton affiché
		cs_m.shape = bm
		cs_m.transform = Transform3D(base_c, bas_c + base_c * Vector3(0, -0.775, 0))
		corps.add_child(cs_m)
		var cs2: CollisionShape3D = CollisionShape3D.new()
		var cy: CylinderShape3D = CylinderShape3D.new()
		cy.radius = 0.45 + h * 0.003
		cy.height = bas_c.distance_to(haut_c)
		cs2.shape = cy
		cs2.position = (bas_c + haut_c) * 0.5
		cs2.basis = base_c
		corps.add_child(cs2)
		boite.call(Vector3(voie - 2.0 * PyloneRemontee.RETRAIT_TRAVERSE + 0.06, 0.55, 0.5), Vector3(0, t + h - 0.275, -d))
	var L: float = longueur_h()
	for aval in [true, false]:
		var y0: float = terrain(0.0 if aval else L)
		var zc: float = z_poulie(aval)
		var znez: float = 0.0 if aval else -L
		var dz: float = zc - znez
		var zm: float = (zc + znez) * 0.5 + signf(dz) * 4.0
		var long_g: float = absf(dz) + voie * 0.5 + 3.5 + 5.0      # + aire d'attente derrière la poulie
		if teleski():
			for e in TeleskiGare.new(self).collisions(aval):
				boite.call(e[0], e[1])
			continue
		var tal: CollisionShape3D = CollisionShape3D.new()
		var cc: ConcavePolygonShape3D = ConcavePolygonShape3D.new()
		# (calculé à la construction de la gare, qui le garde)
		cc.set_faces(_terrassements.get(aval, PackedVector3Array()))
		cc.backface_collision = true
		tal.shape = cc
		corps.add_child(tal)
		if tricable():
			var qs: CollisionShape3D = CollisionShape3D.new()
			var cq: ConcavePolygonShape3D = ConcavePolygonShape3D.new()
			cq.set_faces(Machinerie3S.new(self).quais(aval))
			cq.backface_collision = true
			qs.shape = cq
			corps.add_child(qs)
			var f3: Array = Machinerie3S.new(self).fosse(aval)
			var lx3: float = float(f3[1]) - float(f3[0])
			var lz3: float = float(f3[3]) - float(f3[2])
			var cz3: float = (float(f3[2]) + float(f3[3])) * 0.5
			for s3 in [-1.0, 1.0]:
				boite.call(Vector3(0.1, 1.1, lz3), Vector3(s3 * lx3 * 0.5, y0 + 0.55, cz3))
				boite.call(Vector3(lx3, 1.1, 0.1), Vector3(0, y0 + 0.55, cz3 + s3 * lz3 * 0.5))
			# murs latéraux (sauf la baie de porte), fond, cloison de la machinerie
			var e3: Array = _emprise_3s(aval)
			var hx3: float = e3[0]
			var hr3: float = e3[3]
			var zp3: Array = porte_3s(aval)
			for sx3 in [-1.0, 1.0]:
				for seg in [[float(e3[1]), float(zp3[0])], [float(zp3[1]), float(e3[2])]]:
					boite.call(Vector3(0.5, hr3, absf(seg[1] - seg[0])), Vector3(sx3 * hx3, y0 + hr3 * 0.5, (seg[0] + seg[1]) * 0.5))
			boite.call(Vector3(2.0 * hx3, hr3, 0.4), Vector3(0, y0 + hr3 * 0.5, float(e3[2])))
			var z_cl3: float = zc + float(e3[4]) * (voie * 0.5 + 3.0)
			var xa3: float = rayon_poulie() + 1.3
			for sx4 in [-1.0, 1.0]:
				boite.call(Vector3(hx3 - xa3, hr3, 0.3), Vector3(sx4 * (xa3 + hx3) * 0.5, y0 + hr3 * 0.5, z_cl3))
			boite.call(Vector3(0.9, H_CABLE_GARE, 0.9), Vector3(0, y0 + H_CABLE_GARE * 0.5, zc))
			boite.call(Vector3(0.9, H_CABLE_GARE, 0.9), Vector3(0, y0 + H_CABLE_GARE * 0.5, (znez + zc) * 0.5))
			# (murs bas et verrières sans collision : on sort de la gare à pied
			# par les côtés, comme par les passerelles réelles)
			continue
		# colonnes du carénage et cabine du conducteur (téléski : portique
		# hors de la trace, pas de colonne)
		if not teleski() and not (alpha != null and alpha.aval == aval):       # (gare alpha : rien sous la poulie)
			# (gare ancienne à toit en berceau : une seule jambe, au quai ; rien sous la poulie, donc pas de collision là)
			if not GareTsd.ancienne(self):
				boite.call(Vector3(1.0, H_CABLE_GARE, 1.0), Vector3(0, y0 + H_CABLE_GARE * 0.5, zc))
			boite.call(Vector3(1.0, H_CABLE_GARE + Y_CAPOT, 1.0), Vector3(0, y0 + (H_CABLE_GARE + Y_CAPOT) * 0.5, GareCarenage.z_colonne(znez, zc)))
		# (gare déjà bâtie par la station, réglage « gare_batie » : ni chalet ni cabine du conducteur n'y sont dessinés)
		var batie: String = String(reglage("gare_batie", ""))
		if batie == "les_deux" or batie == ("aval" if aval else "amont"):
			pass
		elif famille.begins_with("cabine") and style_gare() != "bmf" and not chalet_moderne():
			var e: Array = GareCarenage.emprise_batiment(self, aval)
			var t: Vector3 = e[1]
			boite.call(Vector3(t.x, t.y + 4.0, t.z), (e[0] as Vector3) + Vector3(0, y0 + (t.y - 4.0) * 0.5, 0))
		else:
			if chalet_moderne():
				boite.call(Vector3(CHALET_MODERNE.x, CHALET_MODERNE.y + 0.3, CHALET_MODERNE.z),
						_pos_cabine_conducteur(aval) + Vector3(signf(_x_brin(aval)) * 0.1, CHALET_MODERNE.y * 0.5, 0))
			else:
				boite.call(Vector3(3.0, 2.5, 3.6), _pos_cabine_conducteur(aval) + Vector3(0, 1.25, 0))
		if not teleski():
			boite.call(Vector3(2.2, 1.0, 2.6), Vector3(0, y0 + H_CABLE_GARE + 1.9, zc))
		if alpha != null and alpha.aval == aval:
			for q in alpha.collisions():
				boite.call(q[0], (q[1] as Vector3) + Vector3(0, y0, 0))


## Corps de collision d'un véhicule : À PART du véhicule (qui peut être en
## miroir, ce que la physique ne supporte pas), posé à chaque image avec une
## base directe. C'est lui que le skieur prend pour support (meta « vehicule ») :
## dans une cabine, il est emporté comme dans une rame du funiculaire.
var _corps: Array = []          # par véhicule : [StaticBody3D, [CollisionShape3D des portes]]


func _corps_vehicule(i: int) -> void:
	var v: VehiculeRemontee = _vehicules[i][0]
	var formes: Array = v.formes_collision(1.0 if sens_droite else -1.0)
	if formes.is_empty():
		_corps.append(null)
		return
	var corps: StaticBody3D = StaticBody3D.new()
	corps.name = "Corps_%d" % i
	corps.collision_layer = 0 if construction_cachee else CollisionsJeu.COUCHE_VEHICULE
	corps.collision_mask = 0
	corps.set_meta("vehicule", corps)
	_enfant(corps)
	var portes: Array = []
	for f in formes:
		var cs: CollisionShape3D = CollisionShape3D.new()
		var b: BoxShape3D = BoxShape3D.new()
		b.size = f[0]
		cs.shape = b
		cs.position = f[1]
		corps.add_child(cs)
		if f[2]:
			portes.append(cs)
	while _corps.size() < i:
		_corps.append(null)
	_corps.append([corps, portes])
	_placer(i)


# --- portillons ---------------------------------------------------------------------

const TelesiegeCrete: GDScript = preload("res://scripts/telesiege_crete.gd")
const GareAlpha: GDScript = preload("res://scripts/gare_alpha.gd")
var crete: RefCounted = null            # TelesiegeCrete : la ligne passe par-dessus une crête (d_crete)
var alpha: RefCounted = null            # GareAlpha : motrice et tension sur un chariot (réglage « gare_alpha »)
var tapis: TapisTsf = null              # tapis roulant d'embarquement de la gare aval (réglage « tapis_embarquement »)
var _portillons_gares: Array = []      # [aval, [vantaux], [formes de collision], t depuis passage, x précédent]


## Portillons à travers la voie d'embarquement, un vantail par paire de
## places, pivotant sur un poteau ; ligne d'arrêt jaune devant.
## Position des portillons (repère de la ligne, au sol) : dans l'axe du
## brin de départ, DERRIÈRE la poulie, à 2 m au-delà de l'extrémité
## extérieure du siège qui fait demi-tour (retour d'utilisateur, 22/10/2026) — on
## y attend hors du passage des sièges, puis on traverse jusqu'à l'arrêt.
## Arche d'accueil d'une télécabine : derrière la gare, côté embarquement (brin montant en bas, descendant en haut),
## face au skieur qui arrive. Nommée autrement que « Portique » : sans portillons, on entre aussi par ailleurs
## (pas de fraude ni de bip du forfait).
func _arche_accueil(aval: bool) -> void:
	var L: float = longueur_h()
	var x: float = _x_brin(aval)
	# (à 5 m, sous le demi-tour des cabines ; funitel : derrière ses poulies reculées, z_poulie)
	var z: float = z_poulie(aval) + (11.0 if aval else -11.0)
	var ent: Node3D = Node3D.new()
	ent.name = "ArcheAccueil"
	ent.position = Vector3(x + signf(x) * 0.5, terrain(0.0 if aval else L), z)
	ent.rotation.y = 0.0 if aval else PI
	_enfant(ent)
	await PortiqueEntree.construire(ent, self, 2.2, _pause.bind("arche d'accueil"))
	await _pause("arche d'accueil")


func position_portillons(aval: bool) -> Vector3:
	var L: float = longueur_h()
	var zc: float = l_gare if aval else -L - l_gare
	var places: int = VehiculeRemontee.DESCRIPTIONS.get(famille, ["", 6, ""])[1]
	var W: float = 0.50 * places + 0.20
	# (double embarquement du bas de Bollin : le contour extérieur fait son demi-tour DECAL_CONTOUR m plus loin ; à la
	# même distance que les autres, ses sièges traversaient les portillons — retour d'utilisateur du 08/12/2026)
	var recul: float = voie * 0.5 + W * 0.5 + 2.0 + elargissement(aval)
	return Vector3(_x_brin(aval), terrain(0.0 if aval else L), zc + (recul if aval else -recul))


func _portillons(aval: bool) -> void:
	var l: float = longueur_zone(aval)
	var q0: Vector3 = position_portillons(aval)
	var p: Vector3 = q0
	# face à la ligne d'arrêt (vers le nez de la gare)
	var dirh: Vector3 = Vector3(0, 0, -1) if aval else Vector3(0, 0, 1)
	var y0: float = q0.y
	var g: Node3D = Node3D.new()
	g.name = "Portillons" + ("Aval" if aval else "Amont")
	g.transform = Transform3D(Basis.looking_at(dirh, Vector3.UP), Vector3(p.x, y0, p.z))
	_enfant(g)
	var places: int = VehiculeRemontee.DESCRIPTIONS.get(famille, ["", 6, ""])[1]
	var W: float = 0.50 * places + 0.20
	if TapisTsf.voulu(self, aval):
		await TapisTsf.construire(self, g, places, W)
		return
	# un portillon par place (retour d'utilisateur, 24/10/2026), par paires : une
	# borne tous les deux vantaux, l'un pivote à gauche, l'autre à droite
	var n: int = maxi(1, places)
	var nb: int = int(ceil(n / 2.0))
	var lb2: float = W / nb                       # largeur d'une paire
	var vantaux: Array = []
	var formes: Array = []
	var corps: StaticBody3D = StaticBody3D.new()
	corps.collision_layer = CollisionsJeu.COUCHE_DECOR
	corps.collision_mask = 0
	g.add_child(corps)
	# bornes de contrôle (photos : Palafour, Paquis) : piliers gris arrondis
	# avec lecteur de forfait et petit écran
	var anc: bool = GareTsd.ancienne(self)       # gare ancienne : bornes bleues, bras blancs à plaque « stop », toise
	for k in range(nb + 1):
		var x: float = -W * 0.5 + k * lb2
		if anc:
			GareTsd.borne_ancienne(g, x)
			continue
		RemonteeKit.coussin(g, Vector3(0.22, 1.10, 0.36), Transform3D(Basis.IDENTITY, Vector3(x, 0.55, 0.12)), "alu_pince", 0.10)
		RemonteeKit.boite_en(g, Vector3(0.20, 0.12, 0.012), Vector3(x, 0.92, -0.065), "noir_mat")
		RemonteeKit.boite_en(g, Vector3(0.12, 0.06, 0.006), Vector3(x, 0.93, -0.073), "vitre_bleue")
		RemonteeKit.boite_en(g, Vector3(0.10, 0.10, 0.012), Vector3(x, 0.70, -0.065), "cabine_rouge")
	for k in range(n):
		var paire: int = k / 2
		var droite: bool = k % 2 == 1
		var xg: float = -W * 0.5 + paire * lb2
		var lv: float = (lb2 - 0.26) * (0.5 if (paire < n / 2) else 1.0)
		var v: Node3D = Node3D.new()
		var sens: float = 1.0
		if droite:
			v.position = Vector3(xg + lb2 - 0.12, 0, 0)
			sens = -1.0
		else:
			v.position = Vector3(xg + 0.12, 0, 0)
		v.set_meta("sens", sens)
		g.add_child(v)
		# vantail : cadre en tube inox, deux lisses et un montant
		var lb: float = lv * sens
		if anc:
			GareTsd.bras_ancien(v, lb)
		else:
			RemonteeKit.barre(v, Vector3(0, 0.95, 0), Vector3(lb, 0.95, 0), 0.022, "acier", 8)
			RemonteeKit.barre(v, Vector3(0, 0.55, 0), Vector3(lb, 0.55, 0), 0.018, "acier", 8)
			RemonteeKit.barre(v, Vector3(lb, 0.55, 0), Vector3(lb, 0.95, 0), 0.018, "acier", 8)
			RemonteeKit.boite_en(v, Vector3(0.05, 0.08, 0.05), Vector3(lb, 0.95, 0), "jaune_securite")
			# plaque rouge « STOP » au milieu du vantail (photo de la Datcha)
			RemonteeKit.boite_en(v, Vector3(minf(0.36, absf(lb) - 0.04), 0.15, 0.02), Vector3(lb * 0.5, 0.75, 0), "rouge_val")
		for sz in [-1.0, 1.0]:
			# (maillage de texte partagé, calculé sur le fil de construction : RemonteeKit.texte_fige)
			var stop: MeshInstance3D = RemonteeKit.texte_fige(v, "STOP", 64, 0.0010 if anc else 0.0013, Color(1, 1, 1))
			stop.position = Vector3(lb * 0.5, 0.75, sz * (0.019 if anc else 0.012))
			stop.rotation.y = 0.0 if sz > 0.0 else PI
		vantaux.append(v)
		var cs: CollisionShape3D = CollisionShape3D.new()
		var b: BoxShape3D = BoxShape3D.new()
		b.size = Vector3(absf(lb) + 0.05, 1.0, 0.08)
		cs.shape = b
		cs.position = v.position + Vector3(lb * 0.5, 0.5, 0)
		corps.add_child(cs)
		formes.append(cs)
	# portique d'information à l'entrée de la file, 3 m derrière les
	# portillons (photos de la Madeleine, de la Fontaine Froide et de
	# l'Aiguille Percée : voir PortiqueEntree)
	if anc:
		GareTsd.depart_ancien(g, W, signf(p.x) if p.x != 0.0 else 1.0)
	var ent: Node3D = Node3D.new()
	ent.name = "Portique"
	ent.position = Vector3(0, 0, 3.0)
	g.add_child(ent)
	# (vantaux, portique, tapis : chacun sa tranche — 16 ms d'un bloc à Bellevarde, relevé du 07/11/2026)
	await _pause("portillons : vantaux")
	await PortiqueEntree.construire(ent, self, W * 0.5 + 0.9, _pause.bind("portillons : portique"))
	await _pause("portillons : portique")
	# ligne d'arrêt : le bout du tapis, marqué d'un grand « STOP » (plus de bande jaune, demande
	# d'utilisateur du 06/11/2026)
	var q: Vector3 = point_embarquement(aval)
	var ls: Node3D = Node3D.new()
	ls.transform = Transform3D(Basis.looking_at(dirh, Vector3.UP), Vector3(q.x, y0 + 0.01, q.z))
	_enfant(ls)
	_tapis(ls, absf(q0.z - q.z), W, places)
	if OS.has_feature("web"):
		await _pause("portillons : tapis")
		_portillons_fixes(g, vantaux)
	_portillons_gares.append([aval, vantaux, formes, 99.0, 0.0])


## Tapis synthétique d'embarquement, de la ligne d'arrêt (origine de `ls`, sens de marche −Z) jusqu'aux
## portillons (`long` m derrière) : une voie par place, alignée sur le portillon et la place du siège, gris
## clair et gris foncé alternés, liserés rouges, « STOP » peint au bout de chaque voie (retour d'utilisateur
## du 06/11/2026 ; vidéo des Merles : tapis gris clair à bords rouges — couleurs et cotes estimées sur vidéo).
const Y_TAPIS: float = 0.025


func _tapis(ls: Node3D, long: float, W: float, places: int) -> void:
	if long < 1.0:
		return
	var t: Node3D = Node3D.new()
	t.name = "Tapis"
	ls.add_child(t)
	var z0: float = -0.10                      # le tapis finit un peu au-delà de la ligne d'arrêt
	var z1: float = long - 0.15                # devant les portillons
	var lz: float = z1 - z0
	var zc: float = (z0 + z1) * 0.5
	# (dessus à Y_TAPIS au-dessus de l'origine de `ls`, elle-même 1 cm au-dessus du sol, pied 10 cm sous le sol : à 1,2 cm
	# du relief nivelé, les voies du tapis lui disputaient l'affichage sur 35 m² par gare — banc_sols_gares, 25/12/2026)
	if GareTsd.ancienne(self):
		# gare ancienne (photos du 25/12/2026) : tapis de caoutchouc noir alvéolé d'un seul tenant, sans voies ni « STOP »
		RemonteeKit.boite_en(t, Vector3(W + 0.5, Y_TAPIS + 0.11, lz), Vector3(0, (Y_TAPIS - 0.11) * 0.5, zc), "caoutchouc")
		var n_r: int = int(lz / 0.5)
		for k3 in range(1, n_r):
			var rainure: MeshInstance3D = RemonteeKit.boite_en(t, Vector3(W + 0.5, 0.004, 0.03), Vector3(0, Y_TAPIS + 0.001, z0 + lz * k3 / n_r), "tapis_fonce")
			rainure.visibility_range_end = 60.0
		return
	for k in range(places):
		var xc: float = -W * 0.5 + 0.10 + 0.25 + 0.50 * k
		RemonteeKit.boite_en(t, Vector3(0.48, Y_TAPIS + 0.11, lz), Vector3(xc, (Y_TAPIS - 0.11) * 0.5, zc), "tapis_clair" if k % 2 == 0 else "tapis_fonce")
	# un grand « STOP » rouge en travers de toutes les voies, au bout, lisible en arrivant des portillons
	var stop: MeshInstance3D = RemonteeKit.texte_fige(t, "STOP", 128, W * 0.0027, Color(0.82, 0.06, 0.06))
	stop.position = Vector3(0, Y_TAPIS + 0.004, z0 + 0.30 + W * 0.18)
	stop.rotation.x = -PI * 0.5
	# liserés rouges entre les voies et sur les bords
	for k2 in range(places + 1):
		var xs: float = -W * 0.5 + 0.10 + 0.50 * k2
		RemonteeKit.boite_en(t, Vector3(0.03, Y_TAPIS + 0.112, lz), Vector3(xs, (Y_TAPIS + 0.002 - 0.11) * 0.5, zc), "rouge_val")


## PWA : bornes et portique fusionnés ; au-delà de 60 m, des vantaux immobiles et fermés fusionnés aussi
## (85 à 162 appels par groupe de portillons vus vers une gare, relevés du 04/11/2026).
func _portillons_fixes(g: Node3D, vantaux: Array) -> void:
	# (le portique reste à part : fusionné, il sortait délavé)
	var portique: Node = g.get_node_or_null("Portique")
	MeshMerge.merge(g, vantaux + ([portique] if portique != null else []), "Bornes")
	var fixe: Node3D = Node3D.new()
	fixe.name = "PortillonsFixes"
	g.add_child(fixe)
	for v in vantaux:
		var v2: Node3D = (v as Node3D).duplicate()
		fixe.add_child(v2)
		for l in v2.find_children("*", "Label3D", true, false):
			(l as Node).get_parent().remove_child(l)
			(l as Node).queue_free()
		(v as Node3D).set_meta("portillon_mobile", true)
	MeshMerge.merge(fixe, [], "Vantaux")
	for m in fixe.find_children("*", "MeshInstance3D", true, false):
		(m as GeometryInstance3D).visibility_range_begin = PORTILLONS_MOBILES


## Double embarquement de Bollin–Fresse : un second groupe de portillons et
## sa ligne d'arrêt sur le contour extérieur ; un seul portique, élargi sur
## les deux files, avec un panneau bleu par destination au-dessus de chacune.
func _double_embarquement() -> void:
	var g0: Node3D = _cont().get_node_or_null("PortillonsAval")
	var n0: int = _cont().get_child_count()
	await _portillons(true)
	var dh: Vector3 = _dehors(s_gare(true, x_arret(longueur_zone(true)))) * DECAL_CONTOUR
	for k in range(n0, _cont().get_child_count()):
		var c: Node3D = _cont().get_child(k)
		c.position += dh
		var po: Node = c.get_node_or_null("Portique")
		if po != null:
			po.queue_free()
	# parité des groupes : intérieur (le premier groupe aval) et extérieur (le dernier)
	for pg in _portillons_gares:
		if pg[0] and pg.size() == 5:
			pg.append(0)
			break
	(_portillons_gares[_portillons_gares.size() - 1] as Array).append(1)
	if g0 == null:
		return
	# portique : recentré entre les deux files et élargi
	var ancien: Node = g0.get_node_or_null("Portique")
	if ancien != null:
		ancien.queue_free()
	var places: int = VehiculeRemontee.DESCRIPTIONS.get(famille, ["", 6, ""])[1]
	var W: float = 0.50 * places + 0.20
	var ent: Node3D = Node3D.new()
	ent.name = "Portique"
	_enfant(ent)
	ent.transform = g0.transform * Transform3D(Basis.IDENTITY, Vector3(0, 0, 3.0))
	ent.position += dh * 0.5
	PortiqueEntree.construire(ent, self, W * 0.5 + 0.9 + DECAL_CONTOUR * 0.5)
	# panneaux des files (repère du portique : +Z vers le skieur qui arrive)
	var dl: Vector3 = ent.basis.inverse() * (dh * 0.5)
	var ext: String = jumelee.nom_court() if sens_droite else nom_court()
	var int_: String = nom_court() if sens_droite else jumelee.nom_court()
	for e in [[-dl, int_], [dl, ext]]:
		var c2: Vector3 = (e[0] as Vector3) + Vector3(0, 2.25, 0.05)
		RemonteeKit.boite_en(ent, Vector3(W * 0.8, 0.55, 0.06), c2, "plaque_bleue")
		for sx in [-1.0, 1.0]:
			RemonteeKit.barre(ent, c2 + Vector3(sx * W * 0.3, 0.27, 0), c2 + Vector3(sx * W * 0.3, 0.95, 0), 0.015, "acier", 5)
		var lab: MeshInstance3D = RemonteeKit.texte_fige(ent, "↑ " + String(e[1]).to_upper(), 96, 0.0034, Color(1, 1, 1))
		lab.position = c2 + Vector3(0, 0, 0.04)


## Ouverts 0,3 à 3 s après le passage d'un siège à la ligne d'arrêt.
func _maj_portillons(delta: float) -> void:
	# passages en fin de demi-tour : donnés par le noyau C++ (la boucle sur tous
	# les véhicules, pour chaque gare et à chaque image, coûtait 0,2 ms par ligne)
	var avec_noyau: bool = _noyau != null and _noyau_valide()
	var pas_: PackedInt32Array = _noyau.passages() if avec_noyau else PackedInt32Array()
	for ip in range(_portillons_gares.size()):
		var pg: Array = _portillons_gares[ip]
		var aval: bool = pg[0]
		if aval and tapis != null:
			tapis.avancer(delta)
			continue
		var l: float = longueur_zone(aval)
		# ouverts quand un siège termine son demi-tour (il est alors passé
		# devant eux) : on traverse derrière lui jusqu'à la ligne d'arrêt
		var xa: float = l_gare + PI * voie * 0.5
		pg[3] = float(pg[3]) + delta
		var parite: int = int(pg[5]) if pg.size() > 5 else -1
		var nom_z: String = "gare_aval" if aval else "gare_amont"
		for k in range(0, pas_.size(), 2):
			if String(_zones[pas_[k]][2]) == nom_z and (parite < 0 or int(contour_exterieur(pas_[k + 1])) == parite):
				pg[3] = 0.0
		for iv in range(0 if avec_noyau else _vehicules.size()):
			var e: Array = _vehicules[iv]
			if parite >= 0 and int(contour_exterieur(iv)) != parite:
				continue
			var z: Array = zone(e[1])
			if z[0] == ("gare_aval" if aval else "gare_amont"):
				var x: float = z[1]
				if x >= xa and x - vitesse_en(e[1]) * regime() * delta < xa:
					pg[3] = 0.0
		var t: float = pg[3]
		var ouv: float = clampf(minf((t - 0.3) / 0.5, (3.5 - t) / 0.5), 0.0, 1.0)
		if float(_ouv_portillons.get(ip, -1.0)) == ouv:
			continue                 # (fermés la plupart du temps : rien à poser)
		_ouv_portillons[ip] = ouv

		# ils s'ouvrent vers l'avant, vers la ligne d'arrêt (retour
		# d'utilisateur, 23/10/2026) : le repère regarde le nez de la gare (−Z)
		for v in pg[1]:
			(v as Node3D).rotation.y = 1.45 * ouv * float((v as Node3D).get_meta("sens", 1.0))
		for cs in pg[2]:
			(cs as CollisionShape3D).disabled = ouv > 0.5


var _ouv_portillons: Dictionary = {}
const PORTILLONS_MOBILES: float = 60.0


# --- embarquement ------------------------------------------------------------------

## Bollin–Fresse en mode mixé (par défaut) : on ne monte qu'en bas de Bollin ; à l'intermédiaire, ni vers le bas ni vers
## Fresse (02/12/2026).
func embarquement_ouvert(aval: bool) -> bool:
	# (séparé : on embarque en bas de Fresse)
	if continu:
		var nz: String = "gare_aval" if aval else "gare_amont"
		return not _lie_zone(nz) or arret_inter(nz)
	return not ((role == "haut" and aval and not separe) or (role == "bas" and not aval))


## Le véhicule (indice) qui passe au point d'embarquement de la gare (aval
## ou amont), juste après le demi-tour, encore à vitesse d'embarquement.
func vehicule_a_embarquer(aval: bool) -> int:
	if not embarquement_ouvert(aval):
		return -1
	if teleski():
		# la perche qui passe au lanceur (TKD) ou au droit du tapis
		if not aval:
			return -1
		var sl: float = s_lancement()
		for i in range(_vehicules.size()):
			if not _au_magasin.is_empty() and _au_magasin[i] >= 0.0:
				continue
			var ds: float = fposmod(float(_vehicules[i][1]) - sl, longueur_boucle)
			if ds < 0.7:
				return i
		return -1
	var nom: String = "gare_aval" if aval else "gare_amont"
	for i in range(_vehicules.size()):
		var z: Array = zone(_vehicules[i][1])
		if z[0] == nom:
			var x: float = z[1]
			var l: float = z[2]
			# (élargie des deux côtés, retour d'utilisateur du 06/11/2026 : avant, le siège traversait le skieur
			# sans le prendre ; après, il le poussait)
			if x > x_arret(l) - 3.0 and x < x_arret(l) + 2.5:
				return i
	return -1


## Sièges dans la fenêtre d'embarquement d'une gare (télésièges et cabines), le plus près de la ligne d'arrêt
## d'abord.
func vehicules_a_embarquer(aval: bool) -> Array:
	var o: Array = []
	if teleski() or not embarquement_ouvert(aval):
		var i0: int = vehicule_a_embarquer(aval)
		return [i0] if i0 >= 0 else []
	var nom: String = "gare_aval" if aval else "gare_amont"
	for i in range(_vehicules.size()):
		var z: Array = zone(_vehicules[i][1])
		if z[0] == nom:
			var ec: float = float(z[1]) - x_arret(float(z[2]))
			if ec > -3.0 and ec < 2.5:
				o.append([absf(ec), i])
	o.sort()
	var r: Array = []
	for e in o:
		r.append(e[1])
	return r


# --- téléskis : départ, magasin des TKD ---------------------------------------------

## Point de débrayage des TKD (abscisse de boucle) : juste après le nez de la
## gare aval, sur le brin descente.
## TKD (recherche du 14/11/2026 : brevets Poma US 4 154 171 et Schippers US 3 868 907, photos de la gare
## du Chardonnet) : la perche qui redescend contourne la poulie motrice encore accrochée, puis, à la sortie
## de la poulie côté montée, sa douille monte sur la glissière ; elle y glisse en pente douce vers l'avant
## jusqu'au déclencheur, au-dessus du skieur, qui la rend au câble. Abscisses sur la boucle de la gare aval
## (montée : z = longueur_zone − s).
func s_debrayage() -> float:
	return longueur_zone(true) - (l_gare - 0.6)
var _au_magasin: PackedFloat32Array = PackedFloat32Array()   # par perche : abscisse sur le rail, −1 sur le câble
var _a_lancer: bool = false


## Abscisse (boucle) du lanceur des TKD, et du passage des perches au droit
## du tapis de départ des téléskis à enrouleurs : 1 m après la poulie.
func s_lancement() -> float:
	if famille == "perche_debrayable":
		return longueur_zone(true) - 1.2         # bout de la glissière, 1,2 m derrière le nez
	return s_gare(true, x_arret(longueur_zone(true)))


## Où le skieur attend la perche (repère de la ligne, sur la neige) : 0,6 m
## derrière le lanceur, sous la perche qui en part.
func point_depart_teleski() -> Vector3:
	var sl: float = s_lancement()
	var p: Vector3 = _point_cable(sl)[0]
	p += vers_ligne_aval(Vector3(0, 0, 0.6))
	p.y = _sol(p.x, p.z) + 0.02
	return p


## Le skieur est au tapis : le perchman (le lanceur) envoie la perche suivante.
func lancer_perche() -> void:
	_a_lancer = true


## Le skieur a pris sa perche : plus rien à lancer pour lui.
func annuler_lancer() -> void:
	_a_lancer = false


## Perches au magasin : chacune glisse vers sa place dans la file, la
## première au lanceur ; une perche demandée part quand la voie est libre.
## Lancers des skieurs du domaine (pas le joueur) : une perche à la cadence de l'affluence — intervalle de
## passage des perches divisé par l'occupation du moment (OccupationRemontees), rien hors des heures d'ouverture.
var _t_lancer_pnj: float = 0.0


func _maj_magasin(delta: float) -> void:
	if famille == "perche_debrayable" and not _a_lancer:
		_t_lancer_pnj += delta
		var taux: float = occupation(true)
		# (remontée fermée entre deux relevés de l'occupation : plus aucun lancer, tout de suite)
		if taux > 0.02 and OccupationRemontees.embarque(self):
			var periode: float = clampf(maxf(espacement, 8.0) / maxf(vitesse, 0.5) / taux, 4.0, 90.0)
			if _t_lancer_pnj >= periode:
				_t_lancer_pnj = 0.0
				_a_lancer = true
	var file: Array = []
	for i in range(_vehicules.size()):
		if _au_magasin[i] >= 0.0:
			file.append(i)
	file.sort_custom(func(a: int, b: int) -> bool: return _au_magasin[a] > _au_magasin[b])
	var sl: float = s_lancement()
	# (plus de perches que de places au pas nominal : la file se serre sur la glissière, douille contre douille)
	var serre: float = 1.0
	if file.size() > capacite_magasin():
		serre = (sl - s_debrayage() - TeleskiGare.ECART_PREMIERE) / maxf(float(file.size() - 1) * TeleskiGare.PAS_MAGASIN, 0.01)
	for k in range(file.size()):
		var i: int = file[k]
		var cible: float = maxf(sl - (TeleskiGare.recul_magasin(k) if k == 0 else TeleskiGare.ECART_PREMIERE + (k - 1) * TeleskiGare.PAS_MAGASIN * serre), s_debrayage())
		var s2: float = move_toward(_au_magasin[i], cible, 1.2 * delta)
		_au_magasin[i] = s2
		_vehicules[i][1] = s2
	if not _a_lancer or file.is_empty() or regime() < 0.3:
		return
	var i0: int = file[0]
	if absf(_au_magasin[i0] - sl) > 0.05:
		return
	for j in range(_vehicules.size()):
		if _au_magasin[j] < 0.0 and fposmod(float(_vehicules[j][1]) - sl, longueur_boucle) < 4.0:
			return
	_au_magasin[i0] = -1.0
	_vehicules[i0][1] = sl
	_a_lancer = false


## TKD au départ : le magasin presque plein, quelques perches qui
## redescendent (lancées par les skieurs précédents).
## Places sur la glissière du magasin (rideau serré de PAS_MAGASIN).
func capacite_magasin() -> int:
	return mini(int((s_lancement() - s_debrayage() - TeleskiGare.ECART_PREMIERE) / TeleskiGare.PAS_MAGASIN) + 1, 40)


var retours_magasin: int = 0      # perches débrayées sur la glissière depuis la construction (son : SonsRemontees)


func _nb_au_magasin() -> int:
	var n: int = 0
	for v in _au_magasin:
		if v >= 0.0:
			n += 1
	return n


## Retour d'essai PC (29/11/2026, « augmente le nombre de perches dispos ») : le magasin est plein au départ, et la
## ligne a EN PLUS ses perches, au débit nominal (débit × durée du trajet par brin : Palet 48, Chardonnet 38,
## Combe Folle 24). Au retour, la file du magasin se serre sur la glissière (_maj_magasin).
func _peupler_magasin() -> void:
	var sl: float = s_lancement()
	var cap: int = capacite_magasin()
	var t_trajet: float = longueur_h() / maxf(vitesse, 0.5)
	var n_desc: int = clampi(int(round(debit / 3600.0 * t_trajet)), int(longueur_h() / (espacement * 3.0)), 80)
	# (et autant sur la montée, chacune avec son skieur, selon l'affluence du moment)
	# (nombre TOTAL fixe, cap + 2 n_desc : seule la part montée / magasin suit l'affluence — en réseau, chaque joueur
	# construit la ligne avec l'affluence de son instant et les véhicules doivent avoir les mêmes indices, bench_reseau)
	var n_mont: int = int(round(float(n_desc) * clampf(OccupationRemontees.taux(self, true) / 0.6, 0.0, 1.0))) \
		if famille == "perche_debrayable" else 0
	var n_mag: int = cap + n_desc - n_mont
	var serre: float = 1.0
	if n_mag > cap:
		serre = (sl - s_debrayage() - TeleskiGare.ECART_PREMIERE) / maxf(float(n_mag - 1) * TeleskiGare.PAS_MAGASIN, 0.01)
	for k in range(n_mag):
		await _ajouter_vehicule(sl - (TeleskiGare.recul_magasin(k) if k == 0 else TeleskiGare.ECART_PREMIERE + (k - 1) * TeleskiGare.PAS_MAGASIN * serre), true)
		await _pause("magasin")
	var s_m0: float = sl + 8.0
	var s_m1: float = float(_zones[1][0]) - 5.0
	for k3 in range(n_mont):
		await _ajouter_vehicule(lerpf(s_m0, s_m1, (k3 + 0.5) / n_mont))
		await _pause("magasin")
	var s_a: float = float(_zones[1][1]) + 5.0
	for k in range(n_desc):
		await _ajouter_vehicule(lerpf(s_a, longueur_boucle - 5.0, (k + 0.5) / n_desc))
		await _pause("magasin")


## Abscisse (boucle) d'un point de la gare : x depuis l'entrée de sa zone.
func s_gare(aval: bool, x: float) -> float:
	var z: Array = _zones[0] if aval else _zones[1]
	return float(z[0]) + x


func longueur_zone(aval: bool) -> float:
	var z: Array = _zones[0] if aval else _zones[1]
	return float(z[1]) - float(z[0])


## Le véhicule i vient d'arriver en gare (après le freinage) : [gare aval ?] ou [].
func arrivee(i: int) -> Array:
	var z: Array = zone(_vehicules[i][1])
	if z[0] == "ligne":
		return []
	var x: float = z[1]
	var xd: float = x_debarquement(z[0] == "gare_aval")
	if traverse(i) and _lie_zone(z[0]):
		return []             # il traverse l'intermédiaire : on reste assis
	if x > xd - 1.0 and x < xd + 1.0:
		return [z[0] == "gare_aval"]
	return []


## Gare où se trouve le véhicule i : "gare_aval", "gare_amont" ou "ligne".
func zone_vehicule(i: int) -> String:
	return zone(_vehicules[i][1])[0]


## Cabine i arrivée en gare et portes OUVERTES (elles s'ouvrent sur les
## 2 m qui suivent le freinage) : [gare aval ?] ou [].
func arrivee_cabine(i: int) -> Array:
	var z: Array = zone(_vehicules[i][1])
	if z[0] == "ligne":
		return []
	if traverse(i) and _lie_zone(z[0]) and not arret_inter(z[0]):
		return []             # elle traverse l'intermédiaire : on reste à bord (descendre : « quitter »)
	if pulsee():
		# (marche pulsée : la cabine traverse la fenêtre d'ouverture encore lancée — le joueur sortait à 3,3 m/s, banc
		# du 11/12/2026 — et ne s'arrête qu'au milieu de la gare : portes ouvertes à l'arrêt seulement)
		return [z[0] == "gare_aval"] if vitesse_reelle <= 0.0 else []
	# (intermédiaire à arrêt réel : portes ouvertes au quai court, avant ceux qui montent — x_descente_cabine)
	var x: float = z[1]
	if arret_inter(z[0]):
		var d: Vector2 = x_descente_cabine(float(z[2]), z[0])
		return [z[0] == "gare_aval"] if x > d.x and x < d.y else []
	if x > L_FREIN + 2.3 and x < L_FREIN + 5.0:
		return [z[0] == "gare_aval"]
	return []


## Cabine i dans la gare intermédiaire du haut de ce tronçon (ligne continue), portes au droit du quai : [false] ou [].
## Sert à la descente demandée (bouton DESCENDRE ICI) ; sans demande, la cabine traverse (arrivee_cabine).
func arrivee_intermediaire(i: int) -> Array:
	if not continu or lien(false) == null:
		return []
	var z: Array = zone(_vehicules[i][1])
	if z[0] != "gare_amont":
		return []
	var x: float = z[1]
	if x > L_FREIN + 2.3 and x < L_FREIN + 5.0:
		return [false]
	return []


func vehicule(i: int) -> VehiculeRemontee:
	return _vehicules[i][0]


## Le nœud du véhicule i est-il à sa vraie place ? En version allégée (PWA, mode allégé), un véhicule à plus de
## 60 m du skieur est dessiné par le MultiMesh et son nœud, caché, reste où il était : une cabine figée sur le
## quai aval y était prise pour celle qu'on voyait, et l'on se retrouvait à bord à sa vraie place, à l'arrivée
## de la gare amont (retour d'utilisateur du 10/11/2026, 3S sur la PWA).
func vehicule_a_jour(i: int) -> bool:
	return i >= _lod_niv.size() or _lod_niv[i] == 0


## Télécabine ou 3S à une intermédiaire à arrêt réel : la cabine à prendre pour continuer dans le sens de cette ligne est
## encore sur le tronçon voisin (monte_en_gare), portes ouvertes sur les QUAI_ARRET m qui suivent son freinage —
## [tronçon voisin, abscisse du milieu de ce quai dans sa zone de gare], ou []. (25/12/2026 : le point d'embarquement
## était de l'autre côté, au départ des cabines du sens opposé, qui y passent portes fermées : on n'y montait jamais.)
func quai_inter(aval: bool) -> Array:
	if not famille.begins_with("cabine") or not continu or not arret_inter("gare_aval" if aval else "gare_amont"):
		return []
	var b: LigneRemontee = lien(aval)
	if b == null or b._zones.size() < 2 or b._boucle.is_empty():
		return []
	return [b, L_FREIN + QUAI_ARRET * 0.5]


## Point (local) de la ligne d'arrêt : sur le quai, au droit du passage
## des véhicules, là où l'on attend le siège.
func point_embarquement(aval: bool) -> Vector3:
	if teleski() and aval:
		return point_depart_teleski()
	var qi: Array = quai_inter(aval)
	if not qi.is_empty():
		var b: LigneRemontee = qi[0]
		var sb: float = b.s_gare(not aval, float(qi[1]))
		var pb: Vector3 = b._point_cable(sb)[0]
		pb.y = b.terrain(b.longueur_h() if aval else 0.0) + 0.05
		if GareTcdModerne.quai_releve(b):
			pb += b._dehors(sb) * 2.1
			pb.y += GareTcdModerne.hauteur(b, not aval, pb)
		return global_transform.affine_inverse() * (b.global_transform * pb)
	var p: Vector3 = _point_cable(s_gare(aval, x_arret(longueur_zone(aval))))[0]
	if GareTcdModerne.quai_releve(self):
		# (sur le quai : le chemin des cabines passe au-dessus de la fosse)
		p += _dehors(s_gare(aval, x_arret(longueur_zone(aval)))) * 2.1
		p.y = terrain(0.0 if aval else longueur_h()) + 0.05
		return p + Vector3(0, GareTcdModerne.hauteur(self, aval, p), 0)
	return Vector3(p.x, terrain(0.0 if aval else longueur_h()) + 0.05, p.z)


## Point (local) de débarquement : sur le quai, à côté du véhicule arrêté.
func point_debarquement(aval: bool) -> Vector3:
	var L: float = longueur_h()
	if jumelee != null and role == "bas" and not aval:
		var pm: Array = point(s_gare(false, x_debarquement(false)))
		var q: Vector3 = (pm[0] as Vector3) + _dehors(s_gare(false, x_debarquement(false))) * 1.6
		return Vector3(q.x, terrain(L) + 0.05, q.z)
	var x: float = _x_brin(not aval)
	var z: float = x_debarquement() if aval else (-L - x_debarquement())
	return Vector3(x + signf(x) * 1.6, terrain(0.0 if aval else L) + 0.05, z)


## Poulie de demi-tour, d'après photo (Wikimedia Commons, « Chairlift
## bullwheel ») : grande roue horizontale, jante en U garnie de caoutchouc
## au fond de la gorge (le câble y repose), huit rayons en caisson avec
## leurs semelles, anneau raidisseur, gros moyeu sur arbre vertical ; au-
## dessus, le bâti (réducteur et moteur en amont, chariot de tension en aval).
var _coupe_poulie: int = 0
var _mat_cable: ShaderMaterial = null
# poids ponctuels sur le câble (voir cable_shader : fleche_points)
var _n_appuis: int = 0
var _appuis: PackedFloat32Array = PackedFloat32Array()
var _charges: Array = [[], []]        # [montée, descente] : Vector2(d, P/H)
var _w_veh: Array = [0.0, 0.0]        # charge répartie des véhicules / H (1/m)
var _tension: float = 300000.0        # tension horizontale H (N)
var _phase_cable: float = 0.0
var _poulies: Array = []        # [roue, vitesse angulaire (rad/s)]
var _poulies_3s: Array = []     # renvois et motrice du 3S (axe local Y)


func _poulie(g: Node3D, c: Vector3, R: float, aval: bool) -> void:
	# (retour suspendu d'un TKD, photo du 15/12/2026 : roue à rayons galvanisée, comme celle d'un TSF)
	# (retour d'un téléski à enrouleurs : même roue, au bout de sa poutre — RetourTeleski)
	var rayons_tkd: bool = not aval and (tkd_dessin_2026() or (teleski() and TeleskiGare.new(self).retour_photo(false)))
	if famille == "perche_debrayable":
		# téléski débrayable : sa roue à lui aux deux bouts (photos de la tête motrice et du retour) ; le bâti reste
		# celui de chaque dessin de gare
		_roue_tkd(g, c, R, "galva" if rayons_tkd else _couleur_poulie_tkd())
		if rayons_tkd:
			_bati_fixe(g, c, aval, true, false)
		else:
			_bati_debrayable(g, c, aval)
		return
	if not VehiculeRemontee.DESCRIPTIONS.get(famille, ["", 6, ""])[2] == "fixe" and not rayons_tkd:
		_poulie_debrayable(g, c, R, aval)
		return
	if not teleski():
		_poulie_ajouree(g, c, R, aval)
		return
	# téléski à enrouleurs : roue galvanisée à huit rayons plats (photos du retour, 12/2026) ; Montaval : blanche
	# (photos du TKE2 du Montet)
	var m: String = "blanc_plaque" if constructeur.to_lower().contains("montaval") and not rayons_tkd else "galva"
	_roue_tke(g, c, R, m)
	_bati_fixe(g, c, aval, rayons_tkd, false)


## Roue de demi-tour d'un téléski à enrouleurs, d'après photos : jante à gorge, large couronne plate, huit rayons
## plats nervurés qui s'élargissent vers le moyeu, petit moyeu à flasque ronde, cerceau de garde sous la jante.
func _roue_tke(g: Node3D, c: Vector3, R: float, m: String) -> void:
	var rc: float = diametre_cable * 0.0005
	var n: int = 48
	RemonteeKit.tube(g, RemonteeKit.arc(c, Vector3.RIGHT, Vector3.BACK, R - rc - 0.025, 0.0, TAU, n), 0.025, "caoutchouc", 8)
	for dy in [-1.0, 1.0]:
		RemonteeKit.tube(g, RemonteeKit.arc(c + Vector3(0, dy * (rc + 0.018), 0), Vector3.RIGHT, Vector3.BACK,
			R - 0.010, 0.0, TAU, n), 0.014, m, 6)
	var yb: float = -0.055                   # plan des rayons, sous la gorge
	var rj: float = R - 0.05                 # âme de la jante
	var lc: float = R * 0.17                 # largeur de la couronne plate
	for k in range(n):
		var a0: float = TAU * k / n
		var a1: float = TAU * (k + 1) / n
		var u0: Vector3 = Vector3(cos(a0), 0, sin(a0))
		var u1: Vector3 = Vector3(cos(a1), 0, sin(a1))
		RemonteeKit.poutre(g, c + u0 * rj, c + u1 * rj, 0.014, 0.12, m)
		# (segments allongés d'un demi-écart : pas de fente en coin au bord extérieur de la couronne)
		var al: Vector3 = (u1 - u0).normalized() * lc * 0.5 * tan(PI / n)
		RemonteeKit.poutre(g, c + u0 * (rj - lc * 0.5) + Vector3(0, yb, 0) - al, c + u1 * (rj - lc * 0.5) + Vector3(0, yb, 0) + al, lc, 0.012, m)
	# huit rayons plats : large au moyeu, plus étroit à la couronne (deux fers en coin), nervure dessous
	var rm: float = R * 0.20
	for k in range(8):
		var a: float = TAU * (k + 0.5) / 8.0
		var d3: Vector3 = Vector3(cos(a), 0, sin(a))
		var bas: Vector3 = Vector3(0, yb, 0)
		var t3: Vector3 = Vector3(-sin(a), 0, cos(a))
		for sg in [-1.0, 1.0]:
			RemonteeKit.poutre(g, c + d3 * rm * 0.6 + t3 * sg * R * 0.035 + bas, c + d3 * (rj - lc * 0.6) + bas, R * 0.085, 0.012, m)
		RemonteeKit.poutre(g, c + d3 * rm + bas + Vector3(0, -0.03, 0), c + d3 * (rj - lc) + bas + Vector3(0, -0.03, 0), 0.010, 0.05, m)
		# patte du cerceau de garde, au droit de chaque rayon
		RemonteeKit.poutre(g, c + d3 * (rj - 0.01) + Vector3(0, -0.06, 0), c + d3 * (R + 0.02) + Vector3(0, -0.16, 0), 0.03, 0.008, m)
	# cerceau de garde (rattrape le câble s'il saute de la gorge)
	RemonteeKit.tube(g, RemonteeKit.arc(c + Vector3(0, -0.16, 0), Vector3.RIGHT, Vector3.BACK, R + 0.02, 0.0, TAU, n), 0.012, m, 6)
	# moyeu : flasque ronde, bossage, chapeau de palier dessous
	RemonteeKit.cylindre(g, rm, rm, 0.014, Transform3D(Basis.IDENTITY, c + Vector3(0, yb, 0)), m, 28)
	RemonteeKit.cylindre(g, R * 0.10, R * 0.10, 0.14, Transform3D(Basis.IDENTITY, c + Vector3(0, -0.01, 0)), m, 20)
	RemonteeKit.cylindre(g, R * 0.075, R * 0.075, 0.05, Transform3D(Basis.IDENTITY, c + Vector3(0, yb - 0.04, 0)), "acier", 18)
	for k in range(8):
		var ab: float = TAU * k / 8.0
		RemonteeKit.cylindre(g, 0.012, 0.012, 0.012, Transform3D(Basis.IDENTITY, c + Vector3(cos(ab), 0, sin(ab)) * R * 0.15 + Vector3(0, yb - 0.012, 0)), "acier_noir", 6)

## Arbre et bâti d'une poulie de ligne à pince fixe : ne tournent pas (tout ce qui suit _coupe_poulie).
func _bati_fixe(g: Node3D, c: Vector3, aval: bool, rayons_tkd: bool, potence: bool) -> void:
	_coupe_poulie = g.get_child_count()
	RemonteeKit.cylindre(g, 0.20, 0.20, 0.30, Transform3D(Basis.IDENTITY, c + Vector3(0, 0.38, 0)), "acier", 16)
	RemonteeKit.cylindre(g, 0.55, 0.55, 0.20, Transform3D(Basis.IDENTITY, c + Vector3(0, 0.62, 0)), "galva_pylone", 24)
	if rayons_tkd:
		# (retour suspendu : palier compact sous la suspente, dessus à 1,32 m — TeleskiGare._retour_suspendu)
		RemonteeKit.boite_en(g, Vector3(0.9, 0.6, 0.9), c + Vector3(0, 1.02, 0), "galva_pylone")
	elif not (aval and famille == "perche_debrayable"):           # (TKD : tête du fût, TeleskiGare)
		RemonteeKit.boite_en(g, Vector3(2.0, 0.9, 2.2), c + Vector3(0, 1.17, 0), "galva_pylone")
	if teleski():
		pass         # (TKD : moteur sur la charpente du départ, contrepoids au fût de l'arrivée — TeleskiGare)
	elif GareAlpha.cote(self) != "":
		pass         # (gare alpha : moteur et vérins sur son chariot ; à l'autre bout, simple renvoi)
	elif aval:
		# chariot de tension : glissières et vérin vers l'arrière de la gare
		for sx in [-0.8, 0.8]:
			RemonteeKit.poutre(g, c + Vector3(sx, 1.65, -1.8), c + Vector3(sx, 1.65, 2.6), 0.18, 0.22, "galva_pylone")
		RemonteeKit.cylindre(g, 0.09, 0.09, 1.6, Transform3D(Basis(Vector3.RIGHT, PI * 0.5), c + Vector3(0, 1.30, 1.9)), "acier", 12)
	elif not potence:
		# réducteur et moteur (retour en potence : la motrice est en bas)
		RemonteeKit.boite_en(g, Vector3(1.4, 1.0, 1.4), c + Vector3(0, 2.1, 0), "peinture_anthracite")
		RemonteeKit.cylindre(g, 0.45, 0.45, 1.6, Transform3D(Basis(Vector3.FORWARD, PI * 0.5), c + Vector3(1.4, 2.1, 0)), "peinture_anthracite", 20)


## Roue ajourée des télésièges et télécabines (photos d'une poulie de retour, 22/12/2026 : « tes poulies de demi-tour
## de TSF, TSD, TCD, tu les fais sur ce design-là ») : disque rouge épais à dix fenêtres identiques, dix rayons
## égaux bordés de deux files de boulons, gros palier sombre sous le moyeu ; la gorge garnie porte le
## câble au rayon R. (ESTIMÉ : cotes, rapportées au rayon.)
func _roue_ajouree(g: Node3D, c: Vector3, R: float) -> void:
	var m: String = "rouge_poulie"
	var rc: float = diametre_cable * 0.0005
	var n: int = 72
	# gorge : garniture sous le câble, joues plus basses que lui (le câble reste visible dans le demi-tour)
	RemonteeKit.tube(g, RemonteeKit.arc(c, Vector3.RIGHT, Vector3.BACK, R - rc - 0.03, 0.0, TAU, n), 0.03, "caoutchouc", 8)
	for dy in [-1.0, 1.0]:
		RemonteeKit.tube(g, RemonteeKit.arc(c + Vector3(0, dy * (rc + 0.022), 0), Vector3.RIGHT, Vector3.BACK,
			R - 0.012, 0.0, TAU, n), 0.018, m, 6)
	var re: float = R - 0.055
	RemonteeKit.roue_ajouree(g, re, 0.16, Transform3D(Basis.IDENTITY, c), m)
	# filet de la couronne, dessous
	RemonteeKit.tube(g, RemonteeKit.arc(c + Vector3(0, -0.08, 0), Vector3.RIGHT, Vector3.BACK, re * 0.93, 0.0, TAU, n), 0.012, m, 5)
	# boulons : une file le long de chaque bord des dix rayons (dessous seulement, le dessus est sous le bâti)
	var tb: Vector3 = Vector3(0.045, 0.02, 0.045)
	for k in range(RemonteeKit.N_RAYONS_ROUE):
		var a: float = TAU * k / float(RemonteeKit.N_RAYONS_ROUE)
		var d3: Vector3 = Vector3(cos(a), 0, sin(a))
		var t3: Vector3 = Vector3(-sin(a), 0, cos(a))
		for sx in [-1.0, 1.0]:
			for i in range(6):
				RemonteeKit.boite(g, tb, Transform3D(Basis(Vector3.UP, -a),
					c + d3 * re * (0.34 + 0.088 * i) + t3 * sx * re * 0.042 + Vector3(0, -0.088, 0)), m)
	# moyeu : bossage rouge, palier sombre et son chapeau en dessous
	RemonteeKit.cylindre(g, re * 0.20, re * 0.20, 0.24, Transform3D(Basis.IDENTITY, c), m, 24)
	RemonteeKit.cylindre(g, re * 0.115, re * 0.125, 0.20, Transform3D(Basis.IDENTITY, c + Vector3(0, -0.20, 0)), "peinture_anthracite", 24)
	RemonteeKit.cylindre(g, re * 0.075, re * 0.085, 0.07, Transform3D(Basis.IDENTITY, c + Vector3(0, -0.33, 0)), "acier_noir", 18)


func _poulie_ajouree(g: Node3D, c: Vector3, R: float, aval: bool) -> void:
	if GareTsfRenvoi.ici(self, aval):
		GareTsfRenvoi.roue(self, g, c, R)
		return
	_roue_ajouree(g, c, R)
	_bati_fixe(g, c, aval, false, not aval and retour_en_potence())


## Jante d'une poulie de demi-tour autour du câble enroulé au rayon R (rayon du câble ~2,4 cm) : garniture de
## caoutchouc au fond de la gorge, juste sous le câble, joues de part et d'autre dont le bord reste 1 cm sous le
## dessus du câble, et bandeau de jante plus à l'intérieur.
func _gorge_poulie(g: Node3D, c: Vector3, R: float, m: String, n: int) -> void:
	var rc: float = diametre_cable * 0.0005
	RemonteeKit.tube(g, RemonteeKit.arc(c, Vector3.RIGHT, Vector3.BACK, R - rc - 0.03, 0.0, TAU, n), 0.03, "caoutchouc", 8)
	for dy in [-1.0, 1.0]:
		RemonteeKit.tube(g, RemonteeKit.arc(c + Vector3(0, dy * (rc + 0.022), 0), Vector3.RIGHT, Vector3.BACK,
			R - 0.012, 0.0, TAU, n), 0.018, m, 6)
	RemonteeKit.cylindre(g, R - 0.06, R - 0.06, 0.13, Transform3D(Basis.IDENTITY, c), m, n)


## Roue de demi-tour d'un téléski débrayable (photos d'une tête motrice et d'un retour à contrepoids, 12/2026) : roue
## légère en tôle — jante à gorge garnie de noir, couronne plate, seize rayons en fers plats groupés par deux en V
## depuis un disque central nervuré, moyeu cylindrique dessous. (ESTIMÉ : cotes, rapportées au rayon.)
func _roue_tkd(g: Node3D, c: Vector3, R: float, m: String) -> void:
	var rc: float = diametre_cable * 0.0005
	var n: int = 48
	# gorge : garniture sous le câble, joues plus basses que lui
	RemonteeKit.tube(g, RemonteeKit.arc(c, Vector3.RIGHT, Vector3.BACK, R - rc - 0.025, 0.0, TAU, n), 0.025, "caoutchouc", 8)
	for dy in [-1.0, 1.0]:
		RemonteeKit.tube(g, RemonteeKit.arc(c + Vector3(0, dy * (rc + 0.018), 0), Vector3.RIGHT, Vector3.BACK,
			R - 0.010, 0.0, TAU, n), 0.014, m, 6)
	var yb: float = -0.045                   # plan des rayons, sous la gorge
	var rj: float = R - 0.05                 # âme de la jante
	var lc: float = R * 0.09                 # largeur de la couronne plate
	for k in range(n):
		var a0: float = TAU * k / n
		var a1: float = TAU * (k + 1) / n
		var u0: Vector3 = Vector3(cos(a0), 0, sin(a0))
		var u1: Vector3 = Vector3(cos(a1), 0, sin(a1))
		RemonteeKit.poutre(g, c + u0 * rj, c + u1 * rj, 0.014, 0.10, m)
		RemonteeKit.poutre(g, c + u0 * (rj - lc * 0.5) + Vector3(0, yb, 0), c + u1 * (rj - lc * 0.5) + Vector3(0, yb, 0), lc, 0.010, m)
	# disque central et ses nervures
	var rd: float = R * 0.33
	RemonteeKit.cylindre(g, rd, rd, 0.010, Transform3D(Basis.IDENTITY, c + Vector3(0, yb, 0)), m, 32)
	for k in range(16):
		var a: float = TAU * k / 16.0
		var d3: Vector3 = Vector3(cos(a), 0, sin(a))
		RemonteeKit.poutre(g, c + d3 * R * 0.13 + Vector3(0, yb - 0.018, 0), c + d3 * rd + Vector3(0, yb - 0.018, 0), 0.010, 0.030, m)
	# huit paires de fers plats en V, du bord du disque à la couronne
	for k in range(8):
		var a2: float = TAU * (k + 0.5) / 8.0
		var p_in: Vector3 = c + Vector3(cos(a2), 0, sin(a2)) * (rd - 0.03) + Vector3(0, yb, 0)
		for sg in [-1.0, 1.0]:
			var a3: float = a2 + sg * TAU / 32.0
			RemonteeKit.poutre(g, p_in, c + Vector3(cos(a3), 0, sin(a3)) * (rj - lc * 0.5) + Vector3(0, yb, 0), 0.050, 0.010, m)
	# moyeu : bossage dessus, palier cylindrique dessous
	RemonteeKit.cylindre(g, R * 0.15, R * 0.15, 0.10, Transform3D(Basis.IDENTITY, c), m, 20)
	RemonteeKit.cylindre(g, R * 0.12, R * 0.12, 0.12, Transform3D(Basis.IDENTITY, c + Vector3(0, yb - 0.07, 0)), "galva", 20)


## Poulies des TKD selon le constructeur (photos RM.net) : Montaval bleue (Signal), Ingélo rouge (3000),
## Montaz-Mautino blanche (Pays Désert, Combe Folle), les autres blanches, comme sur les photos de 12/2026.
func _couleur_poulie_tkd() -> String:
	if not teleski():
		return "peinture_anthracite"
	var c: String = constructeur.to_lower()
	if c.contains("montaval"):
		return "bleu_doppelmayr"
	if c.contains("ingélo") or c.contains("ingelo"):
		return "rouge_val"
	if c.contains("montaz"):
		return "blanc_plaque"
	return "blanc_plaque"          # (constructeur inconnu : la roue blanche des photos de 12/2026)


## Poulie d'une gare DÉBRAYABLE (retour d'utilisateur, 22/10/2026 : la roue à rayons
## « c'est pour un TS à pince fixe ») : disque plein en deux flasques soudées
## avec trous d'allègement, jante à gorge garnie, gros moyeu, enfermée sous
## la charpente de la gare sur son bâti (chariot de tension en aval,
## réducteur et moteur en amont) — les pinces débrayées passent en dehors,
## sur le rail.
func _poulie_debrayable(g: Node3D, c: Vector3, R: float, aval: bool) -> void:
	if not teleski():
		_roue_ajouree(g, c, R)
		_bati_debrayable(g, c, aval)
		return
	var m: String = _couleur_poulie_tkd()
	_gorge_poulie(g, c, R, m, 56)
	for dy in [-0.10, 0.10]:
		RemonteeKit.cylindre(g, R - 0.10, R - 0.30, 0.02, Transform3D(Basis.IDENTITY, c + Vector3(0, dy * 1.4, 0)), m, 56)
	# trous d'allègement (deux couronnes), vus comme des disques sombres sur les flasques
	for couronne in [[0.62, 10, 0.32], [0.36, 6, 0.20]]:
		for k in range(int(couronne[1])):
			var a: float = TAU * (k + 0.5) / float(couronne[1])
			var q: Vector3 = c + Vector3(cos(a), 0, sin(a)) * R * float(couronne[0])
			for dy2 in [-0.155, 0.155]:
				RemonteeKit.cylindre(g, couronne[2], couronne[2], 0.006, Transform3D(Basis.IDENTITY, q + Vector3(0, dy2, 0)), "noir_mat", 18)
	RemonteeKit.cylindre(g, 0.50, 0.50, 0.46, Transform3D(Basis.IDENTITY, c), m, 24)
	for k in range(12):
		var a2: float = TAU * k / 12.0
		RemonteeKit.cylindre(g, 0.025, 0.025, 0.50, Transform3D(Basis.IDENTITY, c + Vector3(cos(a2), 0, sin(a2)) * 0.40), "acier", 6)
	_bati_debrayable(g, c, aval)


## Arbre et bâti d'une poulie de gare débrayable : ne tournent pas (tout ce qui suit _coupe_poulie).
func _bati_debrayable(g: Node3D, c: Vector3, aval: bool) -> void:
	_coupe_poulie = g.get_child_count()
	RemonteeKit.cylindre(g, 0.20, 0.20, 0.30, Transform3D(Basis.IDENTITY, c + Vector3(0, 0.38, 0)), "acier", 16)
	if not (famille == "perche_debrayable" and aval):       # (TKD au départ : réducteur posé sur la roue — TeleskiGare)
		RemonteeKit.boite_en(g, Vector3(1.8, 0.7, 2.0), c + Vector3(0, 0.88, 0), "galva_pylone")
	# entraînement (réglage « entrainement », outils/completer_station.py) : « cardan_aval » / « cardan_amont » quand la
	# fiche met motrice et tension dans la même gare et que l'appareil date d'avant 2010 (ESTIMÉ : entraînements directs
	# fréquents ensuite) — la poulie motrice est portée par le chariot de tension, le réducteur reste fixe au sol et lui
	# transmet le couple par un arbre vertical à cardans (photos de la gare amont de Super-Morzine, 15/12/2026) ; l'autre
	# gare n'a qu'un retour simple. Sans réglage : motrice en amont (réducteur sur la poulie), tension en aval.
	var entr: String = String(reglage("entrainement", ""))
	var ici: String = "cardan_" + ("aval" if aval else "amont")
	if teleski():
		pass         # (TKD : moteur sur la charpente du départ, contrepoids au fût de l'arrivée — TeleskiGare)
	elif entr.begins_with("cardan_") and entr != ici:
		pass         # retour simple
	elif aval or entr == ici:
		for sx in [-0.8, 0.8]:
			RemonteeKit.poutre(g, c + Vector3(sx, 1.30, -1.6), c + Vector3(sx, 1.30, 2.6), 0.18, 0.22, "galva_pylone")
		RemonteeKit.cylindre(g, 0.09, 0.09, 1.6, Transform3D(Basis(Vector3.RIGHT, PI * 0.5), c + Vector3(0, 1.0, 1.9)), "acier", 12)
		if entr == ici:
			# socle et réducteur bleus au sol, à 1,3 m du moyeu en travers de la ligne (hors du pilier central, en deçà
			# des caisses qui tournent à ~1,9 m de l'axe) ; arbre incliné du réducteur au moyeu, un cardan à chaque bout
			# (ESTIMÉ : cotes ; c est le centre de la roue, le sol de la gare — niveau du quai — est H_CABLE_GARE plus bas)
			var q_red: Vector3 = Vector3(c.x + 1.3, c.y - H_CABLE_GARE, c.z)
			RemonteeKit.boite_en(g, Vector3(0.8, 0.40, 0.8), q_red + Vector3(0, 0.20, 0), "bleu_reducteur")
			RemonteeKit.boite_en(g, Vector3(0.6, 0.70, 0.6), q_red + Vector3(0, 0.75, 0), "bleu_reducteur")
			var j0: Vector3 = q_red + Vector3(0, 1.25, 0)
			var j1: Vector3 = Vector3(c.x, c.y - 0.35, c.z)
			if j1.y - j0.y > 0.8:
				RemonteeKit.barre(g, j0, j1, 0.07, "acier", 10)
				for j in [j0, j1]:
					RemonteeKit.boite_en(g, Vector3(0.24, 0.16, 0.24), j, "bleu_reducteur")
	else:
		RemonteeKit.boite_en(g, Vector3(1.4, 0.9, 1.4), c + Vector3(0, 1.68, 0), "peinture_anthracite")
		RemonteeKit.cylindre(g, 0.42, 0.42, 1.5, Transform3D(Basis(Vector3.FORWARD, PI * 0.5), c + Vector3(1.3, 1.68, 0)), "peinture_anthracite", 20)


# --- lanceurs : rail et pneus -----------------------------------------------------

var _pneus: Array = []      # [nœud, abscisse sur la boucle, base au repos, angle]
const R_PNEU: float = 0.21


## Dehors de la boucle (horizontal) à l'abscisse s : en ligne droite le
## côté du brin, sur la poulie la direction radiale.
func _dehors(s: float) -> Vector3:
	var p: Vector3 = _point_cable(s)[0]
	var L: float = longueur_h()
	for z in [[l_gare, true], [-L - l_gare, false]]:
		var zc: float = z[0]
		var dans_tour: bool = (p.z > zc) if z[1] else (p.z < zc)
		if dans_tour and absf(p.z - zc) < voie:
			var r: Vector3 = Vector3(p.x, 0, p.z - zc)
			if r.length() > 0.01:
				return r.normalized()
	return Vector3(signf(p.x) if p.x != 0.0 else 1.0, 0, 0)


## Rail des pinces débrayées et lanceur de pneus au-dessus, sur toute la
## zone de gare (lanceurs, demi-tour, partie lente). Chaque pneu tourne à
## la vitesse du véhicule à SA position : rapides à l'entrée, lents au
## milieu, rapides à la sortie (retour d'utilisateur, 22/10/2026).
## Ouverture de la pince à x m de l'entrée d'une zone de gare de longueur
## l : le rail d'ouverture appuie progressivement sur le galet du levier
## sur les L_OUVERTURE premiers mètres (la pince lâche le câble au début de
## la décélération), et le relâche de même à la sortie.
const L_OUVERTURE: float = 2.5
const L_REFERMETURE: float = 1.0


func ouverture_pince(x: float, l: float) -> float:
	if fixe():
		return 0.0
	# (retour d'utilisateur, 03/11/2026) à chaque bout du lanceur : le rail comprime les
	# ressorts jusqu'au débrayage, puis sa pente s'inverse, plus raide, et le mors se
	# referme à vide. Rien le long du quai.
	var u: float = minf(x, l - x)
	return smoothstep(0.0, L_OUVERTURE, u) * (1.0 - smoothstep(L_OUVERTURE, L_OUVERTURE + L_REFERMETURE, u))


## Centre de la roue au sommet des ressorts (repère de la pince) pour une ouverture t.
static func galet_a108(t: float) -> Vector2:
	return PinceCable.galet(t)


## Rails, cames et guide propres à la pince des télécabines œuf ; null pour toutes les autres lignes.
var _gare_oeuf: GareOeuf = null
var _gare_oeuf_vu: bool = false


func gare_oeuf() -> GareOeuf:
	if not _gare_oeuf_vu:
		_gare_oeuf_vu = true
		if not fixe() and not teleski() and not tricable() and not vaetvient() and not pulsee() and PinceCable.ligne_oeuf(self) \
				and PinceCable.geo_ligne(self).has("z_leviers"):
			_gare_oeuf = GareOeuf.new(self)
	return _gare_oeuf


## Rail d'ouverture des pinces : un fer plat au-dessus de la roue, à chaque bout du lanceur
## seulement : pente descendante (la roue descend, les ressorts se compriment, le mors
## s'ouvre), compression maximale au débrayage, puis pente inverse plus raide (le mors se
## referme à vide). Suspendu au carénage.
func _rail_ouverture(aval: bool) -> void:
	if gare_oeuf() != null:
		gare_oeuf().dessiner(aval)
		return
	var s0: float = s_gare(aval, 0.0)
	var l: float = longueur_zone(aval)
	var r_node: Node3D = Node3D.new()
	r_node.name = "RailOuverture" + ("Aval" if aval else "Amont")
	_enfant(r_node)
	var y_toit: float = terrain(0.0 if aval else longueur_h()) + H_CABLE_GARE + Y_CAPOT
	# seulement aux deux bouts du lanceur, de part et d'autre du point de débrayage
	var bout: float = L_OUVERTURE + L_REFERMETURE + 0.4
	var gp: Dictionary = PinceCable.geo_ligne(self)      # (gabarit des pinces de la famille)
	var sortie: PackedVector3Array = PackedVector3Array()
	for tr in [[-0.8, bout], [l - bout, l + 0.8]]:
		var pts: PackedVector3Array = PackedVector3Array()
		var x: float = tr[0]
		while x <= float(tr[1]) + 0.001:
			var p: Vector3 = point(s0 + x)[0]
			var o: Vector3 = _dehors(s0 + x)
			var gl: Vector2 = PinceCable.galet(ouverture_pince(clampf(x, 0.0, l), l), gp)
			pts.append(p + o * gl.x + Vector3(0, gl.y + float(gp.get("r_roue", VehiculeRemontee.A108_R_ROUE)) + 0.024, 0))
			x += 0.2
		RemonteeKit.tube(r_node, pts, 0.022, "acier", 6)
		for k in [0, pts.size() / 2, pts.size() - 1]:
			RemonteeKit.barre(r_node, pts[k], Vector3(pts[k].x, y_toit, pts[k].z), 0.018, "galva_pylone", 6)
		sortie = pts
	# contrôle de serrage à la sortie (x de l à l + 0,8 : pince refermée, galet au contact)
	PinceCable.rampe_controle(r_node, sortie.slice(sortie.size() - 5), y_toit)
	MeshMerge.merge(r_node, [], "Rail")


## 3S : rail de débrayage et d'embrayage de la pince (retour d'utilisateur du 06/11/2026 : « comme sur les TSD
## et les TCD »). Fer plat au-dessus de la paire de galets d'ouverture de la pince (côté intérieur de la boucle,
## voir VehiculeRemontee._chariot_3s), à chaque bout du lanceur : à 6 cm au-dessus d'eux pince fermée, posé sur
## eux pince ouverte. Cotes de la pince estimées sur photo ; le tracé du rail suit celui des véhicules en gare.
func _rail_ouverture_3s(aval: bool) -> void:
	var s0: float = s_gare(aval, 0.0)
	var l: float = longueur_zone(aval)
	var r_node: Node3D = Node3D.new()
	r_node.name = "RailOuverture" + ("Aval" if aval else "Amont")
	_enfant(r_node)
	var bout: float = L_OUVERTURE + L_REFERMETURE + 0.4
	# galets d'ouverture dans le repère du véhicule (VehiculeRemontee : pied + ressort, puis −0,07 / +0,02),
	# dessus des galets (rayon 0,09) et demi-épaisseur du fer
	var gx: float = -0.915
	var gy: float = 0.155 + 0.09 + 0.022
	var modele: bool = true          # (rail de Chariot3S, chariot du modèle ou dessiné : mêmes leviers)
	for tr in [[-0.8, bout], [l - bout, l + 0.8]]:
		var pts: PackedVector3Array = PackedVector3Array()
		var haut: Array = []
		var dehors: Array = []
		var x: float = tr[0]
		while x <= float(tr[1]) + 0.001:
			var p: Vector3 = point(s0 + x)[0]
			var dirh: Vector3 = (point(s0 + x + 1.5)[0] as Vector3) - (point(s0 + x - 1.5)[0] as Vector3)
			dirh.y = 0.0
			if dirh.length() < 0.001:
				dirh = Vector3.FORWARD
			var b: Basis = Basis.looking_at(dirh.normalized(), Vector3.UP)
			if not sens_droite:
				b = b * Basis.from_scale(Vector3(-1, 1, 1))
			var ouv: float = ouverture_pince(clampf(x, 0.0, l), l)
			if modele:
				# (chariot du modèle : lame entre le galet haut et le galet bas des leviers, Chariot3S.rail)
				var rl: Array = Chariot3S.rail(ouv)
				pts.append(p + b * Vector3(rl[0], rl[1], 0))
				haut.append(rl[2])
				dehors.append(b * Vector3(-1, 0, 0))
			else:
				pts.append(p + b * Vector3(gx, gy + 0.06 * (1.0 - ouv), 0))
			x += 0.2
		if modele:
			for k in range(pts.size() - 1):
				RemonteeKit.poutre(r_node, pts[k], pts[k + 1], Chariot3S.L_RAIL, (float(haut[k]) + float(haut[k + 1])) * 0.5, "acier")
			# consoles : de la lame vers le dehors, entre les galets, puis montant
			for k in [0, pts.size() / 2, pts.size() - 1]:
				var c: Vector3 = pts[k] + (dehors[k] as Vector3) * 0.22
				RemonteeKit.barre(r_node, pts[k], c, 0.018, "galva_pylone", 6)
				RemonteeKit.barre(r_node, c, c + Vector3(0, 0.9, 0), 0.018, "galva_pylone", 6)
		else:
			RemonteeKit.tube(r_node, pts, 0.022, "acier", 6)
			for k in [0, pts.size() / 2, pts.size() - 1]:
				RemonteeKit.barre(r_node, pts[k], pts[k] + Vector3(0, 0.9, 0), 0.018, "galva_pylone", 6)
	MeshMerge.merge(r_node, [], "Rail")


## Guide évasé à chaque entrée et sortie de gare d'un débrayable : le roulement de la tige y entre, le jeu se
## referme, et le balancement latéral est rendu à zéro avant le débrayage. Longueur et jeux : estimations, faute
## de cote constructeur ; seul le principe (entrée évasée qui se resserre) est celui des guides réels.
const GUIDE_L: float = 4.0
const GUIDE_GORGE: float = 0.01
const GUIDE_OUVERT: float = 0.22


func guide_psi() -> bool:
	return not (famille.begins_with("perche") or fixe() or tricable() or vaetvient())


## Jeu vertical du roulement à `d` mètres de la gare.
func _jeu_guide(d: float) -> float:
	return lerpf(GUIDE_GORGE, GUIDE_OUVERT, smoothstep(0.5, GUIDE_L, d))


## Inclinaison latérale que le guide laisse à l'abscisse s ; INF hors du guide.
func limite_guide(s: float) -> float:
	if not guide_psi():
		return INF
	var lim: float = INF
	for z in _zones:
		var d0: float = fposmod(float(z[0]) - s, longueur_boucle)
		var d1: float = fposmod(s - float(z[1]), longueur_boucle)
		var d: float = minf(d0, d1)
		if d < GUIDE_L:
			lim = minf(lim, _jeu_guide(d) / (VehiculeRemontee.A108_X_ROULEMENT - VehiculeRemontee.A108_PIVOT.x))
	return lim


## Le joueur s'assoit (ou se lève) : la charge qu'il déplace remplace le tirage de ce véhicule.
func regler_charge(i: int, k: int, avant: bool, a_bord_ici: bool) -> void:
	if i < 0 or i >= _vehicules.size() or teleski() or vaetvient():
		return
	var v: VehiculeRemontee = _vehicules[i][0]
	v.psi0_joueur = v.psi_place(k, avant) if a_bord_ici else NAN
	if _noyau != null and _noyau.has_method("set_charge_joueur"):
		_noyau.set_charge_joueur(i if a_bord_ici else -1, v.psi0_joueur if a_bord_ici else 0.0)


func _guide_entonnoir(parent: Node3D, s_bord: float, sens: float) -> void:
	var x_t: float = VehiculeRemontee.A108_X_ROULEMENT
	var y_t: float = VehiculeRemontee.A108_PIVOT.y
	var r: float = VehiculeRemontee.A108_R_ROULEMENT
	var y_haut: float = _y_plaque() + 2.0 * R_PNEU + 0.16
	var prec_h: Vector3
	var prec_b: Vector3
	var poutre: PackedVector3Array = PackedVector3Array()
	# joue pleine côté extérieur, de la tôle haute à la tôle basse (retour d'utilisateur, 07/11/2026 : « ton entonnoir n'est
	# pas plein » — deux bandes seules laissaient voir au travers)
	var joue: SurfaceTool = SurfaceTool.new()
	joue.begin(Mesh.PRIMITIVE_TRIANGLES)
	var k: int = 0
	var n: int = int(ceil(GUIDE_L / 0.5))
	while k <= n:
		var d: float = GUIDE_L * k / n
		var s: float = fposmod(s_bord + sens * d, longueur_boucle)
		var p: Vector3 = point(s)[0]
		var o: Vector3 = _dehors(s)
		var e: float = _jeu_guide(d) + r + 0.01
		# plaques décalées vers l'extérieur : elles se rejoignent par les montants, qui passent derrière le roulement
		var c: Vector3 = p + o * (x_t + 0.02) + Vector3(0, y_t, 0)
		var h: Vector3 = c + Vector3(0, e, 0)
		var b: Vector3 = c - Vector3(0, e, 0)
		var dessus: Vector3 = p + o * _x_plaque() + Vector3(0, y_haut, 0)
		poutre.append(dessus)
		if k > 0:
			RemonteeKit.poutre(parent, prec_h, h, 0.18, 0.012, "acier")
			RemonteeKit.poutre(parent, prec_b, b, 0.18, 0.012, "acier")
			var ox: Vector3 = o * 0.11
			var q: Array = [prec_h + ox, h + ox, b + ox, prec_b + ox]
			for face in [[0, 1, 2, 0, 2, 3, o], [0, 2, 1, 0, 3, 2, -o]]:
				joue.set_normal(face[6])
				for t in range(6):
					joue.add_vertex(q[face[t]])
		if k % 4 == 0:
			RemonteeKit.barre(parent, b + o * 0.07, h + o * 0.07, 0.014, "acier", 6)
			RemonteeKit.barre(parent, h, dessus, 0.025, "galva_pylone", 6)
		prec_h = h
		prec_b = b
		k += 1
	var mj: MeshInstance3D = MeshInstance3D.new()
	mj.name = "JoueEntonnoir"
	# (tableaux gardés : la fusion des rails les relisait sur la carte, ~32 ms de blocage du fil principal)
	var aj: Array = joue.commit_to_arrays()
	var mjm: ArrayMesh = ArrayMesh.new()
	mjm.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, aj)
	MeshMerge.retenir(mjm, 0, aj)
	mj.mesh = mjm
	mj.material_override = RemonteeKit.mat("acier")
	parent.add_child(mj)
	RemonteeKit.tube(parent, poutre, 0.07, "galva_pylone", 6)


## Appui des pneus du lanceur (repère du véhicule : dehors, haut) : la
## plaque de friction de la pince ; au 3S, le dessus du chariot.
func _x_plaque() -> float:
	if tricable():
		return Chariot3S.CREMAILLERE_M.x * Chariot3S.S if Chariot3S.existe() else 0.0      # (crémaillère extérieure du modèle)
	return float(PinceCable.geo_ligne(self).get("x_plaque", VehiculeRemontee.A108_X_PATIN))


func _y_plaque() -> float:
	if tricable():
		return Chariot3S.y_galet() + Chariot3S.CREMAILLERE_M.y * Chariot3S.S if Chariot3S.existe() else 0.46
	return float(PinceCable.geo_ligne(self).get("y_plaque", VehiculeRemontee.A108_Y_PATIN))


func _lanceurs() -> void:
	_pneus.clear()
	if famille.begins_with("perche") or fixe():
		return
	var gp: Dictionary = PinceCable.geo_ligne(self)
	var y_rail: float = float(gp.get("y_galet", VehiculeRemontee.A108_Y_GALET)) - float(gp.get("r_galet", VehiculeRemontee.A108_R_GALET)) - 0.047
	var x_rail: float = float(gp.get("x_galet", VehiculeRemontee.A108_X_GALET))
	if tricable():
		# les galets du chariot quittent les porteurs pour un rail de même voie, à la même hauteur
		y_rail = 0.0
		x_rail = VehiculeRemontee.E_PORTEURS_3S * 0.5
	if pulsee() and not tricable():
		await _rail_pulse()
		return
	for aval in [true, false]:
		var s0: float = s_gare(aval, 0.0)
		var l: float = longueur_zone(aval)
		var rail: PackedVector3Array = PackedVector3Array()
		var poutre_haut: PackedVector3Array = PackedVector3Array()
		var x: float = -1.0
		while x <= l + 1.0:
			var s: float = s0 + x
			var p: Vector3 = point(s)[0]
			var o: Vector3 = _dehors(s)
			rail.append(p + o * x_rail + Vector3(0, y_rail, 0))
			poutre_haut.append(p + o * _x_plaque() + Vector3(0, _y_plaque() + 2.0 * R_PNEU + 0.16, 0))
			x += 0.5
		var r_node: Node3D = Node3D.new()
		r_node.name = "Rail" + ("Aval" if aval else "Amont")
		_enfant(r_node)
		if gare_oeuf() == null:
			RemonteeKit.tube(r_node, rail, 0.03 if tricable() else 0.045, "acier", 6)
		if tricable():
			var rail2: PackedVector3Array = PackedVector3Array()
			var ame1: PackedVector3Array = PackedVector3Array()
			var ame2: PackedVector3Array = PackedVector3Array()
			for q in range(rail.size()):
				var s3: float = s0 - 1.0 + 0.5 * q
				rail2.append(rail[q] - _dehors(s3) * 2.0 * x_rail)
				ame1.append(rail[q] + Vector3(0, -0.075, 0))
				ame2.append(rail2[q] + Vector3(0, -0.075, 0))
			RemonteeKit.tube(r_node, rail2, 0.03, "acier", 6)
			# la couronne rouge qui porte le rail
			var m_ame: String = Habillage3S.charpente(String(reglage("style_gare", "")))
			RemonteeKit.tube(r_node, ame1, 0.05, m_ame, 4)
			RemonteeKit.tube(r_node, ame2, 0.05, m_ame, 4)
		RemonteeKit.tube(r_node, poutre_haut, 0.07, "galva_pylone", 6)
		# suspentes du lanceur à la charpente, tous les 3 m
		var k: int = 0
		while k < poutre_haut.size():
			var l_s: float = Y_CAPOT - (_y_plaque() + 2.0 * R_PNEU + 0.16)
			if not _sous_cable_funitel(poutre_haut[k], aval):
				RemonteeKit.barre(r_node, poutre_haut[k], poutre_haut[k] + Vector3(0, l_s, 0), 0.035, "galva_pylone", 6)
			k += 6
		if guide_psi() and gare_oeuf() == null:
			await _pause("lanceurs : rails")
			_guide_entonnoir(r_node, s0, -1.0)
			_guide_entonnoir(r_node, s0 + l, 1.0)
		await _pause("lanceurs : rails")
		MeshMerge.merge(r_node, [], "Rail")
		await _pause("lanceurs : fusion des rails")
		# pneus au pas de 0,62 m
		var fourches: Node3D = Node3D.new()
		fourches.name = "Fourches"
		_enfant(fourches)
		var pneus_zone: Array = []
		x = 0.3
		while x < l - 0.3:
			if gare_oeuf() != null and x > l_gare and x < l - l_gare:
				x += 0.62
				continue          # (œufs : demi-tour à chaîne, GareOeuf)
			var s2: float = s0 + x
			var pt: Array = point(s2)
			var p2: Vector3 = pt[0]
			var o2: Vector3 = _dehors(s2)
			var t2: Vector3 = (pt[1] as Vector3)
			t2.y = 0.0
			t2 = t2.normalized()
			var c: Vector3 = p2 + o2 * _x_plaque() + Vector3(0, _y_plaque() + R_PNEU, 0)
			# axe du pneu = dehors (horizontal, en travers) ; il tourne dans le plan vertical de la marche
			var base: Basis = Basis(t2, o2, t2.cross(o2)).orthonormalized()
			var pn: Node3D = Node3D.new()
			pn.transform = Transform3D(base, c)
			_enfant(pn)
			if not MeshMerge.poser_partage(pn, "pneu"):
				RemonteeKit.cylindre(pn, R_PNEU, R_PNEU, 0.10, Transform3D.IDENTITY, "caoutchouc", 18)
				RemonteeKit.cylindre(pn, 0.12, 0.12, 0.16, Transform3D.IDENTITY, "galva_pylone", 12)
				for b in range(5):
					var a2: float = TAU * b / 5.0
					RemonteeKit.cylindre(pn, 0.012, 0.012, 0.17, Transform3D(Basis.IDENTITY, Vector3(cos(a2) * 0.08, 0, sin(a2) * 0.08)), "acier_noir", 6)
			# fourche : deux flasques jusqu'à la poutre haute
			for sy in [-0.09, 0.09]:
				RemonteeKit.poutre(fourches, c + o2 * sy, c + o2 * sy + Vector3(0, R_PNEU + 0.16, 0), 0.05, 0.012, "galva_pylone", o2)
			MeshMerge.fusion_partagee(pn, "Pneu")
			_pneus.append([pn, s2, base, 0.0])
			pn.set_meta("pneu_tourne", true)
			pneus_zone.append(pn)
			x += 0.62
			await _pause("lanceurs")
		# (un appel par fourche et par pièce de pneu sinon : 600 appels de près d'une gare, relevés du 04/11/2026)
		MeshMerge.merge(fourches, [], "Fourches")
		await _pause("lanceurs : fourches")
		_pneus_fixes(pneus_zone, aval)
		await _pause("lanceurs : pneus fixes")


## Marche pulsée : en gare, les deux galets du chariot (chariot_pulse) roulent sur un rail de demi-tour jaune, dans le
## prolongement du porteur (même hauteur au-dessus du tracteur), suspendu à la charpente ; ni pneus ni convoyeur.
func _rail_pulse() -> void:
	for aval in [true, false]:
		var s0: float = s_gare(aval, 0.0)
		var l: float = longueur_zone(aval)
		var rail: PackedVector3Array = PackedVector3Array()
		var x: float = -1.0
		while x <= l + 1.0:
			rail.append(point(s0 + x)[0] + Vector3(0, DY_PORTEUR_PULSE, 0))
			x += 0.5
		var r_node: Node3D = Node3D.new()
		r_node.name = "Rail" + ("Aval" if aval else "Amont")
		_enfant(r_node)
		RemonteeKit.tube(r_node, rail, 0.05, "jaune_poulie", 8)
		# suspentes du rail à la charpente, tous les 3 m, côté extérieur (les cabines passent dessous, le chariot dessus)
		var k: int = 0
		while k < rail.size():
			var o: Vector3 = _dehors(s0 - 1.0 + 0.5 * k)
			var pied: Vector3 = rail[k] + o * 0.12
			RemonteeKit.barre(r_node, rail[k], pied, 0.03, "jaune_poulie", 6)
			RemonteeKit.barre(r_node, pied, pied + Vector3(0, maxf(Y_CAPOT - DY_PORTEUR_PULSE, 0.5), 0), 0.035, "galva_pylone", 6)
			k += 6
		await _pause("rail de demi-tour")
		MeshMerge.merge(r_node, [], "Rail")
		await _pause("rail de demi-tour : fusion")


## Pneus d'un lanceur en MultiMesh, un appel par pièce. PC : immobiles, de plus loin qu'on ne les voit
## tourner. PWA : les seuls dessinés ; ils tournent à moins de PNEUS_JUSQUA (_pneus_mm).
func _pneus_fixes(pneus: Array, aval: bool) -> void:
	if pneus.is_empty():
		return
	var web: bool = OS.has_feature("web")
	var pieces: Array = (pneus[0] as Node).find_children("*", "MeshInstance3D", true, false)
	var mms: Array = []
	var rels: Array = []
	for k in range(pieces.size()):
		var mi0: MeshInstance3D = pieces[k]
		var mm: MultiMesh = MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = mi0.mesh
		mm.instance_count = pneus.size()
		var rel: Transform3D = mi0.transform
		for i in range(pneus.size()):
			mm.set_instance_transform(i, (pneus[i] as Node3D).transform * rel)
		var mmi: MultiMeshInstance3D = MultiMeshInstance3D.new()
		mmi.name = "PneusFixes"
		mmi.multimesh = mm
		mmi.material_override = mi0.material_override
		mmi.cast_shadow = mi0.cast_shadow
		mmi.layers = mi0.layers
		if not web:
			mmi.visibility_range_begin = PNEUS_JUSQUA
		_enfant(mmi)
		mms.append(mm)
		rels.append(rel)
	if web:
		var fin: int = _pneus.size()
		_pn_lots.append([aval, mms, rels, _pneus.slice(fin - pneus.size(), fin)])
		for pn in pneus:
			(pn as Node3D).visible = false


var _pn_lots: Array = []                # PWA : [gare aval ?, MultiMesh, transformations relatives, pneus]


## PWA : la rotation des pneus d'une gare proche va dans leurs MultiMesh.
func _pneus_mm(pres_aval: bool, pres_amont: bool) -> void:
	for lot in _pn_lots:
		if not (pres_aval if lot[0] else pres_amont):
			continue
		var pneus: Array = lot[3]
		var buf: PackedFloat32Array = PackedFloat32Array()
		buf.resize(pneus.size() * 12)
		var rel0: Variant = null
		for k in range((lot[1] as Array).size()):
			var rel: Transform3D = lot[2][k]
			if rel0 != null and rel.is_equal_approx(rel0):
				RenderingServer.multimesh_set_buffer((lot[1][k] as MultiMesh).get_rid(), buf)
				continue
			rel0 = rel
			var o: int = 0
			for e in pneus:
				var x: Transform3D = Transform3D((e[2] as Basis) * Basis(Vector3.UP, e[3]), (e[0] as Node3D).position) * rel
				buf[o] = x.basis.x.x
				buf[o + 1] = x.basis.y.x
				buf[o + 2] = x.basis.z.x
				buf[o + 3] = x.origin.x
				buf[o + 4] = x.basis.x.y
				buf[o + 5] = x.basis.y.y
				buf[o + 6] = x.basis.z.y
				buf[o + 7] = x.origin.y
				buf[o + 8] = x.basis.x.z
				buf[o + 9] = x.basis.y.z
				buf[o + 10] = x.basis.z.z
				buf[o + 11] = x.origin.z
				o += 12
			RenderingServer.multimesh_set_buffer((lot[1][k] as MultiMesh).get_rid(), buf)


## Détails de gare visibles (posé par RemonteesDomaine : moins de 250 m).
var details_visibles: bool = true
## Point de vue (repère de la ligne) pour le niveau de détail des véhicules.
var point_vue: Vector3 = Vector3.ZERO
var vue_active: bool = false
var _tour: int = 0
var _corps_proche: bool = true
## Corps de collision des véhicules à jour (posé par RemonteesDomaine : ligne
## à moins de 120 m) ; sinon ils sont retirés de la physique.
var collisions_actives: bool = true:
	set(v):
		if v == collisions_actives:
			return
		collisions_actives = v
		# (seulement les véhicules dessinés en entier : un véhicule allégé — VehiculesLod, PWA — n'est plus posé par
		# _placer, son corps restait où il était, invisible, et l'on s'y cognait ; retour d'utilisateur du 19/11/2026)
		for i in range(_corps.size()):
			var c: Variant = _corps[i]
			if c != null:
				var ok: bool = v and not construction_cachee and (i >= _lod_niv.size() or _lod_niv[i] == 0)
				((c as Array)[0] as StaticBody3D).collision_layer = CollisionsJeu.COUCHE_VEHICULE if ok else 0
		if _noyau != null and _noyau.has_method("oublier_corps"):
			_noyau.oublier_corps()          # (le noyau revoit chaque corps : seuls les proches restent dans la physique)


func _tourner_pneus(delta: float) -> void:
	if not details_visibles:
		return
	# seulement aux gares à moins de PNEUS_JUSQUA du point de vue : 268 pneus
	# à Bollin, 0,7 ms par image pour des roues qu'on ne voit pas tourner de loin
	var pres_aval: bool = not vue_active or Vector2(point_vue.x, point_vue.z).length() < PNEUS_JUSQUA
	var pres_amont: bool = not vue_active or Vector2(point_vue.x, point_vue.z + longueur_h()).length() < PNEUS_JUSQUA
	if not (pres_aval or pres_amont):
		return
	var reg: float = regime()
	# (convoyeurs du jumelage : ~1,2 m/s en gare, tous d'un bloc)
	if not _pneus_conv_mm.is_empty() and reg > 0.01:
		_pneus_conv_a = fmod(_pneus_conv_a + 1.2 * reg * delta / R_PNEU, TAU)
		var rot: Basis = Basis(Vector3.UP, _pneus_conv_a)
		# (seulement la gare proche : depuis qu'il y a une MultiMesh par gare, l'autre n'a pas à tourner —
		# 0,4 à 0,6 ms par image de plus au pied de Bollin, relevé du 09/12/2026)
		for e in _pneus_conv_mm:
			if not (pres_aval if bool(e[2]) else pres_amont):
				continue
			var mm: MultiMesh = e[0]
			var idx: PackedInt32Array = e[1]
			for j in range(idx.size()):
				var xf0: Transform3D = _pneus_conv[idx[j]]
				mm.set_instance_transform(j, Transform3D(xf0.basis * rot, xf0.origin))
	if _pn_lots.is_empty() and _noyau != null and _noyau_valide() and _noyau.has_method("tourner_pneus"):
		_pneus_noyau(delta, reg, pres_aval, pres_amont)
		return
	for e in _pneus:
		if e.size() < 5:
			e.append(zone(e[1])[0] == "gare_aval")
			e.append(vitesse)
			e.append(vitesse_en(e[1]))
		if not (pres_aval if e[4] else pres_amont):
			continue
		if float(e[5]) != vitesse:
			# (vitesse_en au droit du pneu, gardée tant que la vitesse nominale
			# ne change pas : zone() refaisait une liste par pneu et par image)
			e[5] = vitesse
			e[6] = vitesse_en(e[1])
		# (le tangent de la boucle s'inverse avec le côté de la montée : le dessous du pneu doit suivre la marche)
		var w: float = float(e[6]) * reg / R_PNEU * (1.0 if sens_droite else -1.0)
		e[3] = fposmod(float(e[3]) + w * delta, TAU)
		if _pn_lots.is_empty():
			(e[0] as Node3D).transform.basis = (e[2] as Basis) * Basis(Vector3.UP, e[3])
	if not _pn_lots.is_empty():
		_pneus_mm(pres_aval, pres_amont)


## Pneus tournés par le noyau C++ (0,29 ms par image en GDScript au pied des pistes, relevé du 07/11/2026) :
## mêmes vitesses que le GDScript (vitesse_en au droit du pneu, gardée tant que la vitesse ne change pas).
var _pn_noyau: RefCounted = null
var _pn_vitesse: float = NAN


func _w_pneu(e: Array) -> float:
	return vitesse_en(e[1]) / R_PNEU * (1.0 if sens_droite else -1.0)


func _pneus_noyau(delta: float, reg: float, pres_aval: bool, pres_amont: bool) -> void:
	if _pn_noyau != _noyau or _noyau.nombre_pneus() != _pneus.size():
		var noeuds: Array = []
		var bases: Array = []
		var aval: PackedByteArray = PackedByteArray()
		var w: PackedFloat32Array = PackedFloat32Array()
		for e in _pneus:
			noeuds.append(e[0])
			bases.append(e[2])
			aval.append(1 if zone(e[1])[0] == "gare_aval" else 0)
			w.append(_w_pneu(e))
		_noyau.set_pneus(noeuds, bases, aval, w)
		_pn_noyau = _noyau
		_pn_vitesse = vitesse
	elif _pn_vitesse != vitesse:
		var w2: PackedFloat32Array = PackedFloat32Array()
		for e2 in _pneus:
			w2.append(_w_pneu(e2))
		_noyau.set_pneus_w(w2)
		_pn_vitesse = vitesse
	_noyau.tourner_pneus(delta, reg, pres_aval, pres_amont)


const V_EMBARQUEMENT_3S: float = 0.5
## Demi-dimensions intérieures (travers, long) d'une cabine, pour y entrer.
func demi_interieur() -> Vector2:
	if pulsee() and not tricable():
		# (petite cabine du pulsé : caisse réduite dans le plan)
		return Vector2(1.15 * VehiculeRemontee.ECH_CAISSE_PULSE.x, 0.80 * VehiculeRemontee.ECH_CAISSE_PULSE.z)
	if places_tc() > 0 and not tricable() and not funitel():
		# (caisse à la taille des places de la fiche)
		var e: Vector3 = VehiculeRemontee.echelle_places(places_tc())
		return Vector2(1.15 * e.x, 0.80 * e.z)
	# (funitel : même caisse que le 3S — parois à 1,50 et 1,44 m du milieu, VehiculeRemontee.formes_collision)
	return Vector2(1.30, 1.25) if tricable() or funitel() else Vector2(1.15, 0.80)


func _dessus_traverse() -> float:
	return PyloneRemontee.DESSUS_TRAVERSE_CABINE if famille.begins_with("cabine") else PyloneRemontee.DESSUS_TRAVERSE_CABLE


func _poser_pylones() -> void:
	_preparer_raccords()
	if tricable():
		await _poser_pylones_treillis()
		return
	if teleski():
		await _poser_pylones_teleski()
		return
	for i in range(pylones.size()):
		var p: Dictionary = pylones[i]
		var d: float = float(p["d"])
		var dx: float = decalage_axe(d)                       # (ligne coudée : pylône sur l'axe décalé)
		var t: float = minf(terrain(d), _sol(dx, -d))      # (fût jusqu'au sol affiché : maille à 50 m)
		var py: PyloneRemontee = PyloneRemontee.new()
		py.construit_par_la_ligne = true
		py.numero = numero_pylone(i)
		py.voie = voie
		py.sens_montee_droite = sens_droite
		# compression : galets à hauteur de la tête horizontale, le câble passe juste dessous (retour
		# d'utilisateur, 04/11/2026 : ils étaient trop haut sur le pylône)
		py.dessus_traverse = PyloneRemontee.DESSUS_TRAVERSE_COMPRESSION if _compression(p) else _dessus_traverse()
		py.hauteur = y_cable(d) - t - py.dessus_traverse
		py.matelas = _sur_une_piste(d, t)
		# (modèle des retours photo d'un utilisateur, 07/11/2026 : télécabines et télésièges, débrayables ou fixes)
		py.modele_2026 = not teleski() and not tricable() and famille != "cabine_tph" and not funitel()
		py.ecart_funitel = E_FUNITEL if funitel() else 0.0
		py.compo_montee = p.get("montee", [[8, "S"]])
		py.compo_descente = p.get("descente", [[8, "S"]])
		var e: float = 4.0
		py.pente = atan2(y_cable(d + e) - y_cable(d - e), 2.0 * e)
		# (croisement : les deux lignes partagent un fût à deux étages, droit)
		py.inclinaison = 0.0 if p.get("croisement", false) else PyloneRemontee.inclinaison_pour(py.pente)
		py.pied = _pied_pylone(d, t, py.hauteur, py.inclinaison)
		if py.pied == Vector3.ZERO:
			py.inclinaison = 0.0
		# déviation : pente côté aval − pente côté amont (> 0 : convexe)
		py.deviation = atan2(_y_chainette(d) - _y_chainette(d - e), e) - atan2(_y_chainette(d + e) - _y_chainette(d), e)
		py.position = Vector3(dx, t, -d)
		if axe_coude:
			# tourné sur la bissectrice du coude (un pylône de déviation : la traverse d'équerre aux deux portées)
			py.rotation.y = -(cap_axe(d - 2.0) + cap_axe(d + 2.0)) * 0.5
		py.name = "P%d" % (i + 1)
		# support dessiné par un édifice de la station (pylône suspendu, bâtiment-pylône) : le générique ne se voit pas
		if i in (reglage("pylones_batis", []) as Array):
			py.visible = false
		var y_t0: float = py.position.y + py.hauteur_cable()
		for brin in [true, false]:
			py.cable_repos[brin] = func(z: float) -> float:
				return y_cable(_d_calage(py, d, z, brin), brin) - y_t0
			if axe_coude:
				py.cable_lat[brin] = _lat_cable(py, d, brin)
		_enfant(py)
		# (pièces, puis fusion : 12 ms en moyenne d'un bloc par pylône, 22 au pire, relevé du 07/11/2026)
		await py.construire_par_tranches(_pause.bind("pylônes : pièces"))
		# (fusion seule : 7 ms par pylône du modèle 2026, 391 pièces — relevé du 07/11/2026)
		await MeshMerge.merge_par_tranches(py, py.mobiles, "Pylone", _garder_pylones(), _pause.bind("pylônes : fusion"))
		await _pause("pylônes : fusion")
		_pylone_lod(py)
		await _pause("pylônes : allégé")
		for m in py.mobiles:
			MeshMerge.fusion_partagee(m, "Paire")
		_pyl.append([py, d])
		await _pause("pylônes")
	_pyl_reconstruire()
	# batteries de galets aux nez des gares (le câble y change de pente)
	for aval in [true, false]:
		_batterie_gare(aval)
		await _pause("batteries des gares")


## Pied du fût incliné (repère du pylône) : là où son axe, passant par la tête, touche le
## sol réel (le profil de la ligne s'en écarte de plus d'un mètre par endroits). ZERO si le pylône reste droit.
func _pied_pylone(d: float, t: float, h: float, incl: float) -> Vector3:
	if absf(incl) < deg_to_rad(0.5) or h < 3.0:
		return Vector3.ZERO
	var dp: float = d
	var tp: float = t
	for _k in range(5):
		tp = _sol(0.0, -dp)
		dp = clampf(d + (t + h - tp) * tan(incl), 0.0, longueur_h())
	tp = _sol(0.0, -dp)
	if t + h - tp < 2.0:
		return Vector3.ZERO
	return Vector3(0.0, tp - t, -(dp - d))


## Pylônes de téléski : fût fin et potence en T portant les deux brins ; en
## virage (brin montée décalé de plus de 2 m), deux potences d'un seul côté,
## celle de la montée garnie de galets horizontaux côté corde (le câble
## tiré veut couper le virage), celle de la descente droite.
func _poser_pylones_teleski() -> void:
	var xm: float = _x_brin(true)
	var xd: float = _x_brin(false)
	var L: float = longueur_h()
	for i in range(pylones.size()):
		var p: Dictionary = pylones[i]
		var d: float = float(p["d"])
		var dx: float = float(p.get("x", 0.0))
		var y_c: float = y_cable(float(p["d"]))
		var postes: Array = []          # [x du câble montée, x du câble descente, côté]
		if axe_coude:
			postes.append([xm + dx, xd + dx, 0])
		elif absf(dx) < 2.0:
			postes.append([xm + dx, xd, 0])
		else:
			postes.append([xm + dx, 0.0, 1])
			if not bool(p.get("sans_retour", false)):
				postes.append([0.0, xd, -1])
		for po in postes:
			var cote: int = po[2]
			var py: PyloneRemontee = PyloneRemontee.new()
			py.construit_par_la_ligne = true
			py.style = "teleski"
			py.numero = numero_pylone(i)
			py.dessus_traverse = -PyloneRemontee.DESSUS_BRAS_TELESKI
			py.cote = cote
			py.tkd = famille == "perche_debrayable"
			py.tkd_2026 = py.tkd and tkd_dessin_2026()
			py.en_t = not constructeur.to_lower().contains("poma") and not py.tkd
			py.compo_montee = p.get("montee", [[4, "S"]])
			py.compo_descente = p.get("descente", [[4, "S"]])
			if i == premier_retour() and famille == "perche_debrayable" and cote != 1:
				# galet incliné : la résultante penche de la rentrée latérale vers la cassure verticale
				var a_lat: float = absf(atan2(2.0 * (voie * 0.5 - R_POULIE_TKD), maxf(d, 1.0)))
				var a_ver: float = absf((y_cable(d + 1.0, false) - y_cable(d, false)) - (y_cable(d, false) - y_cable(maxf(d - 1.0, 0.0), false)))
				py.incline_descente = -signf(xd) * clampf(atan2(a_lat, maxf(a_ver, 1e-4)), 0.15, 0.6)
			var xc: float
			if cote == 0:
				xc = (float(po[0]) + float(po[1])) * 0.5
				py.voie = absf(float(po[0]) - float(po[1]))
				py.sens_montee_droite = float(po[0]) > float(po[1])
			else:
				# potence d'un côté : le fût 0,9 m à l'extérieur du brin
				var xb: float = float(po[0]) if cote == 1 else float(po[1])
				var autre: float = xd if cote == 1 else xm + dx
				var dehors: float = signf(xb - autre)
				# (TKD : fût du côté de l'autre brin, à l'intérieur de la ligne ; la perche passe dehors, écartée par les
				# guides — dehors, elle tapait le fût ; retour d'essai du 03/12/2026, TKD du 3000)
				if py.tkd:
					dehors = -dehors
				# (TKD : bras de la longueur habituelle, la moitié de la voie ; à 0,9 m on frôlait le pylône — 03/12/2026)
				var bras: float = maxf(voie * 0.5, 0.9) if py.tkd else 0.9
				xc = xb + dehors * bras
				py.voie = 2.0 * bras
				# le brin porté est du côté opposé au fût (local x = −dehors·0,9)
				py.sens_montee_droite = (dehors < 0.0) if cote == 1 else (dehors > 0.0)
				if cote == 1:
					# virage : la corde passe du côté où le brin revient vers la droite
					var dp: float = float(pylones[i - 1]["d"]) if i > 0 else 0.0
					var xp: float = float(pylones[i - 1].get("x", 0.0)) if i > 0 else 0.0
					var dn: float = float(pylones[i + 1]["d"]) if i < pylones.size() - 1 else L
					var xn: float = float(pylones[i + 1].get("x", 0.0)) if i < pylones.size() - 1 else 0.0
					var corde: float = lerpf(xp, xn, (d - dp) / maxf(dn - dp, 0.01))
					py.virage = absf(atan2(dx - xp, d - dp) - atan2(xn - dx, dn - d))
					py.cote_corde = signf(corde - dx)
			var t: float = float(sol_local.call(xc, -d)) if sol_local.is_valid() else terrain(d)
			py.hauteur = y_c - t - py.dessus_traverse
			py.position = Vector3(xc, t, -d)
			if axe_coude:
				# tourné sur la bissectrice du coude (traverse d'équerre à l'axe) ; virage : galets horizontaux
				var dp2: float = float(pylones[i - 1]["d"]) if i > 0 else 0.0
				var xp2: float = float(pylones[i - 1].get("x", 0.0)) if i > 0 else 0.0
				var dn2: float = float(pylones[i + 1]["d"]) if i < pylones.size() - 1 else L
				var xn2: float = float(pylones[i + 1].get("x", 0.0)) if i < pylones.size() - 1 else 0.0
				var a_in: float = atan2(dx - xp2, maxf(d - dp2, 0.01))
				var a_out: float = atan2(xn2 - dx, maxf(dn2 - d, 0.01))
				py.rotation.y = -(a_in + a_out) * 0.5
				py.virage = absf(a_out - a_in)
				py.cote_corde = signf(a_in - a_out)
			# (tous les téléskis : les galets suivent le câble qui arrive et celui qui repart — retour d'utilisateur
			# du 18/11/2026 : « les pylônes de TKE, les galets ne suivent pas du tout le câble », train horizontal
			# sous un câble à 20 %)
			if py.tkd:
				py.dy_retour = y_cable(d, false) - y_c
				py.retour_libre = _retour_libre.has(i)
			if true:
				var inv: Basis = Basis.from_euler(py.rotation).inverse()
				for brin in [true, false]:
					var pa: Vector3 = _point_brin(maxf(d - 3.0, 0.0), brin)
					var pm: Vector3 = _point_brin(d, brin)
					var pb: Vector3 = _point_brin(minf(d + 3.0, L), brin)
					py.dirs_cable[brin] = [inv * (pm - pa), inv * (pb - pm)]
			py.name = "P%d%s" % [i + 1, "" if cote == 0 else ("m" if cote == 1 else "d")]
			VirageTkd.preparer(self, py, i)
			_enfant(py)
			py.construire()
			VirageTkd.abords(self, py, d)
			# roues et galets qui tournent hors de la fusion (retour du 27/11/2026 : « aucune poulie de TKD ne
			# tourne » — fusionnées avec le pylône, elles restaient figées et leurs nœuds tournaient à vide)
			var tournants: Array = []
			for pq in py._poulies_tkd:
				tournants.append(pq[0])
			for g in py._galets_tk:
				tournants.append(g[2])
			MeshMerge.merge(py, tournants, "Pylone", false, _garder_pylones())
			for pq in py._poulies_tkd:
				MeshMerge.merge(pq[0], [], "Roue")
			_pyl.append([py, d])
		await _pause("pylônes téléski")
	# (pas de batterie de nez : au téléski, le câble va droit de la poulie
	# au premier pylône)


func _batterie_gare(aval: bool) -> void:
	if tricable():
		return
	var L: float = longueur_h()
	var h: float = _h_nez[0] if aval else _h_nez[1]
	if h <= 0.0:
		return
	# au milieu de la batterie : le raccord y a la moitié de la pente de la
	# ligne, et passe h·q/4 au-dessus de l'horizontale de la gare
	var d: float = h if aval else L - h
	# (pente de la ligne au bout de la batterie, en s'éloignant de la gare : celle que le raccord rejoint)
	var q: float = _pente_chainette(2.0 * h + 0.25, true) if aval else -_pente_chainette(L - 2.0 * h - 0.25, true)
	var y_c: float = y_cable(d, true)     # (raccord d'Hermite : à peu près q·h/4 au-dessus de l'horizontale de la gare)
	var pente_ligne: float = atan(q) if aval else -atan(q)      # > 0 : monte vers −Z
	# déviation = pente aval − pente amont ; la gare est horizontale
	var dev: float = -pente_ligne if aval else pente_ligne
	var nat: String = "C" if dev < 0.0 else "S"
	var n: int = _galets_batterie(dev)
	if axe_coude:
		# batterie tournée : la tête d'un brin avance de voie/2·sin(cap) vers la gare, son dernier galet passait le
		# nez, où le câble se redresse dans l'axe de la gare (39 mm à côté, banc_batteries) — reculée d'autant
		var dl: float = absf(voie * 0.5 * sin(cap_axe(d)))
		d += dl if aval else -dl
		y_c = y_cable(d, true)
	var py: PyloneRemontee = PyloneRemontee.new()
	py.construit_par_la_ligne = true
	py.style = "gare"
	py.voie = voie
	py.ecart_funitel = E_FUNITEL if funitel() else 0.0
	py.sens_montee_droite = sens_droite
	# ligne coudée (Panoramic : dernier pylône décalé, le câble arrive en biais au nez de la gare amont) : batterie sur
	# l'axe décalé et tournée sur son cap, comme les pylônes — droite dans l'axe de la gare, le câble passait à côté
	# des galets, de travers (retour d'essai du 19/12/2026)
	var dx: float = decalage_axe(d)
	# (poteau jusqu'au sol réel, pas celui du profil de l'axe : batterie à 4 m du sol à Fresse)
	var sol_b: float = minf(terrain(d), _sol(dx, -d))
	py.hauteur = y_c - sol_b - PyloneRemontee.DESSUS_TRAVERSE_CABLE
	py.compo_montee = [[n, nat]]
	py.compo_descente = [[n, nat]]
	py.pente = pente_ligne * 0.5
	py.deviation = dev
	py.position = Vector3(dx, sol_b, -d)
	if axe_coude:
		py.rotation.y = -cap_axe(d)
		# (les deux brins sont dessinés à ±voie/2 en x du repère de la ligne : en biais, ils ne sont plus qu'à
		# voie·cos(cap) l'un de l'autre perpendiculairement — à voie, les galets débordaient de 21 mm, banc_batteries)
		py.voie = voie * cos(py.rotation.y)
	py.name = "Batterie%s" % ("Aval" if aval else "Amont")
	var y_b0: float = py.position.y + py.hauteur_cable()
	for brin in [true, false]:
		py.cable_repos[brin] = func(z: float) -> float:
			return y_cable(_d_calage(py, d, z, brin), brin) - y_b0
		if axe_coude:
			py.cable_lat[brin] = _lat_cable(py, d, brin)
	_enfant(py)
	py.construire()
	MeshMerge.merge(py, py.mobiles, "Batterie")
	for m in py.mobiles:
		MeshMerge.fusion_partagee(m, "Paire")
	_pyl.append([py, d])


## Abscisse de la ligne sous le point `z` (repère du pylône, le long de l'axe) de la tête du brin, pylône posé en `d` :
## d − z sauf sur un pylône tourné (ligne coudée, Panoramic) — la tête d'un brin, à x = ±voie/2, y est alors avancée
## ou reculée de x·sin(cap) le long de la ligne. Lue en d − z, la pente du câble décalait ses galets : jusqu'à 15 cm
## dans le câble à un bout de la batterie amont du Panoramic, 15 cm au-dessus de l'autre côté (banc_batteries, 19/12/2026).
func _d_calage(py: Node3D, d: float, z: float, montee: bool) -> float:
	var th: float = py.rotation.y
	if th == 0.0 or not (py is PyloneRemontee):
		return d - z
	return d - z * cos(th) + (py as PyloneRemontee)._x_brin(montee) * sin(th)


## Écart latéral du câble à l'axe de la tête du brin (repère du pylône), au point `z` de la tête : ligne coudée.
func _lat_cable(py: PyloneRemontee, d: float, montee: bool) -> Callable:
	var inv: Transform3D = py.transform.affine_inverse()
	var xt: float = py._x_brin(montee)
	return func(z: float) -> float:
		return (inv * _point_brin(_d_calage(py, d, z, montee), montee)).x - xt


## Demi-écartement du câble à `dz` m du nez, en gare : de la voie de ligne
## au diamètre de la poulie (les galets de déviation suivent la même courbe).
func _x_rentre(dz: float, aval: bool) -> float:
	# le câble arrive droit (voie de ligne), s'enroule sur les galets de
	# déviation (côté INTÉRIEUR : convexe), file en ligne droite et arrive
	# tangent à la poulie (convexe aussi) — la tangente commune aux deux
	# cercles (retour d'utilisateur, 23/10/2026 : la courbe en S faisait le câble
	# concave contre des galets du mauvais côté)
	if fixe():
		return voie * 0.5
	var t: Array = _tangente_deviation(aval)
	var R: float = voie * 0.5
	var cA: Vector2 = t[0]
	var TA: Vector2 = t[2]
	var TB: Vector2 = t[3]
	if dz <= cA.x:
		return R
	if dz <= TA.x:
		return cA.y + sqrt(maxf(R_DEVIATION * R_DEVIATION - (dz - cA.x) * (dz - cA.x), 0.0))
	if dz <= TB.x:
		return lerpf(TA.y, TB.y, (dz - TA.x) / maxf(TB.x - TA.x, 1e-4))
	var Rp: float = rayon_poulie(aval)
	return sqrt(maxf(Rp * Rp - (dz - l_gare) * (dz - l_gare), 0.0))


## Rayon de l'enroulement du câble sur la batterie de galets de déviation.
const R_DEVIATION: float = 1.5


## Géométrie de la déviation en gare, dans le plan (u = distance au nez,
## w = demi-écartement) : [centre A des galets, centre B de la poulie,
## point de départ TA sur A, point d'arrivée TB sur B] — tangente
## extérieure commune aux deux cercles, tous deux côté intérieur du câble.
func _tangente_deviation(aval: bool) -> Array:
	var R: float = voie * 0.5
	var Rp: float = rayon_poulie(aval)
	var cA: Vector2 = Vector2(Z_DEVIATION, R - R_DEVIATION)
	var cB: Vector2 = Vector2(l_gare, 0.0)
	var d: Vector2 = cB - cA
	var D: float = d.length()
	var dn: Vector2 = d / D
	var perp: Vector2 = Vector2(-dn.y, dn.x)
	if perp.y < 0.0:
		perp = -perp
	var cphi: float = clampf((R_DEVIATION - Rp) / D, -1.0, 1.0)
	var n: Vector2 = dn * cphi + perp * sqrt(1.0 - cphi * cphi)
	return [cA, cB, cA + n * R_DEVIATION, cB + n * Rp]


func _cable() -> void:
	# câble de la boucle (en gare il suit la poulie, en ligne la flèche)
	# en gare, le câble quitte la voie des véhicules : rentré après le nez
	# (galets de déviation), il contourne la plus petite poulie
	var pts: PackedVector3Array = PackedVector3Array()
	var L: float = longueur_h()
	var Rp: float = rayon_poulie()
	# les tronçons droits des gares (deux points seulement) sont redécoupés
	# pour que le câble suive la courbe des galets de déviation
	var source: PackedVector3Array = PackedVector3Array()
	for i in range(_boucle.size()):
		var a: Vector3 = _boucle[i]
		var b: Vector3 = _boucle[(i + 1) % _boucle.size()]
		source.append(a)
		if absf(a.y - b.y) < 1e-4 and absf(a.x - b.x) < 1e-4 and a.distance_to(b) > 1.0:
			var nb: int = int(ceil(a.distance_to(b) / 0.5))
			for k in range(1, nb):
				source.append(a.lerp(b, float(k) / nb))
	var m3s: Machinerie3S = Machinerie3S.new(self) if tricable() else null
	var poulies_3s: Array = []
	var faits: Array = [false, false]
	for p in source:
		var q: Vector3 = p
		if m3s != null:
			# derrière le demi-tour : le tracé de la machinerie, une fois par gare
			# (dès le lâcher, au sortir des galets de déviation : le tracteur quitte la voie des cabines)
			var k3: int = 0 if q.z > m3s.dz_lache(true) + 0.01 else (1 if q.z < -L - m3s.dz_lache(false) - 0.01 else -1)
			if k3 >= 0:
				if not faits[k3]:
					faits[k3] = true
					var aval3: bool = k3 == 0
					var x_de: float = signf(_x_brin(not aval3)) * Rp
					var trace: PackedVector3Array = m3s.trace(aval3, x_de, -x_de, poulies_3s)
					for t3 in trace:
						pts.append(t3 - Vector3(0, VehiculeRemontee.Y_TRACTEUR_3S, 0))
				continue
		if funitel() and maxf(q.z, -L - q.z) > 0.0:
			# en gare : relevé au-dessus des pinces, puis derrière le demi-tour jusqu'aux poulies (_trace_funitel)
			var dedans: float = maxf(q.z, -L - q.z)
			var kf: int = 0 if q.z > 0.0 else 1
			if dedans <= l_gare:
				pts.append(q + Vector3(0, _leve_funitel(dedans), 0))
			elif not faits[kf]:
				faits[kf] = true
				pts.append_array(_trace_funitel(kf == 0, signf(q.x), q.y))
			continue
		for st in [[0.0, l_gare], [-L, -L - l_gare]]:
			var znez: float = st[0]
			var zc: float = st[1]
			var dz: float = zc - znez
			var u: float = (q.z - znez) / dz
			if znez == 0.0 and famille == "perche_debrayable":
				continue          # TKD : la boucle suit déjà la poulie motrice (x_poulie)
			if u > 0.0 and absf(q.z - znez) <= absf(dz) + 0.01:
				q.x = signf(q.x) * _x_rentre(absf(q.z - znez), znez == 0.0) if absf(q.x) > 0.01 else q.x
			elif u > 1.0:
				var r: Vector3 = Vector3(q.x, 0, q.z - zc)
				if r.length() > 0.01:
					r = r.normalized() * rayon_poulie(znez == 0.0)
					q = Vector3(r.x, q.y, zc + r.z)
		if gare_oeuf() != null:
			q.y -= GareOeuf.plongee(maxf(q.z, -L - q.z))
		pts.append(q)
	pts.append(pts[0])
	if gare_oeuf() != null:
		gare_oeuf().cable = pts
	var c: Node3D = Node3D.new()
	c.name = "Cable"
	_enfant(c)
	# câble à torons du funiculaire, au diamètre de la ligne, qui défile
	_mat_cable = RemonteeKit.materiau_cable_tracteur(diametre_cable)
	_mat_cable.set_shader_parameter("rayon_tube", diametre_cable * 0.0005)
	if tricable():
		# 3S : le tracteur passe sous les porteurs (la boucle suit le chariot)
		for k in range(pts.size()):
			pts[k] += Vector3(0, VehiculeRemontee.Y_TRACTEUR_3S + surhausse_tracteur_3s(-pts[k].z), 0)
		await _pause("câble : tracé")
		await _porteurs(c)
		await _cavaliers(c)
		await _pause("câble : cavaliers 3S")
		_poulies_3s = await m3s.construire(c, poulies_3s, _pause.bind("câble : machinerie 3S"))
		await _pause("câble : machinerie 3S")
	elif pulsee():
		await _porteur_pulse(c)
	_preparer_charges()
	await _pause("câble : charges")
	for pts_k in _boucles_tracteur(pts):
		await _tube_cable(c, pts_k)


## Funitel : deux tracteurs par voie, la cabine au milieu. Toute la boucle décalée de ±e/2 en travers : en ligne, les
## deux câbles de chaque voie ; en gare, deux poulies côte à côte de même rayon, décalées de e — l'extérieur d'une voie
## y devient l'intérieur de l'autre (retour d'utilisateur du 11/12/2026, qui l'a décrit ainsi). La seconde poulie est
## un peu plus bas, pour que les deux câbles ne se coupent pas derrière les poulies. Monocâble : la boucle seule.
const DY_POULIE_FUNITEL: float = 0.70
const E_FUNITEL: float = 3.4          # écart des deux câbles d'une voie (Péclet, RM.net reportage 32 ; ESTIMÉ ailleurs)


func funitel() -> bool:
	return famille == "cabine_funitel"


## Poulies du funitel DERRIÈRE la boucle des cabines (retour d'essai du 14/12/2026 : « les roues de demi-tour, il faut
## les mettre derrière le demi-tour des cabines, avec le câble qui passe au-dessus des chariots ») — comme aux funitels
## débrayables réels (Péclet, Grand Fond, Funitel 3 Vallées), où les câbles lâchés par les pinces filent au-dessus de
## la boucle vers les poulies du fond de la gare, sans jamais croiser la trajectoire des cabines. Le câble se relève de
## Y_HAUT_FUNITEL dès que les pinces l'ont lâché (L_OUVERTURE), sur L_LEVE_FUNITEL ; il passe au-dessus des pinces
## (dessus à ~0,45 m), des poutres des lanceurs (dessus à 0,91 m) et sous le carénage (Y_CAPOT = 1,25 m). Derrière la
## boucle (JEU_POULIE_FUNITEL au-delà des pinces extérieures), sur L_DESCENTE_FUNITEL, il rentre au rayon de la poulie
## et la seconde descend de DY_POULIE_FUNITEL. Cotes ESTIMÉES (pas de plan des gares réelles).
const Y_HAUT_FUNITEL: float = 1.05
const L_LEVE_FUNITEL: float = 4.0
const JEU_POULIE_FUNITEL: float = 0.6
const L_DESCENTE_FUNITEL: float = 3.0


## Du centre du demi-tour des cabines au début de la descente du câble (funitel) : pinces extérieures, plus le jeu.
func _fin_tour_funitel() -> float:
	return maxf(rayon_tour(true), rayon_tour(false)) + E_FUNITEL * 0.5 + JEU_POULIE_FUNITEL


## Recul de l'axe des poulies derrière le centre du demi-tour des cabines (0 hors funitel).
func recul_poulie(aval: bool) -> float:
	if not funitel():
		return 0.0
	return _fin_tour_funitel() + L_DESCENTE_FUNITEL + rayon_poulie(aval)


## Axe de la poulie de demi-tour (z, repère de la ligne).
func z_poulie(aval: bool) -> float:
	return (l_gare + recul_poulie(true)) if aval else (-longueur_h() - l_gare - recul_poulie(false))


## Relevé du câble du funitel à `dedans` m du nez de la gare.
func _leve_funitel(dedans: float) -> float:
	return Y_HAUT_FUNITEL * smoothstep(L_OUVERTURE, L_OUVERTURE + L_LEVE_FUNITEL, dedans)


## Câble du funitel en gare, du bout du quai (l_gare) autour de la poulie reculée et retour, côté `sx` d'abord (axe
## de la boucle : _boucles_tracteur le décale ensuite de ±e/2) ; y0 : hauteur du câble au quai.
func _trace_funitel(aval: bool, sx: float, y0: float) -> PackedVector3Array:
	var L: float = longueur_h()
	var sg: float = 1.0 if aval else -1.0
	var znez: float = 0.0 if aval else -L
	var R: float = voie * 0.5
	var Rp: float = rayon_poulie(aval)
	var zp: float = l_gare + recul_poulie(aval)
	var d1: float = l_gare + _fin_tour_funitel()
	var y: float = y0 + Y_HAUT_FUNITEL
	var out: PackedVector3Array = PackedVector3Array()
	var n: int = int(ceil((zp - l_gare) / 0.5))
	# (sans les deux bouts au quai : la boucle des véhicules y a déjà son point)
	for k in range(1, n + 1):
		var d: float = lerpf(l_gare, zp, float(k) / n)
		out.append(Vector3(sx * lerpf(R, Rp, smoothstep(d1, d1 + L_DESCENTE_FUNITEL, d)), y, znez + sg * d))
	for k in range(1, 48):
		var a: float = PI * float(k) / 48.0
		out.append(Vector3(sx * cos(a) * Rp, y, znez + sg * (zp + sin(a) * Rp)))
	for k in range(n):
		var d2: float = lerpf(zp, l_gare, float(k) / n)
		out.append(Vector3(-sx * lerpf(R, Rp, smoothstep(d1, d1 + L_DESCENTE_FUNITEL, d2)), y, znez + sg * d2))
	return out


## Suspente du lanceur sur le passage d'un câble relevé du funitel (à moins de 0,6 m, à plat) : on ne la pose pas.
func _sous_cable_funitel(p: Vector3, aval: bool) -> bool:
	if not funitel():
		return false
	var L: float = longueur_h()
	var znez: float = 0.0 if aval else -L
	var sg: float = 1.0 if aval else -1.0
	var dedans: float = (p.z - znez) * sg
	if dedans < L_OUVERTURE:
		return false
	for sx in [-1.0, 1.0]:
		for k in [-1.0, 1.0]:
			if absf(p.x - (sx * voie * 0.5 + k * E_FUNITEL * 0.5)) < 0.6:
				return true
	return false


func _boucles_tracteur(pts: PackedVector3Array) -> Array:
	if not funitel():
		return [pts]
	var L: float = longueur_h()
	var out: Array = []
	for k in [1.0, -1.0]:
		var q: PackedVector3Array = PackedVector3Array()
		q.resize(pts.size())
		for i in range(pts.size()):
			var p: Vector3 = pts[i]
			var dedans: float = maxf(p.z, -L - p.z)          # (> 0 : au-delà du nez d'une gare)
			# (la seconde descend derrière le demi-tour des cabines, au-dessus de rien : _trace_funitel)
			var d1: float = l_gare + _fin_tour_funitel()
			var dy: float = -DY_POULIE_FUNITEL * smoothstep(d1, d1 + L_DESCENTE_FUNITEL, dedans) if k < 0.0 else 0.0
			q[i] = p + Vector3(k * E_FUNITEL * 0.5, dy, 0.0)
		out.append(q)
	return out


## Longueur d'un morceau de câble dessiné (m). La portée d'affichage d'un objet se compte depuis le centre de sa boîte :
## d'un seul tenant, le câble d'une ligne de plus de 6 km (centre à 3,2 km des gares, portée de 3 km) n'était pas dessiné
## au départ des gares et apparaissait en route (retour d'essai du 26/12/2026, tricâble de 6,4 km).
const CABLE_TRONCON: float = 600.0


func _tube_cable(c: Node3D, pts: PackedVector3Array, rayon: float = -1.0, matiere: ShaderMaterial = null, pas: int = 300) -> void:
	# (par plages de `pas` points, mises bout à bout : le même tube ; un maillage par CABLE_TRONCON m)
	var etat: Array = [Vector3.ZERO, 0.0]
	var vs: PackedVector3Array = PackedVector3Array()
	var ns: PackedVector3Array = PackedVector3Array()
	var uvs: PackedVector2Array = PackedVector2Array()
	var uv2s: PackedVector2Array = PackedVector2Array()
	var i0: int = 0
	var long_morceau: float = 0.0
	while i0 < pts.size() - 1:
		var i1: int = mini(i0 + pas, pts.size() - 1)
		# (plage coupée à CABLE_TRONCON m : en ligne, 300 points font 1 200 m)
		var l_plage: float = 0.0
		for k in range(i0, i1):
			l_plage += pts[k].distance_to(pts[k + 1])
			if long_morceau + l_plage >= CABLE_TRONCON:
				i1 = k + 1
				break
		long_morceau += l_plage
		var ta: Array = RemonteeKit.tube_tableaux_plage(pts, rayon if rayon > 0.0 else diametre_cable * 0.0005, 8, i0, i1, etat)
		vs.append_array(ta[Mesh.ARRAY_VERTEX])
		ns.append_array(ta[Mesh.ARRAY_NORMAL])
		uvs.append_array(ta[Mesh.ARRAY_TEX_UV])
		uv2s.append_array(RemonteeKit.uv2_accrochage(pts, 8, i0, i1))
		i0 = i1
		await _pause("câble")
		if long_morceau >= CABLE_TRONCON or i0 >= pts.size() - 1:
			var a: Array = []
			a.resize(Mesh.ARRAY_MAX)
			a[Mesh.ARRAY_VERTEX] = vs
			a[Mesh.ARRAY_NORMAL] = ns
			a[Mesh.ARRAY_TEX_UV] = uvs
			if uv2s.size() == vs.size():
				a[Mesh.ARRAY_TEX_UV2] = uv2s
			RemonteeKit.tube_de_tableaux(c, a, "cable", matiere if matiere != null else _mat_cable)
			vs = PackedVector3Array()
			ns = PackedVector3Array()
			uvs = PackedVector2Array()
			uv2s = PackedVector2Array()
			long_morceau = 0.0


## Câbles porteurs du 3S : deux par voie, lisses et immobiles (retour
## d'utilisateur, 23/10/2026 : « un câble lisse immobile »), du nez d'une gare à
## l'autre, sur le profil de la ligne ; ils fléchissent sous chaque véhicule
## par le même calcul que le tracteur (shader du câble, sans torons).
var _mat_porteurs: ShaderMaterial = null


## Cavaliers du 3S (fiche : 2×10) : pièces serrées sur les deux porteurs
## d'une voie, à intervalles réguliers entre les pylônes, qui soutiennent le
## tracteur sur un galet (retour d'utilisateur, 23/10/2026). Le chariot roule
## par-dessus. Ils suivent la flèche moyenne des porteurs.
const N_CAVALIERS: int = 10
## [nœud, d, montée, y statique] : recalés à chaque image sur les porteurs
## TELS QU'AFFICHÉS (flèche sous les cabines, onde aux arrêts) — ils
## flottaient au-dessus ou dans les câbles (retour d'utilisateur, 25/10/2026 :
## « cavaliers accrochés aux porteurs, tracteur sur le galet du milieu »).
var _cavaliers_n: Array = []


## Galets des cavaliers (3S) : ils tournent à v/R tant que le tracteur est posé dessus ; au passage d'une pince,
## qui le soulève de l'épaisseur de ses mâchoires, ils sont libérés et ralentissent seuls, comme les galets du
## funiculaire (TrackBuilder : ω(t) = (ω0 + a)·e^(−t/τ) − a, mêmes constantes ; retour d'utilisateur du 06/11/2026).
## Seuls ceux à moins de CAV_TOURNE_JUSQUA du point de vue sont tournés.
var _cav_galets: Array = []             # [galet, montée, d, rayon]
var _cav_etat: Array = []               # par galet : [libre, t0, ω0, ω]
var _cav_horloge: float = 0.0
var sens_tracteur: float = 1.0         # téléphériques : −1 quand la cabine 0 descend
const CAV_TOURNE_JUSQUA: float = 80.0
const CAV_LIBRE: float = 0.55           # m : demi-longueur des mâchoires au-dessus du galet
static var _galet_tournant: ArrayMesh = null


static func _maillage_galet_tournant() -> ArrayMesh:
	RemonteeKit.verrou.lock()
	if _galet_tournant == null:
		_galet_tournant = RollerMesh.build_galet(true)
	RemonteeKit.verrou.unlock()
	return _galet_tournant


func _tourner_cavaliers(delta: float) -> void:
	if _cav_galets.is_empty() or delta <= 0.0:
		return
	_cav_horloge += delta
	if _cav_etat.size() != _cav_galets.size():
		_cav_etat.clear()
		for k0 in range(_cav_galets.size()):
			_cav_etat.append([false, 0.0, 0.0, 0.0])
	# abscisses des pinces, brin par brin
	var dm: PackedFloat32Array = PackedFloat32Array()
	var dd: PackedFloat32Array = PackedFloat32Array()
	var sm: float = signf(_x_brin(true))
	for e in _vehicules:
		var v: Node3D = e[0]
		if _cote(v.position) == sm:
			dm.append(-v.position.z)
		else:
			dd.append(-v.position.z)
	var u: float = maxf(vitesse_reelle, 0.0)
	var a: float = TrackBuilder.GALET_MC / TrackBuilder.GALET_C
	var tau: float = TrackBuilder.GALET_I / TrackBuilder.GALET_C
	for k in range(_cav_galets.size()):
		var g: Array = _cav_galets[k]
		var st: Array = _cav_etat[k]
		var d: float = g[2]
		var w_cable: float = u / float(g[3])
		var libre: bool = false
		for dv in (dm if g[1] else dd):
			if absf(dv - d) < CAV_LIBRE:
				libre = true
				break
		if libre and not st[0]:
			st[1] = _cav_horloge
			st[2] = st[3]
		st[0] = libre
		if libre:
			var t: float = _cav_horloge - float(st[1])
			st[3] = maxf((float(st[2]) + a) * exp(-t / tau) - a, 0.0)
		else:
			st[3] = w_cable
		if vue_active and Vector2(_x_brin(g[1]) - point_vue.x, -d - point_vue.z).length() > CAV_TOURNE_JUSQUA:
			continue
		# (axe du maillage : son Y local ; le tracteur file vers l'amont sur le brin montant)
		(g[0] as Node3D).rotate_object_local(Vector3.UP, float(st[3]) * delta * (1.0 if g[1] else -1.0) * sens_tracteur)


## 3S : appuis du tracteur sur un brin (d croissants) — galets des cavaliers, galets des sabots des pylônes (sur toute
## leur longueur, tous les mètres), nez des gares.
var _appuis_tr: Dictionary = {}


func _appuis_tracteur(montee: bool) -> PackedFloat32Array:
	if _appuis_tr.has(montee):
		return _appuis_tr[montee]
	var a: Array = [0.0, longueur_h()]
	for e in _cavaliers_n:
		if bool(e[2]) == montee:
			a.append(float(e[1]))
	for p in pylones:
		var bsa: Vector2 = bouts_sabot_3s(p)
		var x: float = bsa.x
		while x <= bsa.y + 0.01:
			a.append(x)
			x += 1.0
	a.sort()
	var r: PackedFloat32Array = PackedFloat32Array(a)
	_appuis_tr[montee] = r
	return r


## 3S : le tracteur, serré dans la pince remontée (VehiculeRemontee.Y_PINCE_3S), est soulevé au droit de chaque
## véhicule en ligne et redescend de part et d'autre jusqu'au galet d'appui suivant, presque droit, raccordé tangent au galet
## (retour d'utilisateur du 11/11/2026 : « le cosh après passage cabine redépose le tracteur sur le galet ») ;
## au-dessus d'un galet, la levée ne couvre que la longueur des mâchoires. Nuanceur du câble : levee().
const LEVEE_3S: float = VehiculeRemontee.Y_PINCE_3S - VehiculeRemontee.Y_TRACTEUR_3S
const LEVEE_PORTEE: float = 400.0
## Sur les sabots des pylônes, le tracteur reste posé sur ses galets (retour d'utilisateur du 21/11/2026, vidéo PWA :
## « t'as vu le décollement des galets du pylône du câble tracteur, pas réaliste ») : galets du sabot à la hauteur de
## la pince moins LEVEE_SABOT_3S, que la pince franchit en ne levant le câble que de ces quelques cm ; de part et
## d'autre, le tracteur redescend en douceur (RACCORD_SABOT_3S m) à la hauteur des cavaliers. Avant : galets du sabot
## 0,28 m sous la pince, le câble décollé d'eux sur les ±1 m d'appuis et un S raide à la pince.
const LEVEE_SABOT_3S: float = 0.04
const RACCORD_SABOT_3S: float = 8.0


## 3S : surhausse du tracteur au repos en d (0 entre les pylônes, LEVEE_3S − LEVEE_SABOT_3S sur un sabot).
func surhausse_tracteur_3s(d: float) -> float:
	if not tricable():
		return 0.0
	var h: float = 0.0
	for p in pylones:
		var bs: Vector2 = bouts_sabot_3s(p)
		var x: float = bs.x - d if d < bs.x else (d - bs.y if d > bs.y else 0.0)
		if x < RACCORD_SABOT_3S:
			h = maxf(h, (LEVEE_3S - LEVEE_SABOT_3S) * (1.0 - smoothstep(0.0, RACCORD_SABOT_3S, x)))
	return h
var _levees_vides: bool = false
var _levees_lst: Dictionary = {true: [], false: []}


## 3S : levée du tracteur dessiné en d (même calcul que levee() du nuanceur du câble), pour les bancs.
func levee_tracteur(d: float, montee: bool) -> float:
	var h: float = 0.0
	const W: float = 0.25
	var k: float = 1.0 / (1.0 - W * 0.5)
	for q in _levees_lst.get(montee, []):
		var x: float = d - (q as Vector4).x
		var l: float = (q as Vector4).z if x < 0.0 else (q as Vector4).w
		var u: float = absf(x) / maxf(l, 0.05)
		if u < 1.0:
			var g: float = 1.0 - k * u if u < 1.0 - W else k * 0.5 / W * (1.0 - u) * (1.0 - u)
			h = maxf(h, (q as Vector4).y * g)
	return h


func _lever_tracteur_3s() -> void:
	if _mat_cable == null:
		return
	var L: float = longueur_h()
	var sm: float = signf(_x_brin(true))
	var lv: Dictionary = {true: [], false: []}
	for e in _vehicules:
		var v: Node3D = e[0]
		var d: float = -v.position.z
		if d <= 1.0 or d >= L - 1.0:
			continue            # (en gare : pince ouverte, tracteur sur les poulies)
		# (une levée de 0,28 m ne se voit plus au-delà de LEVEE_PORTEE du point de vue)
		if vue_active and Vector2(v.position.x - point_vue.x, v.position.z - point_vue.z).length() > LEVEE_PORTEE:
			continue
		var montee: bool = _cote(v.position) == sm
		var ap: PackedFloat32Array = _appuis_tracteur(montee)
		var i: int = ap.bsearch(d)
		var g: float = ap[maxi(i - 1, 0)]
		var dr: float = ap[mini(i, ap.size() - 1)]
		var l_av: float = maxf(d - g, CAV_LIBRE)
		var l_am: float = maxf(dr - d, CAV_LIBRE)
		if (lv[montee] as Array).size() < 48:
			(lv[montee] as Array).append(Vector4(d, LEVEE_3S - surhausse_tracteur_3s(d), l_av, l_am))
	_levees_lst = lv
	if (lv[true] as Array).is_empty() and (lv[false] as Array).is_empty() and _levees_vides:
		return              # (rien à soulever, déjà transmis : pas de tableaux envoyés au nuanceur à chaque image)
	_levees_vides = (lv[true] as Array).is_empty() and (lv[false] as Array).is_empty()
	for montee in [true, false]:
		var arr: Array = lv[montee]
		var packs: PackedVector4Array = PackedVector4Array(arr)
		packs.resize(48)
		_mat_cable.set_shader_parameter("levees_m" if montee else "levees_d", packs)
		_mat_cable.set_shader_parameter("n_levees_m" if montee else "n_levees_d", arr.size())


func _caler_cavaliers() -> void:
	for e in _cavaliers_n:
		var n: Node3D = e[0]
		var d: float = e[1]
		var f: float = _fleche(d, e[2])
		n.position.y = float(e[3]) - f
		var f2: float = _fleche(d + 2.0, e[2]) - _fleche(d - 2.0, e[2])
		# (dénivelée du porteur nu sur 4 m : donnée de la ligne construite, comme la hauteur e[3] — gardée à la
		# première image au lieu de deux y_cable par cavalier et par image, audit du 08/12/2026)
		if (e as Array).size() < 5:
			(e as Array).append(y_cable(d + 2.0, e[2]) - y_cable(d - 2.0, e[2]))
		n.rotation.x = atan2(float(e[4]) - f2, 4.0)


## (une pause par brin : 9 ms d'un bloc pour les deux, relevé du 07/11/2026)
func _cavaliers(parent: Node3D) -> void:
	var L: float = longueur_h()
	var appuis: Array = [0.0]
	for p in pylones:
		appuis.append(float(p["d"]))
	appuis.append(L)
	for montee in [true, false]:
		var x0: float = _x_brin(montee)
		var e: float = VehiculeRemontee.E_PORTEURS_3S * 0.5
		if not montee:
			await _pause("câble : cavaliers 3S")
		for k in range(N_CAVALIERS):
			var d: float = L * (k + 0.5) / N_CAVALIERS
			var proche: bool = false
			for a in appuis:
				if absf(d - float(a)) < 25.0:
					proche = true
			if proche:
				d += 30.0
			_cavalier(parent, x0, d, montee, e, VehiculeRemontee.Y_TRACTEUR_3S)


## Un cavalier en V sur les deux porteurs d'une voie (demi-écart `e`), galet du tracteur (axe à `y_tr` sous les
## porteurs) à la pointe : 3S, et téléphériques depuis le 12/11/2026 (« mets les cavaliers du 3S »). Recalé à chaque
## image par _caler_cavaliers, son galet tourné par _tourner_cavaliers.
func _cavalier(parent: Node3D, x0: float, d: float, montee: bool, e: float, y_tr: float) -> void:
	var y: float = y_cable(d, montee)
	var c: Node3D = Node3D.new()
	c.position = Vector3(x0, y, -d)
	c.rotation.x = atan2(y_cable(d + 2.0, montee) - y_cable(d - 2.0, montee), 4.0)
	parent.add_child(c)
	_cavaliers_n.append([c, d, montee, y])
	# en V : deux attaches sous les porteurs, deux plats galvanisés jusqu'à la traverse, galet du tracteur
	# au centre, tiges de garde sous lui (cotes estimées sur photo, ±15 %)
	var r_g: float = 0.15
	for sx in [-1.0, 1.0]:
		RemonteeKit.boite_en(c, Vector3(0.08, 0.14, 0.16), Vector3(sx * e, -0.05, 0), "galva_pylone")
		for sz in [-0.05, 0.05]:
			RemonteeKit.poutre(c, Vector3(sx * e, -0.12, sz), Vector3(sx * 0.12, y_tr - 0.12, sz), 0.012, 0.13, "galva_pylone", Vector3.BACK)
		RemonteeKit.barre(c, Vector3(sx * 0.14, y_tr + 0.08, 0), Vector3(sx * e * 0.72, -0.17, 0), 0.008, "galva_pylone", 4)
	RemonteeKit.boite_en(c, Vector3(0.34, 0.05, 0.16), Vector3(0, y_tr - 0.12, 0), "galva_pylone")
	RemonteeKit.galet(c, Vector3(0, y_tr - 0.03 - r_g, 0), r_g)
	# le galet reste à part (il tourne), au modèle à rayons pour qu'on le voie tourner
	var gal: MeshInstance3D = c.get_child(c.get_child_count() - 1)
	gal.mesh = _maillage_galet_tournant()
	_cav_galets.append([gal, montee, d, r_g])
	var garde: PackedVector3Array = PackedVector3Array()
	for g in [Vector3(-0.17, y_tr - 0.12, 0), Vector3(-0.09, y_tr - 0.42, 0), Vector3(0.09, y_tr - 0.42, 0), Vector3(0.17, y_tr - 0.12, 0)]:
		garde.append(g)
	RemonteeKit.tube(c, garde, 0.008, "galva_pylone", 4)
	MeshMerge.merge(c, [gal], "Cavalier", true)


func _porteurs(parent: Node3D) -> void:
	_mat_porteurs = RemonteeKit.materiau_cable_tracteur(57.0)
	_mat_porteurs.set_shader_parameter("lisse", true)
	_mat_porteurs.set_shader_parameter("rayon_tube", 0.0285)
	var L: float = longueur_h()
	# abscisses resserrées aux gares et aux sabots des pylônes, calculées une
	# fois ; un tube par tranche (Olympique : 0,15 s d'un bloc, banc du 27/10/2026)
	var ds: PackedFloat32Array = PackedFloat32Array()
	var d: float = 0.0
	while d < L:
		ds.append(d)
		var fin: bool = d < 30.0 or d > L - 30.0
		for p3 in pylones:
			var bs3: Vector2 = bouts_sabot_3s(p3)
			fin = fin or (d > bs3.x - 4.0 and d < bs3.y + 4.0)
		d += 0.5 if fin else 4.0
	_d_porteurs = ds.duplicate()
	_d_porteurs.append(L)
	_y_porteurs = [PackedFloat64Array(), PackedFloat64Array()]
	for montee in [true, false]:
		var x0: float = _x_brin(montee)
		var ys: PackedFloat32Array = PackedFloat32Array()
		ys.resize(ds.size() + 1)
		for i in range(ds.size()):
			ys[i] = y_cable(ds[i], montee)
		ys[ds.size()] = y_cable(L, montee)
		await _pause("câble : porteurs 3S")
		for k in [-0.5, 0.5]:
			var pts: PackedVector3Array = PackedVector3Array()
			pts.resize(ds.size() + 1)
			var x: float = x0 + k * VehiculeRemontee.E_PORTEURS_3S
			for i in range(ds.size()):
				pts[i] = Vector3(x, ys[i], -ds[i])
			pts[ds.size()] = Vector3(x, ys[ds.size()], -L)
			await _tube_cable(parent, pts, 0.0285, _mat_porteurs)


## Télécabine pulsée bicâble (Panoramic) : un porteur lisse par voie, au-dessus du tracteur, du nez d'une gare à
## l'autre ; les cabines y roulent par un chariot à deux galets (chariot_pulse). Écart porteur-tracteur ESTIMÉ
## (aucune cote publiée) ; le porteur prend la flèche du tracteur (même nuanceur, mêmes charges) et reste parallèle.
const DY_PORTEUR_PULSE: float = 0.55
const R_PORTEUR_PULSE: float = 0.024


func _porteur_pulse(parent: Node3D) -> void:
	_mat_porteurs = RemonteeKit.materiau_cable_tracteur(48.0)
	_mat_porteurs.set_shader_parameter("lisse", true)
	_mat_porteurs.set_shader_parameter("rayon_tube", R_PORTEUR_PULSE)
	var L: float = longueur_h()
	var ds: PackedFloat32Array = PackedFloat32Array()
	var d: float = 0.0
	while d < L:
		ds.append(d)
		var fin: bool = d < 30.0 or d > L - 30.0
		for p3 in pylones:
			fin = fin or absf(d - float(p3["d"])) < 6.0
		d += 0.5 if fin else 4.0
	ds.append(L)
	for montee in [true, false]:
		var x0: float = _x_brin(montee)
		var pts: PackedVector3Array = PackedVector3Array()
		pts.resize(ds.size())
		for i in range(ds.size()):
			pts[i] = Vector3(x0 + decalage_axe(ds[i]), y_cable(ds[i], montee) + DY_PORTEUR_PULSE, -ds[i])
		await _tube_cable(parent, pts, R_PORTEUR_PULSE, _mat_porteurs)


## Chariot d'une cabine pulsée : deux galets sur le porteur et, juste sous eux dans le même plan vertical, la pince
## FIXE serrée sur le tracteur (retour d'utilisateur du 10/12/2026 : « la pince est fixe sous les deux galets qui
## roulent sur le porteur ») ; la pince débrayable à ressorts du modèle de cabine est cachée. Repère du véhicule :
## tracteur à l'origine, suspente accrochée en A108_PIVOT. Dimensions ESTIMÉES.
static func chariot_pulse(v: VehiculeRemontee) -> void:
	# (pince débrayable : sans objet ici ; sa tige de guidage n'est pas construite, sans_tige)
	var pd: Node3D = v.get_node_or_null("Pince") as Node3D
	var ch: Node3D = Node3D.new()
	ch.name = "ChariotPulse"
	# (dans le nœud de la pince, qui suit la pente du câble — inclinaison() : retour d'utilisateur du 11/12/2026,
	# « tes galets de cabine ne collent pas au câble porteur mais restent horizontaux ») ; ses pièces débrayables cachées
	if pd != null:
		for c in pd.get_children():
			if c is Node3D:
				(c as Node3D).visible = false
		pd.add_child(ch)
	else:
		v.add_child(ch)
	# deux galets au-dessus du porteur, l'un derrière l'autre (Ø ≈ 0,3 m, ESTIMÉ). Chariot, flasques et pince SOMBRES
	# et sans reflet métallique (photos et vidéos de la ligne : chariots noirs ; retour d'essai du 15/12/2026 : gris
	# clair et métal à 0,3-0,85, ils renvoyaient le ciel et paraissaient blancs sur la page web)
	var rg: float = 0.15
	var yg: float = DY_PORTEUR_PULSE + R_PORTEUR_PULSE + rg
	for zg in [-0.21, 0.21]:
		RemonteeKit.barre(ch, Vector3(-0.045, yg, zg), Vector3(0.045, yg, zg), rg, "caoutchouc", 16)
		RemonteeKit.barre(ch, Vector3(-0.055, yg, zg), Vector3(-0.045, yg, zg), rg + 0.02, "noir_mat", 16)
		RemonteeKit.barre(ch, Vector3(0.045, yg, zg), Vector3(0.055, yg, zg), rg + 0.02, "noir_mat", 16)
		RemonteeKit.barre(ch, Vector3(0.0, yg, zg), Vector3(0.10, yg, zg), 0.03, "noir_mat", 8)
	# flasque : des axes des galets jusque sous le tracteur, à côté des deux câbles
	RemonteeKit.boite_en(ch, Vector3(0.025, 0.12, 0.56), Vector3(0.09, yg, 0), "noir_mat")
	RemonteeKit.boite_en(ch, Vector3(0.03, yg + 0.12, 0.14), Vector3(0.09, (yg - 0.12) * 0.5, 0), "noir_mat")
	# pince fixe : mâchoires serrées sur le tracteur, sous le milieu des galets
	RemonteeKit.boite_en(ch, Vector3(0.10, 0.12, 0.30), Vector3(0.035, 0.0, 0), "noir_mat")


const A108_PIVOT_PULSE: Vector3 = VehiculeRemontee.A108_PIVOT


func _peupler() -> void:
	if famille == "perche_debrayable":
		await _peupler_magasin()
		return
	if pulsee():
		await _peupler_pulse()
		return
	# un véhicule toutes les `espacement / vitesse` secondes : on parcourt la
	# boucle avec le profil de vitesse et l'on en dépose un à chaque intervalle
	var dt_v: float = espacement / vitesse
	# tronçons jumelés : chaque véhicule à son instant exact dans la table de parcours. Posés au pas de 0,05 s, ils étaient
	# jusqu'à un pas en retard chacun, et synchroniser() ne cale que le premier à sortir : à l'échange de Bollin – Fresse,
	# les deux sièges se croisaient à 0,45 m au lieu de se confondre (22/12/2026)
	if periode_imposee > 0.0 and _tab_s.size() > 1:
		var t_tab: float = (_tab_s.size() - 1) * 0.05
		for k in range(maxi(1, int(round(t_tab / periode_imposee)))):
			await _ajouter_vehicule(_s_de_t(k * periode_imposee))
			await _pause("véhicules")
		return
	var s: float = 0.0
	var t: float = 0.0
	var prochain: float = 0.0
	var garde: int = 0
	var t_tour: float = _temps_boucle(vitesse)
	# nombre entier d'intervalles sur le tour : le reste de la division faisait un seul écart court, gardé
	# ensuite indéfiniment — deux véhicules collés (0,2 s au lieu de 5,9 s à Tichot ; retour d'utilisateur, 04/11/2026)
	if periode_imposee <= 0.0:
		dt_v = t_tour / maxf(1.0, roundf(t_tour / dt_v))
	var t_fin: float = t_tour - dt_v * 0.5
	while s < longueur_boucle and garde < 200000:
		if prochain >= t_fin:
			break                  # (période imposée : tous posés, la fin de la boucle reste vide)
		if t >= prochain:
			await _ajouter_vehicule(s)
			prochain += dt_v
			await _pause("véhicules")
		var v: float = vitesse_en(s)
		s += v * 0.05
		t += 0.05
		garde += 1


## Lignes équipées de la pince A-108 (décision d'utilisateur, 02/11/2026).
## Couleur des cabines, ligne par ligne, d'après les photos (les autres gardent celle de leur famille).


func _ajouter_vehicule(s: float, magasin: bool = false) -> void:
	if famille == "perche_debrayable":
		_au_magasin.append(s if magasin else -1.0)
	var v: VehiculeRemontee = VehiculeRemontee.new()
	v.construit_par_la_ligne = true
	v.famille = "cabine_3s" if funitel() else famille
	v.ecart_funitel = E_FUNITEL if funitel() else 0.0
	v.miroir = not sens_droite
	v.h_susp_cabine = VehiculeRemontee.h_susp_cabine_ligne(String(name), famille, places_tc())
	v.livree = station
	v.lieu = quartier if quartier != station else ""
	v.teinte = DonneesStation.table("TEINTES_CABINES").get(String(name), "")
	v.sans_tige = pulsee()
	v.places_cabine = places_tc()
	v.pince_a108 = String(name) in DonneesStation.table("LIGNES_A108")
	# siège d'après un modèle 3D s'il est là, au nombre de places (goutte d'eau : 2-3 ; siège 4 places : 4)
	v.modele_siege = _modele_siege()
	# Omega V de la D-Line (Doppelmayr, Garaventa ; D-Line : 2018 et après, seuil ESTIMÉ d'après la première ligne
	# de série), d'après un modèle 3D s'il est là ; pas les Omega IV des lignes plus anciennes
	var cons: String = constructeur.to_lower()
	if famille == "cabine_omega4" and (cons.contains("doppelmayr") or cons.contains("garaventa")) and annee >= 2018 \
			and places_tc() in [0, 10]:
		v.modele_cabine = "telecabine_omega5"
	if GareTcdModerne.ligne(self):
		v.modele_cabine = GareTcdModerne.Cab.cle(places_tc())
	# télécabines « œuf » 4 places des années 1960-1970 (Poma), d'après un modèle 3D s'il est là
	if famille == "cabine_ancienne" and constructeur.to_lower().contains("poma") and annee > 0 and annee < 1980 \
			and places_tc() <= 4:
		v.modele_cabine = "telecabine_oeuf"
	# (lignes choisies par l'utilisateur, VehiculeRemontee.OEUF_LIGNES : œuf de 4 places sur une ligne de 6 ou 10)
	if String(name) in VehiculeRemontee.OEUF_LIGNES:
		v.famille = "cabine_ancienne"
		v.places_cabine = 4
		v.modele_cabine = "telecabine_oeuf"
	_enfant(v)
	await v.construire_par_tranches(_pause.bind("véhicules : fabrication"))
	if pulsee():
		chariot_pulse(v)
	v.tirer_charge(hash(String(name)) + _vehicules.size() * 7919)
	_vehicules.append([v, s])
	_placer(_vehicules.size() - 1)
	# déjà à l'équilibre sur le brin montant, sans qu'on voie toute la ligne se mettre à balancer au chargement
	if not v.cabine and zone(s)[0] == "ligne" and _cote(v.position) == signf(_x_brin(true)):
		v.psi = v.psi0_tire
		if v._susp != null:
			v._susp.rotation.z = v.psi


## Numéros des véhicules (retour d'essai PC/PWA du 01/12/2026 : « tu mélanges les numéros de siège alors qu'ils se
## suivent dans l'ordre croissant, sauf Bollin–Fresse qui mélange tout, et Lanches et Vanoise qui les rangent dans un
## ordre aléatoire ») : 1, 2, 3… dans l'ordre où ils passent en gare ; mélangés (tirage fixe par ligne) sur
## NUMEROS_MELANGES. Bancs à numéros fixes : tous 1.


func _numeroter_vehicules() -> void:
	if VehiculeRemontee.NUMEROS_FIXES or vaetvient() or tricable() and _vehicules.size() < 2:
		return
	var n: int = _vehicules.size()
	var nos: Array = range(1, n + 1)
	if String(name) in DonneesStation.table("NUMEROS_MELANGES"):
		var rng: RandomNumberGenerator = RandomNumberGenerator.new()
		rng.seed = hash(String(name))
		for k in range(n - 1, 0, -1):
			var j: int = rng.randi_range(0, k)
			var t: Variant = nos[k]
			nos[k] = nos[j]
			nos[j] = t
	for i in range(n):
		var v: VehiculeRemontee = _vehicules[i][0]
		# (les véhicules sont posés le long de la boucle dans le sens de la marche : le suivant à passer en gare est le
		# précédent de la liste — numéros croissants au défilé)
		if is_instance_valid(v):
			v.poser_numero(int(nos[n - 1 - i]))


func nombre_vehicules() -> int:
	return _vehicules.size()


var _dt: float = 0.0
var _pyl: Array = []            # [PyloneRemontee, d]
## Pylônes en treillis (3S, téléphériques), pour leurs échelles (retour d'utilisateur du 12/11/2026 : « je veux grimper partout »).
var _pyl_treillis: Array = []
var _pyl_touches: Dictionary = {}


## Niveau de détail (posé par RemonteesDomaine) : mise à jour une image sur
## `pas_lod`, avec le temps cumulé — les lignes lointaines coûtent moins.
var pas_lod: int = 1
var _lod_k: int = 0
var _lod_acc: float = 0.0


## Temps à simuler cette image, ou −1 : on saute (niveau de détail).
func _tic_lod(delta: float) -> float:
	_lod_acc += delta
	_lod_k += 1
	if _lod_k < pas_lod:
		return -1.0
	_lod_k = 0
	# pas borné à 0,25 s, mais le reste est rendu aux images suivantes : jeté, il
	# décalait les lignes entre elles (Bollin / Fresse, calées une fois, se
	# désaccordaient à la gare intermédiaire sous ~16 i/s). Retard rattrapé
	# borné à 2 s (après un gel, on ne rejoue pas la minute perdue).
	var d: float = minf(_lod_acc, 0.25)
	_lod_acc = minf(_lod_acc - d, 2.0)
	return d


func _process(delta: float) -> void:
	if Prof.actif:
		var t0_prof: int = Time.get_ticks_usec()
		_process_corps(delta)
		Prof.ajouter("ligne_remontee", t0_prof)
	else:
		_process_corps(delta)


## Mode réseau (ReseauClient) : marche du temps de la ligne, ajustée de quelques % pour caler ses véhicules sur
## ceux de l'hôte du salon (même place chez tous les joueurs). 1 hors réseau.
var facteur_temps: float = 1.0
## Dernier pas de temps avancé par la ligne (s) : celui de ses skieurs tirés (une image sur pas_lod, plusieurs images).
var _dt_ligne: float = 1.0 / 60.0


func _process_corps(delta: float) -> void:
	if not roule:
		return
	delta = _tic_lod(delta)
	if delta < 0.0:
		return
	delta *= facteur_temps
	_dt_ligne = delta
	_maj_vent()
	_maj_occupation(delta)
	_maj_poids_vehicules(delta)
	_maj_sieges_vides(delta)
	_maj_air_vehicules(delta)
	if _exploit != null:
		_exploit.avancer(delta)
	_regler_vitesse(delta)
	_maj_elastique(delta)
	_maj_onde(delta)
	_maj_portillons(delta)
	_dt = delta
	if _noyau != null and _noyau_valide():
		# (mise au repos pendant que le noyau n'était pas encore valide — construction, véhicules ajoutés : ses
		# véhicules avaient été cachés « parce que loin », et l'étape du noyau ne les remontre pas ; PC, télécabine de
		# la Daille entièrement invisible au retour du skieur — bench_vehicules_retour avec le module)
		if not _caches_loin.is_empty():
			remontrer_caches_loin()
			_caches_loin.clear()
		_etape_noyau(delta)
	else:
		_etape_gdscript(delta)
	_dt = 0.0
	if pulsee() and not _vehicules.is_empty():
		# (pinces du tracteur reposées dans TOUS les états, après la pose des véhicules : à l'arrêt d'urgence, les
		# trains glissent encore de plusieurs mètres ; elles n'étaient reposées qu'en marche et le tracteur pendait des
		# anciennes places, en travers des cabines — retour d'essai du 16/12/2026, page web)
		_pinces_tracteur()
	# (pylônes allégés : les deux chemins — avec le noyau, PC allégé, ils ne basculaient jamais)
	_pyl_maj(delta)
	_galets()
	if tricable():
		_caler_cavaliers()
		_tourner_cavaliers(delta)
		_lever_tracteur_3s()
	_tourner_pneus(delta)
	_roues_proches(delta)
	PinceCable.rouler_en_gare(self, delta)
	if _mat_cable != null:
		var pas: float = 0.45 * diametre_cable / 52.0
		_phase_cable = fposmod(_phase_cable + vitesse_reelle * delta, pas)
		_mat_cable.set_shader_parameter("cable_phase", _phase_cable)
	for pl in _poulies:
		(pl[0] as Node3D).rotation.y = fposmod((pl[0] as Node3D).rotation.y + float(pl[1]) * regime() * delta, TAU)
	for pl2 in _poulies_3s:
		(pl2[0] as Node3D).rotate_object_local(Vector3.UP, float(pl2[1]) * regime() * delta)
	if alpha != null:
		alpha.avancer(delta)
	# (après la pose des véhicules : la perche tendue vers un skieur dessiné n'est plus reprise par la ligne)
	_maj_passagers_dessines(delta)


# --- noyau C++ ----------------------------------------------------------------------
## Le noyau C++ (gdextension/, classe NoyauRemontee) fait, pour toute la
## ligne et en un seul appel par image, ce que la boucle GDScript ci-dessous
## faisait véhicule par véhicule (demande d'un utilisateur du 26/10/2026 : « va
## falloir te pencher sur le C++ »). Absent (PWA sans module, plate-forme non
## compilée) ou ligne particulière (tronçons jumelés, 3S, téléphérique,
## téléski à magasin) : la boucle GDScript, inchangée.
var _noyau: RefCounted = null
var _noyau_n: int = -1
static var noyau_desactive: bool = false        # bancs : comparer les deux chemins
static var _noyau_annonce: bool = false


func _preparer_noyau() -> void:
	_noyau = null
	if noyau_desactive or not ClassDB.class_exists("NoyauRemontee") or tricable() \
			or vaetvient() or not _au_magasin.is_empty() or _vehicules.is_empty() or axe_coude:          # (le noyau juge le brin au signe de x)
		return
	var n: RefCounted = ClassDB.instantiate("NoyauRemontee")
	if teleski():
		var bd: Array = PercheMeca.boucle_doublee(self)
		n.set_boucle(bd[0], bd[1], longueur_boucle)
	else:
		n.set_boucle(_boucle, _cumul, longueur_boucle)
	var deb: PackedFloat32Array = PackedFloat32Array()
	var fin: PackedFloat32Array = PackedFloat32Array()
	var code: PackedInt32Array = PackedInt32Array()
	var xh: PackedFloat32Array = PackedFloat32Array()
	var xb: PackedFloat32Array = PackedFloat32Array()
	for z in _zones:
		var l: float = float(z[1]) - float(z[0])
		deb.append(z[0])
		fin.append(z[1])
		code.append(0 if String(z[2]) == "gare_aval" else 1)
		xh.append(x_debarquement() - 3.0 if fixe() else L_FREIN - 2.0)
		xb.append(x_arret(l) + 2.0 if fixe() else l - L_FREIN)
	n.set_zones(deb, fin, code, xh, xb)
	if n.has_method("set_avances"):
		var avs: PackedFloat32Array = PackedFloat32Array()
		for z3 in _zones:
			avs.append(avance_lanceur(String(z3[2]), float(z3[1]) - float(z3[0])))
		n.set_avances(avs)
	var xa: PackedFloat32Array = PackedFloat32Array()
	for z2 in _zones:
		xa.append(l_gare + PI * voie * 0.5)
	n.set_portillons(xa)
	n.set_appuis(_appuis if _n_appuis >= 2 else PackedFloat32Array())
	var v0: VehiculeRemontee = _vehicules[0][0]
	var places: int = places_vehicule()
	n.set_constantes({
		"vitesse": vitesse, "v_embarquement": v_embarquement, "l_frein": L_FREIN, "l_ouverture": L_OUVERTURE,
		"fixe": fixe(), "sens_droite": sens_droite, "signe_montee": signf(_x_brin(true)),
		"cabine": v0.cabine, "masse": v0.masse, "charge_montee": OccupationRemontees.PAX_KG * places * occupation(true),
		"longueur_pendule": v0.longueur_pendule, "pivot": v0.pivot,
		"guide_l": GUIDE_L if guide_psi() else 0.0, "guide_gorge": GUIDE_GORGE, "guide_ouvert": GUIDE_OUVERT,
		"guide_bras": VehiculeRemontee.A108_X_ROULEMENT - VehiculeRemontee.A108_PIVOT.x,
		"poids_montee": _poids_vehicule(true) / _tension, "poids_descente": _poids_vehicule(false) / _tension,
		"w_montee": float(_w_veh[0]), "w_descente": float(_w_veh[1]),
		"zone_locale": zone_locale(), "w_ref_montee": float(_w_ref[0]), "w_ref_descente": float(_w_ref[1]),
		"sabots_impairs": tricable() or sabots_tph(),
		"amort": v0.amortissement(), "zeta_propre": v0.zeta_fixe(), "dv_pince": dv_pince(),
		"zeta_marche": v0.zeta_marche(),
	})
	_noyau_vehicules(n)
	if n.has_method("set_charges"):
		var tires: PackedFloat32Array = PackedFloat32Array()
		for i in range(_vehicules.size()):
			var v: VehiculeRemontee = _vehicules[i][0]
			tires.append(v.psi0_tire)
			if not is_nan(v.psi0_joueur):
				n.set_charge_joueur(i, v.psi0_joueur)
		n.set_charges(tires)
	n.set_ligne(self)
	if n.has_method("set_rafales"):
		n.set_rafales(Meteo.table_rafales(), Meteo.PAS_RAFALES)
	_air_t = 99.0
	if _tab_s.size() > 1 and n.has_method("set_temps"):
		n.set_temps(_tab_s)
	_noyau = n
	_noyau_n = _vehicules.size()
	_creer_lointains()
	if not _noyau_annonce:
		_noyau_annonce = true
		print("[NoyauRemontee] module C++ actif (première ligne : %s)" % name)
	_preparer_calages()


## Véhicules, leurs nœuds et leurs positions, donnés au noyau (à la préparation, et seuls quand les positions
## sont recalées : synchroniser()).
func _noyau_vehicules(n: RefCounted) -> void:
	var vs: Array = []
	var pi: Array = []
	var su: Array = []
	var co: Array = []
	var ss: PackedFloat64Array = PackedFloat64Array()
	var ph: PackedFloat32Array = PackedFloat32Array()
	var ps: PackedFloat32Array = PackedFloat32Array()
	for i in range(_vehicules.size()):
		var v: VehiculeRemontee = _vehicules[i][0]
		vs.append(v)
		pi.append(v._pince)
		su.append(v._susp)
		co.append(_corps[i][0] if i < _corps.size() and _corps[i] != null else null)
		ss.append(_vehicules[i][1])
		ph.append(v.phi)
		ps.append(v.psi)
	n.set_vehicules(vs, pi, su, co, ss, ph, ps)


## Tables du calage des galets pour tous les pylônes, avec le noyau (sur le fil de construction : à la première
## visite d'un pylône, sur le fil principal, elles faisaient des images de 40 à 150 ms, relevé du 06/11/2026).
## Échantillons du câble pour les tables du calage, calculés d'avance par paquets, avant la fin de la construction
## hors fil (150 ms d'un bloc aux Lanches dans _preparer_noyau, relevé du 07/11/2026) : mêmes abscisses, mêmes
## appels que _preparer_calage. Sans noyau à venir (PWA, lignes particulières) : rien.
var _tabs_calage: Dictionary = {}


func _precalculer_calages() -> void:
	_tabs_calage = {}
	if noyau_desactive or not calage_noyau or not ClassDB.class_exists("NoyauRemontee") or tricable() 			or vaetvient() or not _au_magasin.is_empty() or _vehicules.is_empty():
		return
	var n: int = int(ceil(2.0 * CALAGE_DEMI / CALAGE_PAS)) + 1
	for k in range(_pyl.size()):
		var py: Variant = _pyl[k][0]
		if not (py is PyloneRemontee) or (py as PyloneRemontee)._paires[true].is_empty():
			continue
		var d0: float = float(_pyl[k][1]) - CALAGE_DEMI
		var tabs: Array = []
		for montee in [true, false]:
			var t: PackedFloat32Array = PackedFloat32Array()
			t.resize(n)
			for j in range(n):
				t[j] = y_cable(_d_calage(py, float(_pyl[k][1]), float(_pyl[k][1]) - d0 - j * CALAGE_PAS, montee), montee)
				if j % 120 == 119:
					await _pause("calage des galets")
			tabs.append(t)
		_tabs_calage[k] = tabs


func _preparer_calages() -> void:
	if _noyau == null or not calage_noyau or not _noyau.has_method("set_calage"):
		return
	for k in range(_pyl.size()):
		var py: Variant = _pyl[k][0]
		if not (py is PyloneRemontee) or (py as PyloneRemontee)._paires[true].is_empty():
			continue
		_preparer_calage(k, py, float(_pyl[k][1]), (py as PyloneRemontee).position.y + (py as PyloneRemontee).hauteur_cable(),
			_tabs_calage.get(k, []))
	_tabs_calage = {}


func _noyau_valide() -> bool:
	return _noyau_n == _vehicules.size() and not noyau_desactive


var _paquets_prec: PackedFloat32Array = PackedFloat32Array()


func _etape_noyau(delta: float) -> void:
	if _lointains_a_poser:
		_lointains_a_poser = false
		_noyau.set_lointains(_rids_loin, _rels_loin, LOINTAINS_DES, _vehicules_jusqua)
	_noyau.set_vitesse(vitesse)
	if _noyau.has_method("set_air_vehicules") and not teleski():
		if _champ_vent.is_empty():
			_noyau.set_vent(_vent_local, _k2_air.y)
		else:
			_noyau.set_champ_vent(_champ_vent[0], _champ_vent[1], _champ_vent[2], _champ_vent[3], _champ_vent[4])
	elif _noyau.has_method("set_vent"):
		# (module d'avant le 27/12/2026 : un seul ½ρCxS, celui de face ; vent de travers réduit de √(travers/face))
		var k2: Vector2 = _k2_air
		_noyau.set_vent(_vent_local * Vector3(sqrt(k2.x / maxf(k2.y, 1e-6)), 1.0, 1.0), k2.y)
	var actives: bool = charges_ponctuelles_actives() and _mat_cable != null and _n_appuis >= 2
	var ss: PackedFloat64Array = _noyau.etape(delta, regime(), point_vue, vue_active, collisions_actives,
		_onde_amp, _onde_t, _a_montee, actives)
	for i in range(mini(ss.size(), _vehicules.size())):
		_vehicules[i][1] = ss[i]
	if teleski():
		PercheMeca.etape_noyau(self)      # (perches : pendule et rappel, sur les véhicules posés par le noyau)
	if tricable() and _corps_proche:
		for i3 in range(mini(ss.size(), _vehicules.size())):
			_articuler_chariot_3s(i3)
	if jumele():
		# tronçons jumelés : en gare, contour extérieur et traversée de la gare
		# intermédiaire (_pos_vehicule) — reposés en GDScript, sans balancement
		var dt0: float = _dt
		_dt = 0.0
		for i2 in _noyau.en_gare():
			_corps_proche = true
			# (véhicule caché par le noyau, au loin : le MultiMesh le dessine, le nœud n'a pas à suivre)
			if (_vehicules[i2][0] as Node3D).visible and _hors_boucle(i2):
				_placer(i2)
		_dt = dt0
	if actives:
		var q: PackedFloat32Array = _noyau.get_paquets()
		# (rien de changé — ligne arrêtée, véhicules en gare — : ni paquets ni uniformes à reposer ; audit du
		# 16/11/2026 : 64 Vector4 et deux uniformes par matériau reposés à chaque image)
		if q.size() >= 258 and q != _paquets_prec:
			_paquets_prec = q
			var listes: Array = [[], []]
			for k in range(2):
				var packs: PackedVector4Array = PackedVector4Array()
				packs.resize(32)
				for j in range(32):
					var o: int = (k * 32 + j) * 4
					packs[j] = Vector4(q[o], q[o + 1], q[o + 2], q[o + 3])
				var nk: int = int(q[256 + k])
				for j2 in range(nk):
					var o2: int = (k * 32 + j2 / 2) * 4 + (j2 % 2) * 2
					listes[k].append(Vector2(q[o2], q[o2 + 1]))
				for m in _mats_charges():
					m.set_shader_parameter("charges_m" if k == 0 else "charges_d", packs)
					m.set_shader_parameter("n_charges_m" if k == 0 else "n_charges_d", nk)
			if q.size() >= 260:
				_zone_loc = Vector2(q[258], q[259])
				for m2 in _mats_charges():
					m2.set_shader_parameter("zone_loc", _zone_loc)
			_charges = listes


## Véhicules lointains en MultiMesh (relevés de l'iPad du 27/10/2026 : le dessin
## y coûte 12 à 13 ms, les remontées font 2 000 à 3 000 objets) : un MultiMesh
## par maillage du modèle de siège ou de cabine, et par ligne — un appel de
## dessin au lieu d'un par véhicule. Au-delà de LOINTAINS_DES, les pièces de
## détail ne se voient plus et les numéros sont illisibles : un seul modèle
## suffit, sans balancement. Lignes en miroir : le maillage est retourné une
## fois (un MultiMesh ne retourne pas les faces d'une instance en miroir).
static var LOINTAINS_DES: float = 120.0
var _lointains: Array = []

## Maillages des véhicules lointains simplifiés (relevé du 15/11/2026 : l'assise d'un siège 4 places
## pesait 4 912 triangles, celle d'un 6 places 6 308, la cabine de la Tovière 10 172 ; dessinés tels
## quels de 120 à 700 m, 46 sièges du Rosset faisaient 230 000 primitives, 100 du Palafour 630 000).
## Simplification par meshoptimizer (ImporterMesh.generate_lods), le niveau le plus léger dont l'écart
## reste sous LOINTAINS_ECART (en mètres, unité de Godot : environ deux fois l'écart géométrique) :
## à 120 m, 5 cm d'écart font un demi-pixel en 4K. Mêmes matériaux, même éclairage. PWA inchangée
## (elle n'a pas de noyau ; garde-fou en plus). --loin-complet : maillages complets, pour comparer.
static var LOINTAINS_ECART: float = 0.05
static var LOINTAINS_TRI_MIN: int = 300          # en deçà, rien à gagner
static var _loin_allege: bool = not OS.has_feature("web") and not "--loin-complet" in OS.get_cmdline_user_args()
static var _alleges: Dictionary = {}             # id du maillage → [maillage, allégé]
static var _alleges_verrou: Mutex = Mutex.new()


## Maillage simplifié pour le loin (ou `m` lui-même s'il n'y a rien à gagner).
static func _maillage_loin(m: Mesh) -> Mesh:
	if not _loin_allege or m == null:
		return m
	var cle: int = m.get_instance_id()
	_alleges_verrou.lock()
	var deja: Array = _alleges.get(cle, [])
	_alleges_verrou.unlock()
	if not deja.is_empty() and is_instance_valid(deja[0]) and deja[0] == m:
		return deja[1]
	var out: ArrayMesh = ArrayMesh.new()
	var gagne: bool = false
	var tabs: Array = []
	for si in range(m.get_surface_count()):
		var a: Array = MeshMerge.tableaux(m, si).duplicate()
		if a.is_empty() or a[Mesh.ARRAY_VERTEX] == null:
			return m
		if a[Mesh.ARRAY_INDEX] == null:
			# (pièces non indexées : soudées d'abord, sinon rien ne se simplifie)
			var st: SurfaceTool = SurfaceTool.new()
			st.create_from_arrays(a)
			st.index()
			a = st.commit_to_arrays()
		var n0: int = (a[Mesh.ARRAY_INDEX] as PackedInt32Array).size()
		var ix: PackedInt32Array = a[Mesh.ARRAY_INDEX]
		if n0 / 3 >= LOINTAINS_TRI_MIN:
			var im: ImporterMesh = ImporterMesh.new()
			im.add_surface(Mesh.PRIMITIVE_TRIANGLES, a)
			im.generate_lods(25.0, 60.0, [])
			for l in range(im.get_surface_lod_count(0)):
				if im.get_surface_lod_size(0, l) > LOINTAINS_ECART:
					break
				var li: PackedInt32Array = im.get_surface_lod_indices(0, l)
				if li.size() >= 3 and li.size() < ix.size():
					ix = li
			if ix.size() < n0:
				# (les niveaux renvoient aux sommets de la surface telle que generate_lods l'a laissée)
				a = im.get_surface_arrays(0)
				gagne = true
		a[Mesh.ARRAY_INDEX] = ix
		tabs.append(a)
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
		out.surface_set_material(si, m.surface_get_material(si))
	var res: Mesh = out if gagne else m
	if gagne:
		# (copie processeur gardée : le miroir relit les tableaux, sans passer par la carte)
		for si2 in range(tabs.size()):
			MeshMerge.retenir(out, si2, tabs[si2])
	_alleges_verrou.lock()
	_alleges[cle] = [m, res]
	_alleges_verrou.unlock()
	return res


func _creer_lointains() -> void:
	for m in _lointains:
		if is_instance_valid(m):
			m.queue_free()
	_lointains = []
	if _noyau == null or _vehicules.is_empty() or not _noyau.has_method("set_lointains"):
		return
	var v0: VehiculeRemontee = _vehicules[0][0]
	# pose de repos : sans balancement ni inclinaison de la pince
	var r_susp: Vector3 = v0._susp.rotation if v0._susp != null else Vector3.ZERO
	var r_pince: Vector3 = v0._pince.rotation if v0._pince != null else Vector3.ZERO
	if v0._susp != null:
		v0._susp.rotation = Vector3.ZERO
	if v0._pince != null:
		v0._pince.rotation = Vector3.ZERO
	var miroir: Transform3D = Transform3D(Basis.from_scale(Vector3(-1, 1, 1)), Vector3.ZERO)
	var rids: Array = []
	var rels: Array = []
	# pièces du véhicule fondues en un maillage par matériau d'ensemble et réglage d'ombre, dans le repère du véhicule :
	# une MultiMesh par pièce faisait un appel de dessin par pièce et par ligne (8 pour une télécabine ; ~100 appels
	# au sommet de la Tovière, audit du moteur du 16/11/2026)
	var groupes: Dictionary = {}
	for mi0 in v0.find_children("*", "MeshInstance3D", true, false):
		var mi: MeshInstance3D = mi0
		if mi.mesh == null or not _visible_sous(mi, v0) or _sous_detail(mi, v0) or mi.has_meta("relais_lod"):
			continue
		var cle_g: String = "%d_%d" % [mi.material_override.get_instance_id() if mi.material_override != null else 0, mi.cast_shadow]
		if not groupes.has(cle_g):
			groupes[cle_g] = [mi, []]
		groupes[cle_g][1].append([LigneRemontee._maillage_loin(mi.mesh), _relatif(v0, mi)])
	for cle_g in groupes:
		var mi: MeshInstance3D = groupes[cle_g][0]
		var m_loin: Mesh = LigneRemontee._fondre_pieces(groupes[cle_g][1])
		var mm: MultiMesh = MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = m_loin if sens_droite else _maillage_miroir(m_loin)
		mm.instance_count = _vehicules.size()
		# rien de dessiné tant que le noyau n'a pas tourné : le tampon neuf n'est pas initialisé, et
		# une ligne construite trop loin pour tourner affichait la mémoire GPU réutilisée (silhouettes
		# géantes dans le ciel, temps GPU de 5 à 16-28 ms ; relevés du 03/11/2026)
		var vide: PackedFloat32Array = PackedFloat32Array()
		vide.resize(_vehicules.size() * 12)
		vide.fill(0.0)
		RenderingServer.multimesh_set_buffer(mm.get_rid(), vide)
		# boîte englobante fixe, toute la ligne : celle que Godot calcule ne
		# suit pas les positions envoyées par le noyau (sièges écartés du dessin)
		var lh: float = longueur_h()
		var ymin: float = minf(terrain(0.0), terrain(lh)) - 60.0
		var ymax: float = maxf(terrain(0.0), terrain(lh)) + 120.0
		mm.custom_aabb = AABB(Vector3(-voie - 10.0, ymin, -lh - l_gare - 30.0),
			Vector3(2.0 * voie + 20.0, ymax - ymin, lh + 2.0 * l_gare + 60.0))
		var mmi: MultiMeshInstance3D = MultiMeshInstance3D.new()
		mmi.name = "VehiculesLoin%d" % rids.size()
		mmi.multimesh = mm
		mmi.material_override = mi.material_override
		mmi.cast_shadow = mi.cast_shadow
		_enfant(mmi)
		_lointains.append(mmi)
		rids.append(mm.get_rid())
		rels.append(Transform3D.IDENTITY if sens_droite else miroir)
	if v0._susp != null:
		v0._susp.rotation = r_susp
	if v0._pince != null:
		v0._pince.rotation = r_pince
	_rids_loin = rids
	_rels_loin = rels
	_noyau.set_lointains(rids, rels, LOINTAINS_DES, _vehicules_jusqua)
	_repos_apres_lointains()


var _rids_loin: Array = []
var _rels_loin: Array = []


## Pièces [maillage, repère dans le véhicule] fondues en un maillage, une surface par matériau. Même famille de
## véhicules sur plusieurs lignes : un seul calcul (clé : maillages et repères).
static var _fondus: Dictionary = {}
static var _fondus_verrou: Mutex = Mutex.new()


static func _fondre_pieces(pieces: Array) -> Mesh:
	if pieces.size() == 1 and (pieces[0][1] as Transform3D).is_equal_approx(Transform3D.IDENTITY):
		return pieces[0][0]
	var cle: String = ""
	for p in pieces:
		cle += "%d%s;" % [(p[0] as Mesh).get_instance_id(), str(p[1])]
	_fondus_verrou.lock()
	var deja: Mesh = _fondus.get(cle, null)
	_fondus_verrou.unlock()
	if deja != null:
		return deja
	var par_mat: Dictionary = {}          # matériau → [sommets, normales, tangentes, uv, indices]
	var mats: Dictionary = {}
	for p in pieces:
		var m: Mesh = p[0]
		var xf: Transform3D = p[1]
		var bn: Basis = xf.basis.inverse().transposed()
		for si in range(m.get_surface_count()):
			var a: Array = MeshMerge.tableaux(m, si)
			if a.is_empty() or a[Mesh.ARRAY_VERTEX] == null:
				continue
			var mt: Material = m.surface_get_material(si)
			var k: int = mt.get_instance_id() if mt != null else 0
			if not par_mat.has(k):
				par_mat[k] = [PackedVector3Array(), PackedVector3Array(), PackedFloat32Array(), PackedVector2Array(), PackedInt32Array()]
				mats[k] = mt
			var acc: Array = par_mat[k]
			var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
			var base: int = (acc[0] as PackedVector3Array).size()
			var nn = a[Mesh.ARRAY_NORMAL]
			var tg = a[Mesh.ARRAY_TANGENT]
			var uv = a[Mesh.ARRAY_TEX_UV]
			for i in range(v.size()):
				acc[0].append(xf * v[i])
				acc[1].append((bn * (nn[i] as Vector3)).normalized() if nn != null else Vector3.UP)
				if tg != null:
					var t3: Vector3 = (xf.basis * Vector3(tg[i * 4], tg[i * 4 + 1], tg[i * 4 + 2])).normalized()
					acc[2].append_array(PackedFloat32Array([t3.x, t3.y, t3.z, tg[i * 4 + 3]]))
				else:
					acc[2].append_array(PackedFloat32Array([1.0, 0.0, 0.0, 1.0]))
				acc[3].append(uv[i] if uv != null else Vector2.ZERO)
			var ix = a[Mesh.ARRAY_INDEX]
			if ix != null:
				for i in (ix as PackedInt32Array):
					acc[4].append(base + i)
			else:
				for i in range(v.size()):
					acc[4].append(base + i)
	var out: ArrayMesh = ArrayMesh.new()
	var si2: int = 0
	for k in par_mat:
		var acc: Array = par_mat[k]
		var arr: Array = []
		arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX] = acc[0]
		arr[Mesh.ARRAY_NORMAL] = acc[1]
		arr[Mesh.ARRAY_TANGENT] = acc[2]
		arr[Mesh.ARRAY_TEX_UV] = acc[3]
		arr[Mesh.ARRAY_INDEX] = acc[4]
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		out.surface_set_material(si2, mats[k])
		# (copie processeur gardée : le miroir relit les tableaux)
		MeshMerge.retenir(out, si2, arr)
		si2 += 1
	_fondus_verrou.lock()
	_fondus[cle] = out
	_fondus_verrou.unlock()
	return out


## Ligne qui s'arrête de tourner (au-delà de la portée des véhicules) : ses véhicules lointains ne se dessinent
## plus. Le noyau ne réécrit plus les MultiMesh : les sièges de sa dernière image restaient affichés à toute
## distance, jusqu'à la démolition de la ligne (relevé du 15/11/2026). Au retour, le noyau les repose.
func lointains_au_repos() -> void:
	for rid in _rids_loin:
		RenderingServer.multimesh_set_visible_instances(rid, 0)
	# chemin GDScript (PWA, sans module) : véhicules d'une ligne plus avancée cachés (ils restaient figés au loin,
	# retour d'essai PWA du 19/11/2026), remontrés à la reprise par _etape_gdscript (Funival et téléphériques : leur
	# _process_corps, bench_vehicules_retour) ; avec le noyau C++, seuls ceux qu'il voyait visibles sont remontrés
	# (bench_vehicules_lointains NOYAU=1).
	if _etape_gdscript_cache_loin():
		for i in range(_vehicules.size()):
			_cacher_loin(i, true)
		# (et les instances allégées : elles restaient dessinées, figées — Tichot, une partie sur deux, 03/12/2026)
		if _lod_mm.size() == 2:
			for m in _lod_mm:
				(m as MultiMesh).visible_instance_count = 0
			_lod_au_repos = true


var _lod_au_repos: bool = false


## Vrai si la ligne est avancée par _etape_gdscript, qui remontre les véhicules cachés parce que loin.
func _etape_gdscript_cache_loin() -> bool:
	return true


## Véhicules cachés parce que loin, remontrés d'un coup (ligne qui ne passe pas par _etape_gdscript).
## (ceux passés depuis à un niveau de détail allégé — dessinés par instances — restent cachés : seul le drapeau tombe)
func remontrer_caches_loin() -> void:
	for i in range(mini(_caches_loin.size(), _vehicules.size())):
		if _caches_loin[i] == 1:
			if i >= _lod_niv.size() or _lod_niv[i] == 0:
				_cacher_loin(i, false)
			else:
				_caches_loin[i] = 0


## Véhicule caché parce que trop loin (chemin GDScript sans niveaux de détail allégés) : au-delà de la portée des
## véhicules il n'était plus posé, mais restait affiché à sa dernière place — à la limite de la portée, tous ceux
## qui la passaient s'y empilaient, figés (sonde _sonde_lointains : paires de sièges à moins de 2 m à Tichot,
## Grattalu, Col des Ves). Seuls les véhicules cachés ici sont remontrés ici.
var _caches_loin: PackedByteArray = PackedByteArray()


func _cacher_loin(i: int, cacher: bool) -> void:
	if _caches_loin.size() != _vehicules.size():
		_caches_loin.resize(_vehicules.size())
		_caches_loin.fill(0)
	if cacher == (_caches_loin[i] == 1):
		return
	var v: Node3D = _vehicules[i][0]
	if cacher:
		if not v.visible:
			return              # (déjà caché pour une autre raison : rien à remontrer plus tard)
		v.visible = false
		_caches_loin[i] = 1
		if i < _corps.size():
			_corps_actif(i, false)
	else:
		v.visible = true
		_caches_loin[i] = 0


## Portée des véhicules changée en jeu (régulateur) : la ligne et son noyau.
func regler_portee_vehicules(d: float) -> void:
	if absf(d - _vehicules_jusqua) < 1.0:
		return
	_vehicules_jusqua = d
	if _noyau != null and not _rids_loin.is_empty():
		# (ligne qui tourne : posée juste avant sa prochaine étape — set_lointains remontre les nœuds lointains à leur
		# dernière place, celle d'avant leur passage au MultiMesh ; appelée du domaine après l'étape, une image les
		# montrait figés jusqu'à 28 m en arrière, sous ou au-dessus du câble — régulateur au dernier cran, banc_accroche)
		if is_inside_tree() and is_processing():
			_lointains_a_poser = true
			return
		_noyau.set_lointains(_rids_loin, _rels_loin, LOINTAINS_DES, d)
		_repos_apres_lointains()


var _lointains_a_poser: bool = false


## set_lointains remontre tous les nœuds que le noyau avait cachés au loin : sur une ligne au repos (plus avancée),
## ils restaient dessinés, figés — les 60 sièges de Bollin au PC, quelle que soit la distance (bench_vehicules_lointains
## NOYAU=1). Recachés ici ; la reprise les remontre (_process_corps).
func _repos_apres_lointains() -> void:
	# (set_lointains vient aussi du fil de construction : la suite sur le fil principal)
	if OS.get_thread_caller_id() != OS.get_main_thread_id():
		call_deferred("_repos_apres_lointains")
		return
	if is_inside_tree() and not is_processing() and get_meta("au_repos", false) == true:
		lointains_au_repos()


## (Sans passer par la scène : le contenu peut être hors de la scène, sur
## l'autre fil.) Repère de `n` dans celui de son ancêtre `anc`.
static func _relatif(anc: Node, n: Node) -> Transform3D:
	var xf: Transform3D = Transform3D.IDENTITY
	while n != anc and n != null:
		if n is Node3D:
			xf = (n as Node3D).transform * xf
		n = n.get_parent()
	return xf


## `n` et ses parents jusqu'à `anc` visibles.
static func _visible_sous(n: Node, anc: Node) -> bool:
	while n != anc and n != null:
		if n is Node3D and not (n as Node3D).visible:
			return false
		n = n.get_parent()
	return true


## Pièce de détail (garde-corps, ressorts…) ou sous une telle pièce.
func _sous_detail(n: Node, v0: Node) -> bool:
	while n != null and n != v0:
		if n.has_meta("detail"):
			return true
		n = n.get_parent()
	return false


## Copie d'un maillage retournée en x (faces remises dans le bon sens).
static var _miroirs: Dictionary = {}


func _maillage_miroir(m: Mesh) -> Mesh:
	var cle: int = m.get_instance_id()
	_caches_verrou.lock()
	var deja: Array = _miroirs.get(cle, [])
	_caches_verrou.unlock()
	if not deja.is_empty() and is_instance_valid(deja[0]) and deja[0] == m:
		return deja[1]
	var out: ArrayMesh = ArrayMesh.new()
	for si in range(m.get_surface_count()):
		var a: Array = MeshMerge.tableaux(m, si).duplicate()
		var v: PackedVector3Array = (a[Mesh.ARRAY_VERTEX] as PackedVector3Array).duplicate()
		for k in range(v.size()):
			v[k].x = -v[k].x
		a[Mesh.ARRAY_VERTEX] = v
		if a[Mesh.ARRAY_NORMAL] != null:
			var nn: PackedVector3Array = (a[Mesh.ARRAY_NORMAL] as PackedVector3Array).duplicate()
			for k in range(nn.size()):
				nn[k].x = -nn[k].x
			a[Mesh.ARRAY_NORMAL] = nn
		if a[Mesh.ARRAY_TANGENT] != null:
			var tg: PackedFloat32Array = (a[Mesh.ARRAY_TANGENT] as PackedFloat32Array).duplicate()
			for k in range(0, tg.size(), 4):
				tg[k] = -tg[k]
				tg[k + 3] = -tg[k + 3]
			a[Mesh.ARRAY_TANGENT] = tg
		if a[Mesh.ARRAY_INDEX] != null:
			var ix: PackedInt32Array = (a[Mesh.ARRAY_INDEX] as PackedInt32Array).duplicate()
			for k in range(0, ix.size() - 2, 3):
				var t: int = ix[k + 1]
				ix[k + 1] = ix[k + 2]
				ix[k + 2] = t
			a[Mesh.ARRAY_INDEX] = ix
		else:
			for nom in [Mesh.ARRAY_VERTEX, Mesh.ARRAY_NORMAL, Mesh.ARRAY_TANGENT, Mesh.ARRAY_COLOR, Mesh.ARRAY_TEX_UV, Mesh.ARRAY_TEX_UV2]:
				if a[nom] == null:
					continue
				var pa = a[nom].duplicate()
				var w: int = 4 if nom == Mesh.ARRAY_TANGENT else 1
				var nb: int = pa.size() / w
				for k in range(0, nb - 2, 3):
					for c in range(w):
						var t2 = pa[(k + 1) * w + c]
						pa[(k + 1) * w + c] = pa[(k + 2) * w + c]
						pa[(k + 2) * w + c] = t2
				a[nom] = pa
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
		out.surface_set_material(si, m.surface_get_material(si))
	_caches_verrou.lock()
	_miroirs[cle] = [m, out]
	_caches_verrou.unlock()
	return out


## Corps de collision du véhicule i actif ou non : un corps qui ne suit plus son véhicule (au loin, ou véhicule
## allégé) restait où il était, invisible, et l'on s'y cognait ou s'y faisait emporter.
func _corps_actif(i: int, actif: bool) -> void:
	if i >= _corps.size() or _corps[i] == null:
		return
	var co: StaticBody3D = _corps[i][0]
	var couche: int = CollisionsJeu.COUCHE_VEHICULE if actif and not construction_cachee else 0
	if co.collision_layer != couche:
		co.collision_layer = couche


## Portes d'une cabine ouvertes ou fermées : collisions des vantaux (noyau C++).
func _portes_corps(i: int, ouvert: bool) -> void:
	if i < _corps.size() and _corps[i] != null:
		for cs in _corps[i][1]:
			(cs as CollisionShape3D).disabled = ouvert


# --- véhicules vus de loin (PWA, sans noyau) : VehiculesLod ------------------------------------------
var _lod_mm: Array = []                 # MultiMesh L1, L2
var _lod_b1: PackedFloat32Array = PackedFloat32Array()   # tampons d'instances (12 flottants par véhicule)
var _lod_b2: PackedFloat32Array = PackedFloat32Array()
var _lod_niv: PackedInt32Array = PackedInt32Array()
var _lod_slot: PackedInt32Array = PackedInt32Array()     # place du véhicule dans le tampon de son niveau
var _lod_nb: PackedInt32Array = PackedInt32Array()       # véhicules par niveau (L1, L2)
var _lod_qui: Array = []                                 # place → véhicule, par niveau
var _lod_essaye: bool = false


func _lod_preparer() -> void:
	if _lod_essaye:
		return
	_lod_essaye = true
	if _vehicules.is_empty() or teleski() or not LigneRemontee.lod_voulu():
		return
	var v0: VehiculeRemontee = _vehicules[0][0]
	var cle: String = "%s|%s|%s|%s|%s" % [v0.famille, v0.livree, v0.teinte, str(v0.pince_a108), v0.style_tph]
	var al: float = v0.h_susp_cabine - VehiculeRemontee.H_SUSP_CABINE if v0.cabine else 0.0
	var ms: Array = [VehiculesLod.maillage(cle, "L1", not sens_droite, al), VehiculesLod.maillage(cle, "L2", not sens_droite, al)]
	if ms[0] == null or ms[1] == null:
		return
	var lh: float = longueur_h()
	var ymin: float = minf(terrain(0.0), terrain(lh)) - 60.0
	var ymax: float = maxf(terrain(0.0), terrain(lh)) + 160.0
	var boite: AABB = AABB(Vector3(-voie - 12.0, ymin, -lh - l_gare - 30.0), Vector3(2.0 * voie + 24.0, ymax - ymin, lh + 2.0 * l_gare + 60.0))
	var vide: PackedFloat32Array = PackedFloat32Array()
	vide.resize(_vehicules.size() * 12)
	vide.fill(0.0)
	for k in range(2):
		var mm: MultiMesh = MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = ms[k]
		mm.instance_count = _vehicules.size()
		mm.custom_aabb = boite
		RenderingServer.multimesh_set_buffer(mm.get_rid(), vide)
		mm.visible_instance_count = 0
		var mmi: MultiMeshInstance3D = MultiMeshInstance3D.new()
		mmi.name = "VehiculesLod%d" % (k + 1)
		mmi.multimesh = mm
		mmi.layers = 1 | Cabin.LAYER_VOIE
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		(_vehicules[0][0] as Node).get_parent().add_child(mmi)      # (même repère que les véhicules)
		_lod_mm.append(mm)
	_lod_b1 = vide.duplicate()
	_lod_b2 = vide.duplicate()
	_lod_niv.resize(_vehicules.size())
	_lod_niv.fill(0)
	_lod_slot.resize(_vehicules.size())
	_lod_slot.fill(-1)
	_lod_nb = PackedInt32Array([0, 0])
	var q1: PackedInt32Array = PackedInt32Array()
	q1.resize(_vehicules.size())
	_lod_qui = [q1, q1.duplicate()]


## La PWA (et son mode allégé du web) : véhicules lointains par VehiculesLod, pas de relais par véhicule.
static func lod_voulu_pwa() -> bool:
	return OS.has_feature("web")


## Bancs : les niveaux allégés de la PWA sans export web (bench_vehicules_lointains).
static var lod_force: bool = false


static func lod_voulu() -> bool:
	return lod_force or OS.has_feature("web") or PerfManager.allege or "--lod-vehicules" in OS.get_cmdline_user_args()


## Pièces des pylônes vues de loin (portée `portee`, le fût et sa tête : même géométrie de près
## comme de loin) fusionnées une fois pour toute la ligne, à sa construction, par matériau : quelques
## appels par ligne au lieu de trois par pylône et par passe (relevé du 06/11/2026 : 358 appels pour
## 149 pylônes vus en ski). Les pièces de plus courte portée (galets, plaques…) restent aux pylônes.
## PWA et mode allégé : leurs pylônes cuits, inchangés. Faux pour la cuisson (elle lit les pylônes).
static var fusion_pylones: bool = not "--sans-fusion-pylones" in OS.get_cmdline_user_args()


## Copies gardées des fusions de pylônes (la fusion lointaine les relit au lieu de la carte graphique).
static func _garder_pylones() -> bool:
	return fusion_pylones and not lod_voulu()


## Nom du nœud des pylônes fusionnés pour le loin (les portées du domaine le traitent en pylône).
const PYLONES_LOIN: String = "PylonesLoin"


static func fusionner_pylones_loin(racine: Node, portee: float) -> void:
	if not fusion_pylones or lod_voulu():
		return
	var lot: Node3D = Node3D.new()
	lot.name = PYLONES_LOIN
	var n: int = 0
	for py in racine.get_children():
		if not (py is PyloneRemontee or py is PyloneTreillis) or not (py as Node3D).visible:
			continue
		for mi0 in (py as Node).find_children("*", "MeshInstance3D", true, false):
			var mi: MeshInstance3D = mi0
			if mi.visibility_range_end != portee or not mi.visible or mi.get_child_count() > 0 \
					or mi.has_meta(MeshMerge.SANS_FUSION):
				continue
			# (seulement ce dont on a la copie processeur : relu sur la carte depuis le fil de construction, un
			# maillage revenait vide et le pylône disparaissait — P1 et P3 de l'Olympique, retour du 06/11/2026)
			if mi.mesh == null or not MeshMerge.a_copie(mi.mesh):
				continue
			# repère de la racine (hors de la scène pendant la construction : pas de global_transform)
			var xf: Transform3D = mi.transform
			var cache: bool = false
			var p: Node = mi.get_parent()
			while p != racine and p != null:
				if p is Node3D:
					xf = (p as Node3D).transform * xf
					cache = cache or not (p as Node3D).visible
				p = p.get_parent()
			if cache or p == null:
				continue
			mi.get_parent().remove_child(mi)
			mi.transform = xf
			lot.add_child(mi)
			n += 1
	if n > 0:
		racine.add_child(lot)
		MeshMerge.merge(lot, [], "PyloneLoin")
	else:
		lot.free()
	# copies des pièces restées aux pylônes : plus utiles
	for py2 in racine.get_children():
		if py2 is PyloneRemontee or py2 is PyloneTreillis:
			for mi2 in (py2 as Node).find_children("*", "MeshInstance3D", true, false):
				if (mi2 as MeshInstance3D).mesh != null and String(mi2.name).begins_with("Pylone"):
					MeshMerge.oublier((mi2 as MeshInstance3D).mesh)


## PWA : de loin, un maillage allégé à la place du pylône, par les portées de visibilité.
func _pylone_lod(py: PyloneRemontee) -> void:
	if not LigneRemontee.lod_voulu():
		return
	var m: ArrayMesh = VehiculesLod.pylone(String(name), String(py.name))
	if m == null:
		return
	var t: Array = m.surface_get_arrays(0)
	var v: PackedVector3Array = t[Mesh.ARRAY_VERTEX]
	# (cuit sur le relief à 25 m : sur le relief fin, le pied descend jusqu'à 2,6 m plus bas et la tête suivait, sous le
	# câble ; la tête allégée est calée sur la vraie, le fût s'allonge d'autant — Tovière P8, 02/12/2026)
	var haut_vrai: float = -INF
	for vi in py.find_children("*", "MeshInstance3D", true, false):
		var bb: AABB = (vi as MeshInstance3D).get_aabb()
		var xf: Transform3D = Transform3D.IDENTITY
		var nd: Node = vi
		while nd != null and nd != py:
			xf = (nd as Node3D).transform * xf
			nd = nd.get_parent()
		haut_vrai = maxf(haut_vrai, (xf * bb).end.y)
	var haut_l2: float = -INF
	for q in v:
		haut_l2 = maxf(haut_l2, q.y)
	var dy: float = haut_vrai - haut_l2 if haut_vrai > 2.0 and absf(haut_vrai - haut_l2) < 12.0 else 0.0
	for i in range(v.size()):
		var q2: Vector3 = v[i]
		if q2.y > minf(3.0, haut_l2 * 0.5):
			q2.y += dy
		v[i] = py.transform * q2
	_pyl_l2.append([py, v, t[Mesh.ARRAY_COLOR], t[Mesh.ARRAY_INDEX]])
	_pyl_pres.append(0)
	py.set_meta("lod_loin", true)


## Pylônes allégés de la ligne en UN maillage, donc un appel (un par pylône sinon : 150 appels à
## Tovière, relevés du 04/11/2026) ; celui qui est près sort du maillage et le vrai prend sa place.
var _pyl_l2: Array = []                 # [pylône, sommets dans le repère de la ligne, couleurs, indices]
var _pyl_pres: PackedByteArray = PackedByteArray()
var _pyl_mi: MeshInstance3D = null
var _pyl_t: float = 0.0


func _pyl_reconstruire() -> void:
	if _pyl_l2.is_empty():
		return
	if _pyl_mi == null:
		_pyl_mi = MeshInstance3D.new()
		_pyl_mi.name = "PyloneLod_ligne"
		_pyl_mi.mesh = ArrayMesh.new()
		_pyl_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_pyl_mi.layers = 1 | Cabin.LAYER_VOIE
		_enfant(_pyl_mi)
	var v: PackedVector3Array = PackedVector3Array()
	var c: PackedColorArray = PackedColorArray()
	var ix: PackedInt32Array = PackedInt32Array()
	for k in range(_pyl_l2.size()):
		var py: PyloneRemontee = _pyl_l2[k][0]
		py.visible = _pyl_pres[k] == 1
		if _pyl_pres[k] != 0:
			continue
		var n0: int = v.size()
		v.append_array(_pyl_l2[k][1])
		c.append_array(_pyl_l2[k][2])
		var pi2: PackedInt32Array = _pyl_l2[k][3]
		var i0: int = ix.size()
		ix.resize(i0 + pi2.size())
		for j in range(pi2.size()):
			ix[i0 + j] = pi2[j] + n0
	var m: ArrayMesh = _pyl_mi.mesh
	m.clear_surfaces()
	if ix.is_empty():
		return
	var a: Array = []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = v
	a[Mesh.ARRAY_COLOR] = c
	a[Mesh.ARRAY_INDEX] = ix
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	m.surface_set_material(0, VehiculesLod.materiau_pylones())


## Quatre fois par seconde : quels pylônes sont assez près pour être les vrais (1), pour le niveau L1 (2), sinon
## le L2 (0) ?
func _pyl_maj(delta: float) -> void:
	if _pyl_l2.is_empty():
		return
	_pyl_t -= delta
	if _pyl_t > 0.0:
		return
	_pyl_t = 0.25
	_demander_l1()
	var change: bool = false
	for k in range(_pyl_l2.size()):
		var q: Vector3 = (_pyl_l2[k][0] as Node3D).position
		var d2: float = Vector2(q.x - point_vue.x, q.z - point_vue.z).length_squared()
		var r: float = VehiculesLod.PYLONE_DES + (15.0 if _pyl_pres[k] == 1 else 0.0)
		var pres: int = 1 if not vue_active or d2 < r * r else 0
		if pres == 0 and k < _pyl_l1.size() and not (_pyl_l1[k] as Array).is_empty():
			var r1: float = PYLONE_L1_DES + (15.0 if _pyl_pres[k] == 2 else 0.0)
			if d2 < r1 * r1:
				pres = 2
		if pres != _pyl_pres[k]:
			_pyl_pres[k] = pres
			change = true
	if change:
		_pyl_reconstruire()
		_pyl_reconstruire_l1()


## PWA : pylônes proches plus détaillés (demande d'utilisateur du 06/11/2026) — le niveau L1 (~1 200 triangles)
## de 150 m à PYLONE_L1_DES, au lieu du L2, sur les lignes construites. Fichier <ligne>.pyl1.web.cuit à côté des
## lignes cuites, téléchargé quand la ligne est construite (le premier chargement n'en porte rien). Secours 0
## seulement ; --pyl1=dossier pour l'essayer sur PC (avec --lod-vehicules).
const PYLONE_L1_DES: float = 200.0
var _pyl_l1: Array = []                 # par pylône de _pyl_l2 : [taille brute, bloc zstd de son L1] ou []
var _pyl_mi1: MeshInstance3D = null
var _l1_etat: int = 0                   # 0 rien demandé, 1 en cours, 2 reçu (ou absent)


static func _l1_dossier_essai() -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--pyl1="):
			return a.trim_prefix("--pyl1=")
	return ""


func _demander_l1() -> void:
	if _l1_etat != 0:
		return
	var essai: String = _l1_dossier_essai()
	if essai == "" and not (OS.has_feature("web") and PerfManager.secours_web == 0):
		_l1_etat = 2
		return
	_l1_etat = 1
	if essai != "":
		_l1_recu(FileAccess.get_file_as_bytes(essai.path_join("%s.pyl1.web.cuit" % name)))
		return
	var http: HTTPRequest = HTTPRequest.new()
	add_child(http)
	http.request_completed.connect(func(res: int, code: int, _h: PackedStringArray, corps: PackedByteArray) -> void:
		_l1_recu(corps if res == HTTPRequest.RESULT_SUCCESS and code == 200 else PackedByteArray())
		http.queue_free())
	var base: String = str(JavaScriptBridge.eval("new URL('cuites/',location.href).href", true))
	if http.request("%s%s.pyl1.web.cuit?v=%s" % [base, name, PNConstants.VERSION_APP]) != OK:
		http.queue_free()
		_l1_etat = 2


## (on ne garde que les blocs compressés de chaque pylône : décompressés seulement à la reconstruction, pour
## les pylônes en L1 — le tas wasm montait d'un palier avec tout le fichier décodé, mesure du 06/11/2026)
func _l1_recu(b: PackedByteArray) -> void:
	_l1_etat = 2
	if b.size() < 8 or not is_inside_tree() or _pyl_l2.is_empty():
		return
	var d: Variant = bytes_to_var(b)
	if not (d is Dictionary) or int((d as Dictionary).get("version", 0)) != 2:
		return
	var par_nom: Dictionary = {}
	for e in d["pylones"]:
		par_nom[String(e["nom"])] = [int(e["n"]), e["z"]]
	_pyl_l1.clear()
	for k in range(_pyl_l2.size()):
		_pyl_l1.append(par_nom.get(String((_pyl_l2[k][0] as Node).name), []))
	_pyl_t = 0.0


func _pyl_reconstruire_l1() -> void:
	if _pyl_l1.is_empty():
		return
	if _pyl_mi1 == null:
		_pyl_mi1 = MeshInstance3D.new()
		_pyl_mi1.name = "PyloneLod1_ligne"
		_pyl_mi1.mesh = ArrayMesh.new()
		_pyl_mi1.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_pyl_mi1.layers = 1 | Cabin.LAYER_VOIE
		_enfant(_pyl_mi1)
	var v: PackedVector3Array = PackedVector3Array()
	var c: PackedColorArray = PackedColorArray()
	var ix: PackedInt32Array = PackedInt32Array()
	for k in range(mini(_pyl_l1.size(), _pyl_pres.size())):
		if _pyl_pres[k] != 2 or (_pyl_l1[k] as Array).is_empty():
			continue
		var L: Variant = bytes_to_var((_pyl_l1[k][1] as PackedByteArray).decompress(int(_pyl_l1[k][0]), FileAccess.COMPRESSION_ZSTD))
		if not (L is Dictionary):
			continue
		var py: PyloneRemontee = _pyl_l2[k][0]
		var n0: int = v.size()
		var lv: PackedVector3Array = L["v"]
		for p0 in lv:
			v.append(py.transform * p0)
		c.append_array(L["c"])
		var pi2: PackedInt32Array = L["i"]
		var i0: int = ix.size()
		ix.resize(i0 + pi2.size())
		for j in range(pi2.size()):
			ix[i0 + j] = pi2[j] + n0
	var m: ArrayMesh = _pyl_mi1.mesh
	m.clear_surfaces()
	if ix.is_empty():
		return
	var a: Array = []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = v
	a[Mesh.ARRAY_COLOR] = c
	a[Mesh.ARRAY_INDEX] = ix
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	m.surface_set_material(0, VehiculesLod.materiau_pylones())


## Pose le véhicule i au niveau `niv` (0 : le vrai ; 1, 2 : allégés ; 3 : rien). Vrai si un tampon a changé.
func _lod_niveau(i: int, niv: int, d2: float) -> bool:
	var ancien: int = _lod_niv[i]
	var v: VehiculeRemontee = _vehicules[i][0]
	var change: bool = false
	if ancien != niv:
		_lod_niv[i] = niv
		v.visible = niv == 0
		if niv != 0:
			_corps_actif(i, false)
		if ancien == 1 or ancien == 2:
			_lod_oter(i, ancien - 1)
			change = true
		if niv == 1 or niv == 2:
			_lod_slot[i] = _lod_nb[niv - 1]
			_lod_qui_poser(niv - 1, _lod_nb[niv - 1], i)
			_lod_nb[niv - 1] += 1
	if niv == 1 or niv == 2:
		# (au-delà de 250 m, une image sur quatre, comme les véhicules complets)
		if ancien == niv and d2 > 62500.0 and (i + _tour) % 4 != 0:
			return change
		var xf: Transform3D = _lod_pose(i)
		var o: int = _lod_slot[i] * 12
		var x: PackedFloat32Array = PackedFloat32Array([xf.basis.x.x, xf.basis.y.x, xf.basis.z.x, xf.origin.x,
			xf.basis.x.y, xf.basis.y.y, xf.basis.z.y, xf.origin.y, xf.basis.x.z, xf.basis.y.z, xf.basis.z.z, xf.origin.z])
		for c2 in range(12):
			if niv == 1:
				_lod_b1[o + c2] = x[c2]
			else:
				_lod_b2[o + c2] = x[c2]
		change = true
	return change


## Place `slot` du niveau `k` → véhicule `i`. (Retour d'essai PWA du 21/11/2026, vidéo iPad, gare aval de Bellevarde :
## « des sièges figés au milieu de sièges qui marchent ». Écrit `(_lod_qui[k] as PackedInt32Array)[slot] = i`, la
## conversion faisait une COPIE du tableau compact : la table place → véhicule restait à zéro, _lod_oter déplaçait les
## données du dernier allégé dans la place libérée sans le dire à son véhicule, qui écrivait ensuite hors du compte —
## l'instance déplacée restait dessinée, figée, à sa dernière place ; une pile de sièges allégés devant la gare.)
func _lod_qui_poser(k: int, slot: int, i: int) -> void:
	var q: PackedInt32Array = _lod_qui[k]
	q[slot] = i
	_lod_qui[k] = q


## Instances tassées au début du tampon : le MultiMesh ne dessine que `visible_instance_count`. (Une
## instance mise à l'échelle zéro compte quand même tous ses triangles : 253 000 en L1 pour rien à
## Tovière, relevés du 04/11/2026.) Le dernier véhicule du niveau prend la place libérée.
func _lod_oter(i: int, k: int) -> void:
	var s0: int = _lod_slot[i]
	var der: int = _lod_nb[k] - 1
	if s0 != der:
		for c in range(12):
			if k == 0:
				_lod_b1[s0 * 12 + c] = _lod_b1[der * 12 + c]
			else:
				_lod_b2[s0 * 12 + c] = _lod_b2[der * 12 + c]
		var q: int = (_lod_qui[k] as PackedInt32Array)[der]
		_lod_qui_poser(k, s0, q)
		_lod_slot[q] = s0
	_lod_nb[k] = der
	_lod_slot[i] = -1


## Pose de repos du véhicule : mêmes point et cap que _placer, sans balancement.
func _lod_pose(i: int) -> Transform3D:
	var s: float = _vehicules[i][1]
	var pt: Array = point(s)
	var en_ligne: bool = zone(s)[0] == "ligne"
	if jumele():
		pt[0] = _pos_vehicule(i, s)
	if _n_appuis >= 2 and en_ligne:
		var p0: Vector3 = pt[0]
		pt[0] = point_porteur(s) if tricable() else p0 - Vector3(0, _fleche_affichee(-p0.z, _cote(p0) == signf(_x_brin(true))), 0)
	var dirh: Vector3 = pt[1] if en_ligne else (point(s + 1.5)[0] as Vector3) - (point(s - 1.5)[0] as Vector3)
	if jumele():
		dirh = _corde_jumele(i, s)
	dirh.y = 0.0
	if dirh.length() < 0.001:
		dirh = Vector3.FORWARD
	# (comme _placer : véhicule en miroir sur les lignes « Gauche », perches du magasin sur la glissière — retour
	# d'essai PWA du 29/11/2026 : « la perche quitte le câble vers le bas et y revient d'un coup »)
	var b: Basis = Basis.looking_at(dirh.normalized(), Vector3.UP)
	if not sens_droite:
		b = b * Basis.from_scale(Vector3(-1, 1, 1))
	if not _au_magasin.is_empty() and _au_magasin[i] >= 0.0:
		pt[0] = vers_ligne_aval(TeleskiGare.new(self).rail_local(s)) + Vector3(0, 0.10, 0)
	return Transform3D(b, pt[0])


var _temps_s: PackedFloat64Array = PackedFloat64Array()
var _temps_t: PackedFloat64Array = PackedFloat64Array()


## Vitesse du véhicule i le long du câble (m/s, repère de la ligne).
func _marche(i: int) -> Vector3:
	var s: float = _vehicules[i][1]
	return (_point_cable(s)[1] as Vector3).normalized() * vitesse_en(s) * regime()


func _etape_gdscript(delta: float) -> void:
	if _lod_au_repos:
		_lod_au_repos = false
		for kr in range(_lod_mm.size()):
			(_lod_mm[kr] as MultiMesh).visible_instance_count = _lod_nb[kr]
	var tkd: bool = not _au_magasin.is_empty()
	var par_temps: bool = not tkd and _tab_s.size() > 1
	var t_boucle: float = (_tab_s.size() - 1) * 0.05
	for i in range(_vehicules.size()):
		if tkd and _au_magasin[i] >= 0.0:
			continue
		var s: float = _vehicules[i][1]
		# temps de parcours, pas distance cumulée : à grands pas (images longues, lignes lointaines), s += v·dt
		# passait les zones lentes de travers et les véhicules finissaient collés (retour d'utilisateur, 04/11/2026)
		if par_temps:
			if _temps_s.size() != _vehicules.size():
				_temps_s.resize(_vehicules.size())
				_temps_t.resize(_vehicules.size())
				_temps_s.fill(-1.0)
			if _temps_s[i] != s:
				_temps_t[i] = _t_de_s(s)
			_temps_t[i] = fposmod(_temps_t[i] + regime() * delta, t_boucle)
			var s_t: float = _s_de_t(_temps_t[i])
			_vehicules[i][1] = s_t
			_temps_s[i] = s_t
			continue
		var ds: float = vitesse_en(s) * regime() * delta
		# TKD : la perche qui redescend a contourné la poulie ; à sa sortie, côté montée, elle se débraye
		# sur la glissière du magasin
		var s_deb: float = s_debrayage()
		if tkd and fposmod(s_deb - s, longueur_boucle) <= ds:
			_au_magasin[i] = s_deb
			_vehicules[i][1] = s_deb
			retours_magasin += 1
			continue
		_vehicules[i][1] = fposmod(s + ds, longueur_boucle)
	if tkd:
		_maj_magasin(delta)
	_charges_ponctuelles()
	# niveau de détail par véhicule (point de vue posé par le domaine) :
	# invisible au-delà de 700 m → pas déplacé ; 250 à 700 m → une image sur
	# quatre, sans balancement ; près → chaque image
	_tour = (_tour + 1) % 4
	_lod_preparer()
	var lod_change: bool = false
	for i in range(_vehicules.size()):
		_corps_proche = true
		if vue_active:
			var q: Vector3 = _point_cable(_vehicules[i][1])[0]
			var d2: float = Vector2(q.x - point_vue.x, q.z - point_vue.z).length_squared()
			_corps_proche = d2 < 60.0 * 60.0
			if _lod_mm.size() == 2:
				var niv: int = 0
				if d2 > _vehicules_jusqua * _vehicules_jusqua:
					niv = 3
				elif d2 > VehiculesLod.DES_L2 * VehiculesLod.DES_L2:
					niv = 2
				elif d2 > VehiculesLod.DES_L1 * VehiculesLod.DES_L1:
					niv = 1
				# en gare, à l'approche : les vraies cabines, pas les allégées (retour d'utilisateur du 10/11/2026)
				if niv > 0 and d2 < VehiculesLod.DES_L2 * VehiculesLod.DES_L2 and zone(_vehicules[i][1])[0] != "ligne":
					niv = 0
				if _lod_niveau(i, niv, d2):
					lod_change = true
				if niv > 0:
					continue
			if d2 > _vehicules_jusqua * _vehicules_jusqua:
				_cacher_loin(i, true)
				continue
			var vl: VehiculeRemontee = _vehicules[i][0]
			var revient: bool = not vl.visible
			_cacher_loin(i, false)
			if d2 > 250.0 * 250.0:
				# (remontré : posé tout de suite, il restait jusqu'à trois images là où il avait été caché)
				if (i + _tour) % 4 != 0 and not revient:
					# (entre deux poses, il file droit à la vitesse du câble : figé trois images puis avancé d'un coup,
					# 0,23 m, chacun à son tour, les perches d'un téléski sautillaient en ligne — retour du 27/12/2026)
					if vl.marche_loin == Vector3.ZERO:
						vl.marche_loin = _marche(i)
					vl.position += vl.marche_loin * delta
					continue
				if revient and teleski() and vl.meca_perche != null:
					PercheMeca.oublier(vl)
				var dt0: float = _dt
				# (téléskis : la perche lâchée finit de rentrer, au lieu de se replier d'un coup)
				_dt = 4.0 * dt0 if teleski() else 0.0
				_placer(i)
				_dt = dt0
				vl.marche_loin = _marche(i)
				continue
			vl.marche_loin = Vector3.ZERO
		elif _lod_mm.size() == 2 and _lod_niveau(i, 0, 0.0):
			lod_change = true
		if not vue_active:
			_cacher_loin(i, false)
		_placer(i)
	if lod_change:
		RenderingServer.multimesh_set_buffer((_lod_mm[0] as MultiMesh).get_rid(), _lod_b1)
		RenderingServer.multimesh_set_buffer((_lod_mm[1] as MultiMesh).get_rid(), _lod_b2)
		(_lod_mm[0] as MultiMesh).visible_instance_count = _lod_nb[0]
		(_lod_mm[1] as MultiMesh).visible_instance_count = _lod_nb[1]


## Appuis du câble (nez des gares, têtes de pylônes) et charges moyennes,
## pour la flèche locale sous chaque véhicule (retour d'utilisateur, 23/10/2026 :
## « tenir compte du poids ponctuel et local de chaque siège et cabine »).
## Va-et-vient à pylônes (Grande Motte, Fornet) : la flèche des porteurs s'appuie aux bouts des sabots.
## Longueur du sabot de nez au-delà du nez de gare (porteurs posés dessus) ; 0 sans sabot cintré.
func bout_sabot_nez(_aval: bool) -> float:
	return 0.0


func sabots_tph() -> bool:
	return vaetvient() and not (self is Funival) and not pylones.is_empty()


## Portée `ip` d'appuis posés aux bouts des sabots : les impaires sont les sabots eux-mêmes.
func portee_sur_sabot(ip: int) -> bool:
	return (tricable() or sabots_tph()) and ip % 2 == 1


func _preparer_charges() -> void:
	_appuis = PackedFloat32Array()
	for p in _points_appui():
		_appuis.append(float(p[0]))
	if tricable() or (vaetvient() and not (self is Funival)):
		# le porteur repose sur tout le sabot : pas de flèche sur sa longueur. Téléphériques aussi (audit
		# du 14/11/2026 : appuyée au centre du pylône, la flèche passait le chariot 0,59 m sous le sabot et
		# le chemin de la cabine y faisait un coude de 2P/H = 8,7°, 4-5° de balancement parasite)
		# (3S : aux nez aussi, le porteur repose sur le sabot de nez jusqu'à son bout, NEZ_3S + 1 m — appuyée au nez,
		# la flèche de la première portée le creusait dans le sabot : « le câble du 3S a tendance à rentrer à
		# l'intérieur des supports qui sont en sortie des gares », retour d'utilisateur du 28/11/2026)
		# (téléphériques : du bout du sabot cintré de nez, bout_sabot_nez — appuyée au nez, la flèche de la première
		# portée sous la cabine creusait les porteurs dans le sabot, dans les quatre gares : « au TPH Grande Motte et
		# Fornet, haut et bas, les câbles rentrent dans les supports, comme au 3S », retour d'utilisateur du 01/12/2026)
		_appuis = PackedFloat32Array([NEZ_3S + 1.0 if tricable() else bout_sabot_nez(true)])
		for p2 in pylones:
			# (3S : les bouts réels de la poutre, décentrée sur l'ouvrage — l_aval / l_amont ; centrés, les appuis
			# laissaient un bout du sabot dans la portée, porteurs et tracteur creusés jusqu'à 0,48 m sous lui)
			var bs2: Vector2 = bouts_sabot_3s(p2) if tricable() else Vector2(float(p2["d"]) - sabot_vv() * 0.5, float(p2["d"]) + sabot_vv() * 0.5)
			_appuis.append(bs2.x)
			_appuis.append(bs2.y)
		_appuis.append(longueur_h() - (NEZ_3S + 1.0 if tricable() else bout_sabot_nez(false)))
	_n_appuis = mini(_appuis.size(), 48)
	_tension = tension_h()
	var e: float = maxf(espacement, 8.0)
	# (flèche locale par véhicule près du point de vue : zone_locale ; le câble, les pinces et les véhicules
	# suivent la même flèche)
	_w_veh = [0.0, 0.0]
	_calculer_dw_max()
	_w_veh = _w_charge()
	_calculer_w_ref()
	var packs: Array = []
	for k in range(12):
		var q: Vector4 = Vector4.ZERO
		for c in range(4):
			var j: int = k * 4 + c
			q[c] = _appuis[j] if j < _n_appuis else 0.0
		packs.append(q)
	for m in _mats_charges():
		m.set_shader_parameter("appuis", PackedVector4Array(packs))
		m.set_shader_parameter("n_appuis", _n_appuis)
		m.set_shader_parameter("signe_montee", signf(_x_brin(true)))
		_axe_nuanceur(m)
		m.set_shader_parameter("w_m", _w_veh[0])
		m.set_shader_parameter("w_d", _w_veh[1])
		m.set_shader_parameter("zone_mode", zone_locale())
		m.set_shader_parameter("w_ref_m", _w_ref[0])
		m.set_shader_parameter("w_ref_d", _w_ref[1])
		m.set_shader_parameter("zone_loc", _zone_loc)


func _mats_charges() -> Array:
	return [_mat_cable] if _mat_porteurs == null else [_mat_cable, _mat_porteurs]


## Poids d'un véhicule (N), passagers compris en montée — mêmes charges
## que la chaînette (_parametres_chainette).
func _poids_vehicule(montee: bool) -> float:
	return (masse_vehicule() + OccupationRemontees.PAX_KG * places_vehicule() * occupation(montee)) * 9.81


const CHARGES_PONCTUELLES: bool = false
## 3S : 1 à 3 cabines par portée de 700 m, chacune creuse les porteurs de plusieurs mètres (8,9 m pour une
## cabine pleine au milieu de la portée de 742 m) : charges ponctuelles, comme au téléphérique, au lieu
## d'un poids réparti (audit du 14/11/2026). Les monocâbles gardent le poids réparti (câble immobile).
func charges_ponctuelles_actives() -> bool:
	return CHARGES_PONCTUELLES or tricable() or zone_locale()


## Monocâbles : près du point de vue, chaque véhicule fléchit le câble à sa place, de son poids réel (passagers
## compris), la charge de référence répartie (_w_ref) retirée ; plus loin, l'écart de charge réparti (_w_veh). Câble,
## pinces et véhicules suivent la même flèche. Coupée le 19/11/2026 (oscillation à ~1 Hz jugée gênante), rallumée le
## 24/11 (« physique parfaite » ; physique_cables.sage, H = 300 kN : cassure 1,2° à 3,1°, 3 à 20 cm en un point fixe).
## Pas le 3S ni les téléphériques (charges cabine par cabine), ni les téléskis, ni la marche pulsée (retour du 11/12).
func zone_locale() -> bool:
	return not (tricable() or vaetvient() or teleski() or pulsee())


var _w_ref: Array = [0.0, 0.0]         # charge de référence des véhicules / H (1/m), géométrie précalculée
var _zone_loc: Vector2 = Vector2(1.0, 0.0)


func _calculer_w_ref() -> void:
	_w_ref = [0.0, 0.0]
	if not zone_locale() or _tension <= 0.0:
		return
	var e: float = maxf(espacement, 8.0)
	var m_v: float = masse_vehicule()
	_w_ref = [(m_v + 80.0 * places_vehicule() * OCCUPATION) * 9.81 / e / _tension, m_v * 9.81 / e / _tension]


## Poids réel de chaque véhicule (passagers dessinés), pour le noyau : refait toutes les 2 s.
var _poids_t: float = 99.0
func _maj_poids_vehicules(delta: float) -> void:
	_poids_t += delta
	if _poids_t < 2.0 or _noyau == null or not zone_locale() or not _noyau.has_method("set_poids_vehicules"):
		return
	_poids_t = 0.0
	var xm: float = signf(_x_brin(true))
	var p: PackedFloat32Array = PackedFloat32Array()
	p.resize(_vehicules.size())
	var m_v: float = masse_vehicule()
	for i in range(_vehicules.size()):
		var pc: Vector3 = _point_cable(float(_vehicules[i][1]))[0]
		var montee: bool = _cote(pc) == xm
		p[i] = (m_v + OccupationRemontees.PAX_KG * passagers(i, montee)) * 9.81 / _tension
	_noyau.set_poids_vehicules(p)


## Sièges sans bulle vides sur leur brin du moment, pour le noyau C++ (garde-corps relevé) : 5 fois par seconde
## (le changement de brin se fait sur la poulie, garde-corps déjà relevé).
var _vides_t: float = 99.0
func _maj_sieges_vides(delta: float) -> void:
	_vides_t += delta
	if _vides_t < 0.2 or _noyau == null or teleski() or _vehicules.is_empty() or not _noyau.has_method("set_sieges_vides"):
		return
	_vides_t = 0.0
	var v0: VehiculeRemontee = _vehicules[0][0]
	if v0 == null or v0.cabine or v0._bulle != null:
		return
	var xm: float = signf(_x_brin(true))
	var o: PackedByteArray = PackedByteArray()
	o.resize(_vehicules.size())
	for i in range(_vehicules.size()):
		var pc: Vector3 = _point_cable(float(_vehicules[i][1]))[0]
		o[i] = 1 if passagers(i, _cote(pc) == xm) == 0 else 0
		if crete != null and crete.avance(i, _cote(pc) == xm) > -TelesiegeCrete.LEVE_GARDE_CORPS:
			o[i] = 1             # (relevé avant le quai du sommet ; vide ensuite)
	_noyau.set_sieges_vides(o)


## Charges du moment : chaque véhicule en ligne, sur son brin.
func _charges_ponctuelles() -> void:
	if not charges_ponctuelles_actives() or _mat_cable == null or _n_appuis < 2:
		return
	var xm: float = signf(_x_brin(true))
	var listes: Array = [[], []]
	var en_ligne: Array = []          # [d, brin, poids / H]
	for i0 in range(_vehicules.size()):
		var s: float = s_pose(i0)
		if zone(s)[0] != "ligne":
			continue
		var p: Vector3 = _point_cable(s)[0]
		if portee_sur_sabot(_portee_de(-p.z)):
			continue                  # (portée par le sabot du pylône)
		var montee: bool = _cote(p) == xm
		var w: float = _poids_vehicule(montee) / _tension
		if zone_locale():
			w = (masse_vehicule() + OccupationRemontees.PAX_KG * passagers(i0, montee)) * 9.81 / _tension
		en_ligne.append([-p.z, 0 if montee else 1, w])
	# (même zone locale que le noyau : portées autour du point de vue, 64 véhicules par brin au plus, 600 m)
	var lo_i: int = 0
	var hi_i: int = _n_appuis - 2
	if zone_locale():
		var np: int = _n_appuis - 1
		var nb: Array = [[], []]
		for b0 in range(2):
			nb[b0].resize(np)
			nb[b0].fill(0)
		for e0 in en_ligne:
			var ip0: int = _portee_de(float(e0[0]))
			if ip0 >= 0:
				nb[int(e0[1])][ip0] += 1
		var dv: float = clampf(-point_vue.z, _appuis[0] + 0.01, _appuis[_n_appuis - 1] - 0.01)
		var i1: int = maxi(_portee_de(dv), 0)
		var cm: int = nb[0][i1]
		var cd: int = nb[1][i1]
		lo_i = i1
		hi_i = i1
		if cm > 64 or cd > 64:
			lo_i = 1
			hi_i = 0
		else:
			while true:
				var g: float = dv - _appuis[lo_i] if lo_i > 0 else 1e18
				var dr: float = _appuis[hi_i + 1] - dv if hi_i < np - 1 else 1e18
				var gauche: bool = g <= dr
				var j: int = lo_i - 1 if gauche else hi_i + 1
				if minf(g, dr) > 600.0 or j < 0 or j >= np or cm + int(nb[0][j]) > 64 or cd + int(nb[1][j]) > 64:
					break
				cm += int(nb[0][j])
				cd += int(nb[1][j])
				if gauche:
					lo_i = j
				else:
					hi_i = j
		_zone_loc = Vector2(_appuis[lo_i], _appuis[hi_i + 1]) if lo_i <= hi_i else Vector2(1.0, 0.0)
		for m0 in _mats_charges():
			m0.set_shader_parameter("zone_loc", _zone_loc)
	for e1 in en_ligne:
		if zone_locale():
			var ip1: int = _portee_de(float(e1[0]))
			if ip1 < lo_i or ip1 > hi_i:
				continue
		var l: Array = listes[int(e1[1])]
		if l.size() < 64:
			l.append(Vector2(float(e1[0]), float(e1[2])))
	_charges = listes
	# par portée : chaque véhicule ne tient compte que des charges de la
	# sienne (avant : toutes les charges du brin, pour chaque véhicule)
	_charges_portee = [{}, {}]
	for k3 in range(2):
		for c in listes[k3]:
			var ip: int = _portee_de((c as Vector2).x)
			if not _charges_portee[k3].has(ip):
				_charges_portee[k3][ip] = []
			_charges_portee[k3][ip].append(c)
	for k in range(2):
		var packs: Array = []
		var l2: Array = listes[k]
		for j in range(32):
			var a: Vector2 = l2[j * 2] if j * 2 < l2.size() else Vector2.ZERO
			var b: Vector2 = l2[j * 2 + 1] if j * 2 + 1 < l2.size() else Vector2.ZERO
			packs.append(Vector4(a.x, a.y, b.x, b.y))
		for m in _mats_charges():
			m.set_shader_parameter("charges_m" if k == 0 else "charges_d", PackedVector4Array(packs))
			m.set_shader_parameter("n_charges_m" if k == 0 else "n_charges_d", l2.size())


var _charges_portee: Array = [{}, {}]


## 3S : abscisses des sommets des porteurs dessinés (_porteurs : tous les 4 m en ligne, 0,5 m aux gares et aux sabots).
var _d_porteurs: PackedFloat32Array = PackedFloat32Array()
## Hauteur du porteur nu (y_cable) à chacun de ces sommets, [montée, descente], calculée à la première demande et
## gardée tant que les porteurs ne sont pas redessinés : c'est une donnée de la ligne construite, que le chariot de
## chaque cabine redemandait une soixantaine de fois par image (audit du 08/12/2026 : 17 µs l'une, 7 ms par image
## pour un 3S de 22 cabines).
var _y_porteurs: Array = [PackedFloat64Array(), PackedFloat64Array()]


## 3S : axe du porteur TEL QU'IL EST DESSINÉ en d (repère de la ligne) : le nuanceur creuse chaque sommet du tube de sa
## flèche et la carte graphique trace un segment droit entre deux sommets (4 m en ligne). Les galets du chariot
## roulent sur ce segment-là (retour d'utilisateur du 21/11/2026, vidéo PWA : « le câble bouge sous les galets »).
## Depuis le 24/11, le nuanceur fait aussi GLISSER le sommet le plus proche d'une charge (à moins d'un demi-pas, dans
## sa portée) jusque sous elle, le long de la pente du porteur (accrocher) : le chariot posé sur le segment entre
## sommets FIXES s'en décalait en dents de scie, une dent tous les 4 m — vidéo PWA du 28/11/2026, Olympique à
## 27 km/h : « j'ai une oscillation câble/cabine encore sur le 3S », les câbles montaient et descendaient de ~2,5 px
## toutes les 0,55 s autour de la cabine suivie. Même règle que _fleche_affichee (pinces des monocâbles, 27/11).
func y_porteur_dessine(d: float, montee: bool) -> float:
	var t: PackedFloat32Array = _d_porteurs
	if t.size() < 2:
		return y_cable(d, montee) - _fleche(d, montee)
	var n: int = t.size()
	var ys: PackedFloat64Array = _y_porteurs[0 if montee else 1]
	if ys.size() != n:
		ys.resize(n)
		ys.fill(NAN)
	var j: int = clampi(t.bsearch(d), 1, n - 1)
	var charges: Array = _charges[0 if montee else 1] if _charges.size() == 2 else []
	# sommets voisins (deux de chaque côté : un sommet glissé peut passer de l'autre côté de d), à leur place dessinée
	var pts: Array = []
	for k in range(maxi(j - 2, 0), mini(j + 2, n - 1) + 1):
		var dk: float = t[k]
		var c: float = dk
		for k2 in range(maxi(k - 1, 0), mini(k + 1, n - 1) + 1):
			if is_nan(ys[k2]):
				ys[k2] = y_cable(t[k2], montee)
		var yk: float = ys[k]
		if k > 0 and k < n - 1 and not charges.is_empty():
			var h: float = 0.5 * minf(dk - t[k - 1], t[k + 1] - dk)
			var ip: int = _portee_de(dk)
			if h > 0.0 and ip >= 0 and dk > _appuis[0] and dk < _appuis[_n_appuis - 1]:
				var meilleur: float = h
				for q in charges:
					var a: float = (q as Vector2).x
					if a <= _appuis[ip] or a >= _appuis[ip + 1]:
						continue
					if absf(a - dk) < meilleur:
						meilleur = absf(a - dk)
						c = a
				if c != dk:
					var pente: float = (ys[k + 1] - ys[k - 1]) / (t[k + 1] - t[k - 1])
					yk += pente * (c - dk)
		pts.append(Vector2(c, yk - _fleche(c, montee)))
	_y_porteurs[0 if montee else 1] = ys
	pts.sort_custom(func(u: Vector2, v: Vector2) -> bool: return u.x < v.x)
	for i in range(pts.size() - 1):
		var u0: Vector2 = pts[i]
		var u1: Vector2 = pts[i + 1]
		if d >= u0.x and d <= u1.x:
			return lerpf(u0.y, u1.y, (d - u0.x) / maxf(u1.x - u0.x, 1e-4))
	return y_cable(d, montee) - _fleche(d, montee)


## Flèche (vers le bas) de l'écart de charge réparti seul en d : celle des portées hors de la zone locale (bancs).
func fleche_repartie(d: float, montee: bool) -> float:
	var ip: int = _portee_de(d)
	if ip < 0:
		return 0.0
	return -float(_w_veh[0 if montee else 1]) * (d - _appuis[ip]) * (_appuis[ip + 1] - d) * 0.5


## Indice de la portée (entre deux appuis) qui contient d, ou −1.
func _portee_de(d: float) -> int:
	for i in range(_n_appuis - 1):
		if d >= _appuis[i] and d <= _appuis[i + 1]:
			return i
	return -1


## Flèche du câble TEL QU'IL EST DESSINÉ en d : le nuanceur ne déplace que les sommets du tube (tous les
## _pas_ligne m, 3 m en ligne) et la carte graphique trace un segment droit entre eux ; la pince posée sur la
## flèche exacte passait jusqu'à P/H × 3/4 m sous ce segment puis le rejoignait au sommet suivant — le câble
## semblait monter et descendre dans la pince immobile (retour d'utilisateur du 19/11/2026, PWA).
var _d_sommets: Array = []            # [montée, descente] : [d, y, pente, demi-pas] des sommets, d croissantes

## Depuis le 24/11 le nuanceur fait GLISSER le sommet le plus proche (à moins d'un demi-pas) jusque sous chaque
## charge (accrocher) : la pointe dessinée est alors à la flèche exacte, sur la base prolongée par la pente du sommet.
## La pince posée sur le segment entre sommets fixes (règle du 19/11) se décalait de cette pointe en dents de scie,
## une dent tous les 3 m (vidéo PWA du 27/11 : « l'oscillation verticale du câble »).
func _fleche_affichee(d: float, montee: bool) -> float:
	if _d_sommets.is_empty():
		var xm: float = signf(_x_brin(true))
		var a: Array = [[], []]
		for q in _boucle:
			if absf(q.x) > 0.01:
				(a[0 if _cote(q) == xm else 1] as Array).append(q)
		for k in range(2):
			var l: Array = a[k]
			l.sort_custom(func(u, v): return -u.z < -v.z)
			var t := PackedFloat32Array()
			var y := PackedFloat32Array()
			var pe := PackedFloat32Array()
			var h := PackedFloat32Array()
			for i in range(l.size()):
				var q: Vector3 = l[i]
				t.append(-q.z)
				y.append(q.y)
				var ip: int = maxi(i - 1, 0)
				var isu: int = mini(i + 1, l.size() - 1)
				var dz: float = -(l[isu] as Vector3).z + (l[ip] as Vector3).z
				var hh: float = 0.0
				var pp: float = 0.0
				if ip != i and isu != i and absf(dz) >= 0.05 and absf((l[isu] as Vector3).x - (l[ip] as Vector3).x) <= 0.2 * absf(dz):
					hh = 0.5 * minf(absf(q.z - (l[ip] as Vector3).z), absf((l[isu] as Vector3).z - q.z))
					pp = ((l[isu] as Vector3).y - (l[ip] as Vector3).y) / dz
				pe.append(pp)
				h.append(hh)
			a[k] = [t, y, pe, h]
		_d_sommets = a
	var e: Array = _d_sommets[0 if montee else 1]
	var t: PackedFloat32Array = e[0]
	var j: int = t.bsearch(d)
	if j <= 0 or j >= t.size() or t[j] - t[j - 1] < 1e-4:
		return _fleche(d, montee)
	var jp: int = j if absf(t[j] - d) < absf(d - t[j - 1]) else j - 1
	# (sans charges ponctuelles — téléskis, marche pulsée —, le nuanceur n'accroche aucun sommet : la pince reste sur le
	# segment dessiné. 27/12/2026 : prolongé par la pente du sommet, il décrochait de 6 cm à mi-segment près des coudes)
	var hj: float = (e[3] as PackedFloat32Array)[jp] if charges_ponctuelles_actives() else 0.0
	if hj > 0.0 and absf(t[jp] - d) < hj:
		# sommet accroché sous la charge : y dessiné = y_sommet + pente × (d − d_sommet) − flèche(d)
		var yd: float = (e[1] as PackedFloat32Array)[jp] + (e[2] as PackedFloat32Array)[jp] * (d - t[jp]) - _fleche(d, montee)
		# (la pince part de point(s), interpolé LINÉAIREMENT entre les sommets de la boucle)
		var ys: PackedFloat32Array = e[1]
		return lerpf(ys[j - 1], ys[j], (d - t[j - 1]) / (t[j] - t[j - 1])) - yd
	return lerpf(_fleche(t[j - 1], montee), _fleche(t[j], montee), (d - t[j - 1]) / (t[j] - t[j - 1]))


## Flèche locale (m, vers le bas) en d sur un brin : même calcul que le shader.
func _fleche(d: float, montee: bool) -> float:
	if _noyau != null:
		return float(_noyau.fleche_en(d, montee))
	var n: int = _n_appuis
	if n < 2 or d <= _appuis[0] or d >= _appuis[n - 1]:
		return 0.0
	var ip: int = _portee_de(d)
	if ip < 0:
		return 0.0
	var x1: float = _appuis[ip]
	var x2: float = _appuis[ip + 1]
	var l: float = maxf(x2 - x1, 0.01)
	var zm: bool = zone_locale()
	var locale: bool = zm and x1 >= _zone_loc.x - 1e-3 and x2 <= _zone_loc.y + 1e-3
	var f: float = -float((_w_ref if locale else _w_veh)[0 if montee else 1]) * (d - x1) * (x2 - d) * 0.5
	if not zm or locale:
		for c in _charges_portee[0 if montee else 1].get(ip, []):
			var a: float = (c as Vector2).x
			if a <= x1 or a >= x2:
				continue
			f += (c as Vector2).y * ((d - x1) * (x2 - a) if d < a else (a - x1) * (x2 - d)) / l
	return f + _onde(d, x1, l, montee)


# --- exploitation : poste de commande ------------------------------------------------
## Pupitre (retour d'utilisateur, 23/10/2026 : « un poste de conduite spécifique à
## chaque remontée, arrêts et redémarrages, petite, moyenne, grande vitesse,
## grande par défaut ») : comme sur un pupitre réel, marche / arrêt sur le
## frein de service, arrêt d'urgence sur le frein de poulie (à réarmer),
## référence de vitesse. Tout le mouvement suit la vitesse du câble.
const CRANS: Array = [0.4, 0.7, 1.0]          # petite, moyenne, grande vitesse
const NOMS_CRANS: Array = ["PETITE", "MOYENNE", "GRANDE"]
## Démarrage lent : environ 50 s de l'arrêt à la vitesse nominale (vidéo d'un TSD
## qui redémarre en ligne : « quasi une minute pour accélérer à fond »,
## retour d'utilisateur, 25/10/2026) — était 0,25 m/s² (20 s).
const T_DEMARRAGE: float = 50.0
const A_ARRET: float = 0.4                     # frein de service
const A_URGENCE: float = 1.5                   # frein de poulie
## Décélération du câble bornée (chantier « mécanismes réels », étape 8) : 5 ft/s² = 1,52 m/s² au plus (ANSI B77.1,
## repris par la réglementation des remontées du Colorado, 3 CCR 718-1, section des débrayables) — au-delà, les
## véhicules balancent trop et les pinces glissent. Le frein d'urgence est régulé au-dessus de A_GENOU_FREIN (il
## relâche quand la décélération monte) : la décélération croît encore avec la charge, sans jamais dépasser la borne.
const A_DECEL_MAX: float = 1.52
const A_GENOU_FREIN: float = 1.2               # ESTIMÉ
## Va-et-vient (téléphériques, Funival) : le frein de la poulie ne doit pas décélérer au-delà de 8 ft/s² = 2,44 m/s²
## sous toutes les charges prévues (ANSI B77.1-2011, téléphériques à va-et-vient).
const A_DECEL_MAX_VV: float = 2.44
## Arrêt normal : rampe du variateur à A_ARRET, tenue quelle que soit la charge tant que la force de freinage voulue
## reste sous la capacité de la motorisation — CAPACITE_ARRET fois celle de la rampe à la charge de référence (ESTIMÉ) ;
## au-delà (ligne lourde en descente), le câble ralentit moins vite.
const CAPACITE_ARRET: float = 1.5
var etat: String = "marche"                    # marche, arret_normal, arret, urgence
var cran: int = 2
var vitesse_reelle: float = -1.0               # m/s au câble (-1 : pas encore réglée)


func regime() -> float:
	return vitesse_reelle / maxf(vitesse, 0.01) if vitesse_reelle >= 0.0 else 1.0


# --- câble élastique des boucles ------------------------------------------------------
## Le câble d'une boucle (télésièges, télécabines, téléskis, 3S, funitels, marche pulsée) est élastique : quand la
## poulie motrice accélère ou freine, le câble et ses véhicules prennent du retard ou continuent sur leur élan, puis
## oscillent quelques secondes (consigne d'utilisateur du 16/12/2026 : « le modèle de calcul pour tous les câbles,
## adapté à chaque type, partout sans exception »). Adapté à la boucle : la masse est répartie le long du câble
## (câble + véhicules + charge), la boucle tenue aux deux bouts par la motrice : premier mode longitudinal d'une
## corde fixée aux deux bouts, déplacement u(d) = q·sin(π·d/L) (d : câble depuis la motrice, L : boucle), pulsation
## ω = (π/L)·√(EA/μ), forçage modal (4/π)·a_poulie. Un seul oscillateur par ligne (pas un par véhicule), intégré
## EXACTEMENT par EntrainementCable.pas_d (même calcul que la brique commune du cœur). Ordre de grandeur, télésiège
## débrayable de 1,5 km à l'arrêt d'urgence (1,5 m/s²) : ~0,5 m au retour, période ~3 s.
## Rigidité EA (N) et amortissement : réglages de ligne « ea_cable » et « zeta_cable » ; sans réglage, EA d'après le
## diamètre du câble (4,8e4 N/mm², câble d'acier à torons) et ζ par famille — valeurs ESTIMÉES, aucune mesure.
const EA_PAR_MM2: float = 4.8e4                 # N/mm² de diamètre au carré — ESTIMÉ
const KG_PAR_M_MM2: float = 0.0038              # masse linéique du câble (kg/m par mm²) — ESTIMÉ
## ζ des boucles : 0,15 avant le chantier « mécanismes réels » (0014b). Avec l'amortissement mesuré des cabines
## (ζ 0,0035), le premier mode de la boucle (période ~3,3 s à Lognan) résonnait avec le pendule (3,47 s) : la cabine
## montait à la butée de calcul (0,6 rad) à chaque arrêt d'urgence ; sans mode élastique, 21°. 0,5 : un seul petit
## rebond du câble (16 %), 31° au pire — toujours ESTIMÉ (tendeur hydraulique, galets, pendules des véhicules).
const ZETA_BOUCLE: float = 0.5                  # ESTIMÉ (télésièges, télécabines, 3S, funitels)
const ZETA_TELESKI: float = 0.20                # ESTIMÉ (perches traînées dans la neige : plus amorti)
const ECART_BOUCLE_MAX: float = 3.0             # m, borne de rendu
var _el: PackedFloat64Array = PackedFloat64Array([0.0, 0.0])   # [q (m), q' (m/s)]
var _el_v_prec: float = -1.0
var _el_s0: float = 0.0                         # abscisse de la motrice sur la boucle
var _el_w: float = -1.0                         # pulsation du premier mode (rad/s ; -1 : à calculer)


func ea_cable() -> float:
	return float(reglage("ea_cable", EA_PAR_MM2 * diametre_cable * diametre_cable))


func zeta_cable() -> float:
	return float(reglage("zeta_cable", ZETA_TELESKI if teleski() else ZETA_BOUCLE))


## Motrice dans la gare aval ? Téléskis (moteur au départ), retour en potence d'un TSF (motrice en bas), réglage
## « entrainement » (cardan_aval / cardan_amont) ou « motrice_amont » ; sinon en amont.
func motrice_aval() -> bool:
	if teleski() or retour_en_potence():
		return true
	if GareAlpha.cote(self) != "":
		return GareAlpha.ici(self, true)
	var entr: String = String(reglage("entrainement", ""))
	if entr.begins_with("cardan_"):
		return entr == "cardan_aval"
	return not bool(reglage("motrice_amont", true))


## Pulsation du premier mode longitudinal de la boucle (rad/s), et abscisse de la motrice ; 0 : sans objet.
func _el_preparer() -> void:
	_el_w = 0.0
	if longueur_boucle < 20.0 or _vehicules.is_empty() or vaetvient():
		return
	var cote: String = "gare_aval" if motrice_aval() else "gare_amont"
	for z in _zones:
		if String(z[2]) == cote:
			_el_s0 = (float(z[0]) + float(z[1])) * 0.5
			break
	var v0: VehiculeRemontee = _vehicules[0][0]
	var charge: float = OccupationRemontees.PAX_KG * places_vehicule() * occupation(true) * 0.5
	var mu: float = KG_PAR_M_MM2 * diametre_cable * diametre_cable \
		+ float(_vehicules.size()) * (v0.masse + charge) / longueur_boucle
	var ea: float = ea_cable()
	if mu > 0.0 and ea > 0.0:
		_el_w = PI / longueur_boucle * sqrt(ea / mu)


## Avance l'oscillateur de la boucle d'un pas (accélération de la poulie : celle de la vitesse du câble).
func _maj_elastique(delta: float) -> void:
	if delta <= 0.0 or vaetvient():
		return
	if _el_w < 0.0:
		_el_preparer()
	var v: float = maxf(vitesse_reelle, 0.0)
	if _el_v_prec < 0.0:
		_el_v_prec = v
	var a: float = (v - _el_v_prec) / delta
	_el_v_prec = v
	if _el_w <= 0.0:
		return
	_el = EntrainementCable.pas_d(_el[0], _el[1], _el_w, zeta_cable(), 4.0 / PI * a, delta)
	_el[0] = clampf(_el[0], -ECART_BOUCLE_MAX, ECART_BOUCLE_MAX)
	if _noyau != null and _noyau.has_method("set_elastique"):
		_noyau.set_elastique(_el[0], _el_s0, longueur_boucle)


## Écart élastique (m, dans le sens de marche) du câble à l'abscisse `s` de la boucle.
func ecart_elastique(s: float) -> float:
	if _el_w <= 0.0 or _el[0] == 0.0:
		return 0.0
	return _el[0] * sin(PI * fposmod(s - _el_s0, longueur_boucle) / longueur_boucle)


## Abscisse où le véhicule i est POSÉ : la sienne sur la boucle, plus l'écart élastique du câble s'il y est pincé (pince
## fixe partout, débrayable en ligne, pas au rail du magasin). Tout ce qui se dessine à la place du véhicule (pinces du
## tracteur du pulsé, charges du câble, chariot du 3S) la lit, comme _placer et le noyau C++ (set_elastique) : sinon,
## l'écart montant à l'arrêt d'urgence, le véhicule se décollait de son câble. Noyau sans set_elastique (module
## antérieur) : il pose sans l'écart, on fait de même.
func s_pose(i: int) -> float:
	var s: float = _vehicules[i][1]
	if _el_w <= 0.0 or _el[0] == 0.0:
		return s
	if _noyau != null and _noyau_valide() and not _noyau.has_method("set_elastique"):
		return s
	if (_au_magasin.is_empty() or _au_magasin[i] < 0.0) and (fixe() or zone(s)[0] == "ligne"):
		return fposmod(s + ecart_elastique(s), longueur_boucle)
	return s


## Plus grand écart élastique vu (m) : lu par les bancs.
func ecart_elastique_max() -> float:
	return absf(_el[0])


## Téléski : pas de démarrage progressif, des crans de moteur (retour d'essai du 03/12/2026 : « les redémarrages de téléski
## sont assez brutaux et par à-coups, vitesse maxi en 8 s, pas la même mécanique que les autres remontées ») : quatre
## poussées de 0,8 s, une toutes les 2 s. Durées entre les poussées : estimées.
const T_DEMARRAGE_TK: float = 8.0
var _t_dem_tk: float = 0.0


func _a_demarrage_teleski(delta: float) -> float:
	_t_dem_tk = 0.0 if vitesse_reelle <= 0.01 else _t_dem_tk + delta
	return vitesse / T_DEMARRAGE_TK * (2.1 if fposmod(_t_dem_tk, 2.0) < 0.8 else 0.27)


func _regler_vitesse(delta: float) -> void:
	_avancer_sonnerie(delta)
	if vitesse_reelle < 0.0:
		# (arrêtée avant d'être construite — mode réseau, arrêt d'un autre joueur reçu de loin : elle naît arrêtée au
		# lieu de freiner depuis la pleine vitesse)
		vitesse_reelle = vitesse * CRANS[cran] if etat == "marche" else 0.0
	var cible: float = vitesse * CRANS[cran] * cap_exploitation() if etat == "marche" else 0.0
	if pulsee() and etat == "marche" and not _vehicules.is_empty():
		_marche_pulsee(delta, cible)
		return
	for jm in _voisines_couplees():
		cible = minf(cible, vitesse * (jm as LigneRemontee)._cible_regime())
	var a: float = (_a_demarrage_teleski(delta) if teleski() else vitesse / T_DEMARRAGE) if cible > vitesse_reelle else (a_urgence() if etat == "urgence" else a_arret())
	vitesse_reelle = move_toward(vitesse_reelle, cible, a * delta)
	if etat == "arret_normal" and vitesse_reelle <= 0.0:
		etat = "arret"
	_coupler_jumelee()


## Marche pulsée (réglage « pulse » : Panoramic Mont-Blanc, Aiguille du Midi – Pointe Helbronner) : pince fixe,
## trains de `groupe` cabines répartis sur la boucle ; le câble s'arrête `arret` s chaque fois qu'un train est au
## milieu d'une gare (et l'autre train d'en face dans l'autre gare), et ralentit à `lent` m/s quand une cabine passe
## sur un pylône. Publiés (remontees-mecaniques.net, reportage 2451 ; lift-world 2654) : 12 trains de 3 cabines de
## 4 places, 7 m/s, 2 m/s au passage des supports. ESTIMÉS : écart des cabines d'un train, accélération, arrêt
## raccourci (décision de l'utilisateur : la marche reste rapide, pas l'attente réelle de plusieurs minutes).
const A_PULSE: float = 0.4                   # m/s², démarrage et freinage du câble par défaut (réglage « acc »)
const PRES_APPUI: float = 6.0                # m de part et d'autre du pylône où la cabine roule au ralenti (ESTIMÉ)
var _pulse_attente: float = 0.0
var _pulse_parti: bool = false               # le train a quitté la gare depuis le dernier arrêt
var _pulse_appuis: PackedFloat64Array = PackedFloat64Array()    # abscisses (boucle) des pylônes, deux brins
var _pulse_decalages: PackedFloat64Array = PackedFloat64Array()  # abscisse de chaque véhicule − celle du véhicule 0
var _pulse_ref: float = 0.0                  # abscisse du véhicule 0 quand le premier train est à l'arrêt en gare aval
## Pour expliquer la marche au joueur (RemonteesDomaine._annoncer_pulse) : temps de marche depuis le dernier arrêt et
## durée du dernier trajet d'un arrêt au suivant, MESURÉE (−1 : pas encore ; tous les trajets se ressemblent, les
## trains étant répartis au même pas sur la boucle).
var _pulse_t_trajet: float = 0.0
var _pulse_duree_trajet: float = -1.0
var _pulse_t_arret: float = 0.0               # durée de l'arrêt en cours (prolongé pour un joueur sur le quai)
## Arrêt en gare : 3 à 4 s (retour d'essai du 15/12/2026 ; réglage « arret » borné à ARRET_PULSE_COURT), prolongé tant
## qu'un joueur est sur le quai, au plus ARRET_PULSE_MAX s en tout. Démarrage plus doux que le freinage. ESTIMÉS.
const ARRET_PULSE_COURT: float = 4.0
const ARRET_PULSE_MAX: float = 45.0
const A_DEMARRAGE_PULSE: float = 0.3          # m/s² (0 → 10 m/s en 33 s)
## Rayon (à plat, autour du milieu d'une cabine en gare) et écart de hauteur où un joueur compte « sur le quai ».
const R_QUAI_PULSE: float = 14.0


func _duree_arret_pulse() -> float:
	return clampf(_pulse("arret", 3.5), 0.0, ARRET_PULSE_COURT)


## Un joueur (le nôtre ou un du salon) à pied sur le quai d'une gare où une cabine est à l'arrêt, et pas à bord ?
func _joueur_quai_pulse() -> bool:
	if not is_inside_tree():
		return false
	var pts: Array = []
	# (le skieur de la ligne d'abord, celui de la scène sinon : sans scène courante — scène ajoutée à la racine par
	# un banc — il n'était jamais vu, et le train repartait au bout de 3,5 s, le joueur à côté de la cabine ;
	# banc_station et banc_traversee du 16/12/2026, Panoramic : monté au 2e ou 3e train, ou jamais à Helbronner)
	var rd: RemonteesDomaine = get_parent() as RemonteesDomaine
	var sk: Node3D = rd.skieur if rd != null and rd.skieur != null else null
	if sk == null:
		var mn: Node = get_tree().current_scene
		sk = mn.get("skieur") as Node3D if mn != null else null
	if sk != null and bool(sk.get("actif")) and (rd == null or rd.a_bord.is_empty()):
		pts.append(sk.global_position)
	if RemonteesDomaine.autres_joueurs.is_valid():
		for j in RemonteesDomaine.autres_joueurs.call():
			if String(j[1]) == "":
				pts.append(j[0] as Vector3)
	if pts.is_empty():
		return false
	var locs: Array = []
	for p in pts:
		locs.append(to_local(p as Vector3))
	for e in _vehicules:
		var sv: float = float(e[1])
		if String(zone(sv)[0]) == "ligne":
			continue
		var pv: Vector3 = point(sv)[0]
		for lp in locs:
			var d: Vector3 = (lp as Vector3) - pv
			# (sous le chariot : le plancher de la cabine est quelques mètres sous le câble)
			if Vector2(d.x, d.z).length() < R_QUAI_PULSE and d.y > -9.0 and d.y < 2.0:
				return true
	return false


func _pulse(cle: String, defaut: float) -> float:
	return float((reglage("pulse", {}) as Dictionary).get(cle, defaut))


func _pas_pulse() -> float:
	return longueur_boucle / maxf(1.0, _pulse("trains", 12.0))


func _peupler_pulse() -> void:
	var n: int = clampi(int(_pulse("trains", 12.0)), 1, 40)
	var gr: int = clampi(int(_pulse("groupe", 3.0)), 1, 6)
	var e: float = clampf(_pulse("ecart", 6.0), 3.0, 40.0)
	var s_arret: float = s_gare(true, longueur_zone(true) * 0.5)
	var dec0: float = -(gr - 1) * 0.5 * e
	_pulse_ref = s_arret + dec0
	_pulse_decalages = PackedFloat64Array()
	for t in range(n):
		for j in range(gr):
			var dec: float = t * _pas_pulse() + (float(j) - (gr - 1) * 0.5) * e
			_pulse_decalages.append(dec - dec0)
			await _ajouter_vehicule(fposmod(s_arret + dec, longueur_boucle))
			await _pause("véhicules")
	_pulse_appuis = PackedFloat64Array()
	for p in pylones:
		var d: float = float((p as Dictionary)["d"])
		for k in range(_boucle.size() - 1):
			var z0: float = -_boucle[k].z
			var z1: float = -_boucle[k + 1].z
			if (z0 - d) * (z1 - d) <= 0.0 and absf(z1 - z0) > 1e-4 and zone(_cumul[k])[0] == "ligne":
				_pulse_appuis.append(lerpf(_cumul[k], _cumul[k + 1], (d - z0) / (z1 - z0)))
	_pulse_attente = _duree_arret_pulse()
	_pulse_t_arret = 0.0
	_pinces_tracteur()


## Tracteur du pulsé : bien moins tendu que le porteur, il pend entre deux pinces (BEA-TT, rapport 2016-007 §2.7 :
## trains à 825 m, flèche ≈ 36 m pour le tracteur, ≈ 19 m pour le porteur). Réglage « k_tracteur » (1/m, porte.gd) ;
## le nuanceur reçoit les abscisses des pinces en ligne, par brin, à chaque image où le câble bouge.
var _pinces_prec: float = -1.0


func _pinces_tracteur() -> void:
	var k: float = float(reglage("k_tracteur", 0.0))
	if _mat_cable == null or k <= 0.0:
		return
	# (pinces à leur place POSÉE, écart élastique compris : s_pose)
	var s0: float = s_pose(0) if not _vehicules.is_empty() else 0.0
	if s0 == _pinces_prec:
		return
	_pinces_prec = s0
	var listes: Array = [PackedFloat32Array(), PackedFloat32Array()]
	var sm: float = signf(_x_brin(true))
	for iv in range(_vehicules.size()):
		var sv: float = s_pose(iv)
		if String(zone(sv)[0]) != "ligne":
			continue
		var p: Vector3 = point(sv)[0]
		var l: PackedFloat32Array = listes[0 if _cote(p) == sm else 1]
		if l.size() < 32:
			l.append(-p.z)
	for b in range(2):
		var l2: PackedFloat32Array = listes[b]
		var packs: PackedVector4Array = PackedVector4Array()
		for j in range(8):
			var v: Array = [0.0, 0.0, 0.0, 0.0]
			for c in range(4):
				if j * 4 + c < l2.size():
					v[c] = l2[j * 4 + c]
			packs.append(Vector4(v[0], v[1], v[2], v[3]))
		_mat_cable.set_shader_parameter("pinces_m" if b == 0 else "pinces_d", packs)
		_mat_cable.set_shader_parameter("n_pinces_m" if b == 0 else "n_pinces_d", l2.size())
	_mat_cable.set_shader_parameter("k_tracteur", k)


## Marche pulsée, pour le joueur : secondes avant la reprise (trains à l'arrêt) ; 0 en marche, −1 hors marche pulsée.
## Joueur à pied sur le quai : le vrai temps restant, jusqu'à ARRET_PULSE_MAX (l'arrêt est reconduit pour lui par
## quarts de seconde, _pulse_attente restait sous 0,25 s et l'on affichait « départ dans 1 s » pendant 40 s).
func pulse_reprise() -> float:
	if not pulsee() or etat != "marche":
		return -1.0
	if pulse_attend_joueur():
		return maxf(_pulse_attente, ARRET_PULSE_MAX - _pulse_t_arret)
	return maxf(0.0, _pulse_attente)


## Marche pulsée : train à l'arrêt qu'un joueur, à pied sur le quai, fait attendre (l'arrêt sera prolongé pour lui : il
## part dès qu'il est monté, ou à ARRET_PULSE_MAX).
func pulse_attend_joueur() -> bool:
	return pulsee() and etat == "marche" and _pulse_attente > 0.0 and _pulse_t_arret < ARRET_PULSE_MAX and _joueur_quai_pulse()


## Marche pulsée, pour le joueur : secondes avant le prochain arrêt (trains à quai dans les deux gares), d'après la
## durée du dernier trajet mesuré ; −1 si inconnu, à l'arrêt ou hors marche.
func pulse_prochain_arret() -> float:
	if not pulsee() or etat != "marche" or _pulse_attente > 0.0 or _pulse_duree_trajet <= 0.0:
		return -1.0
	return maxf(0.0, _pulse_duree_trajet - _pulse_t_trajet)


## Vitesse du câble en marche pulsée : la plus basse des limites (pleine vitesse, freinage jusqu'au prochain arrêt,
## ralenti avant et sur chaque pylône), à l'arrêt en gare pendant `arret` s.
func _marche_pulsee(delta: float, cible: float) -> void:
	if vitesse_reelle < 0.0:
		vitesse_reelle = 0.0
	if _pulse_attente > 0.0:
		_pulse_attente -= delta
		_pulse_t_arret += delta
		# (arrêt prolongé tant qu'un joueur — nous ou un joueur du salon — est sur le quai d'une gare où un train
		# attend, pas encore monté ; borné à ARRET_PULSE_MAX — retour d'essai du 15/12/2026)
		if _pulse_attente <= 0.0 and _pulse_t_arret < ARRET_PULSE_MAX and _joueur_quai_pulse():
			_pulse_attente = 0.25
		vitesse_reelle = 0.0
		return
	_pulse_t_trajet += delta
	var pas: float = _pas_pulse()
	var s0: float = float(_vehicules[0][1])
	var reste: float = pas - fposmod(s0 - _pulse_ref, pas)
	if reste < pas - 1.0 and reste > 1.0:
		_pulse_parti = true
	if not _pulse_parti:
		reste = pas                              # (au départ : le prochain arrêt est à un pas)
	elif reste > pas - 0.02:
		reste = 0.0
	if _pulse_parti and reste < 0.3 and vitesse_reelle < 0.8:
		# un train est en gare (et celui d'en face dans l'autre) : arrêt
		_pulse_parti = false
		_pulse_attente = _duree_arret_pulse()
		_pulse_t_arret = 0.0
		vitesse_reelle = 0.0
		_pulse_duree_trajet = _pulse_t_trajet
		_pulse_t_trajet = 0.0
		return
	var v: float = minf(cible, sqrt(2.0 * _pulse("acc", A_PULSE) * maxf(reste, 0.0)) + 0.15)
	# (plus de ralenti au passage des pylônes : pleine vitesse d'une gare à l'autre, on ne ralentit que pour s'arrêter
	# en gare — retour d'essai du 15/12/2026, « pas de 10 → 5 → 10 m/s » ; le réglage « lent » est ignoré)
	# démarrage doux (A_DEMARRAGE_PULSE), freinage au réglage « acc » (arrêt au bon endroit)
	var a_dem: float = minf(_pulse("acc", A_PULSE), A_DEMARRAGE_PULSE)
	vitesse_reelle = move_toward(vitesse_reelle, v, a_dem * delta) if v > vitesse_reelle else v


## Régime visé par la ligne seule (consigne, exploitation ; 0 hors marche).
func _cible_regime() -> float:
	return CRANS[cran] * cap_exploitation() if etat == "marche" else 0.0


func _voisines_couplees() -> Array:
	var out: Array = []
	if separe:
		return out
	for jm in voisines():
		if (jm as LigneRemontee).roule and (jm as LigneRemontee).vitesse_reelle >= 0.0:
			out.append(jm)
	return out


## Tronçons jumelés (Bollin – Fresse : les sièges passent de l'un à l'autre à la gare intermédiaire) : un seul
## régime pour les deux — l'un ralentit ou s'arrête (consigne, arrêt, arrêt d'urgence, panne), l'autre suit, sinon
## les sièges se rattrapaient à l'échange (retour d'utilisateur du 19/11/2026 ; bench_jumelage). Même cible (la
## plus basse des deux) et même accélération en régime au démarrage ; au freinage, la ligne qui freine le moins
## prend le régime de l'autre. Les deux chemins (noyau C++ et GDScript) avancent les véhicules à ce régime.
func _coupler_jumelee() -> void:
	for jm in _voisines_couplees():
		if jm.regime() < regime() and jm._cible_regime() < jm.regime() + 1e-4:
			vitesse_reelle = jm.regime() * vitesse


## Exploitation (mode auto/manuel, pannes : ExploitationRemontee), créée à la première demande (pupitre, ligne
## suivie par le skieur) ; avancée ensuite à chaque image où la ligne tourne.
var _exploit: ExploitationRemontee = null


func exploitation() -> ExploitationRemontee:
	if _exploit == null:
		_exploit = ExploitationRemontee.new(self)
		_exploit.sur_pique = _pique_exploitation
	return _exploit


## Pique d'une panne ou d'une situation d'exploitation (ligne suivie par le skieur) : relayée par RemonteesDomaine.
func _pique_exploitation(evt: String) -> void:
	var rd: Node = get_parent()
	if rd is RemonteesDomaine:
		(rd as RemonteesDomaine)._piquer(evt, self)


## Plafond de vitesse des pannes et du moteur de secours (fraction du nominal).
func cap_exploitation() -> float:
	if corde_en_cours or corde_tiers:
		return 0.0
	if cap_reseau >= 0.0:
		return cap_reseau
	return _exploit.cap() if _exploit != null else 1.0


## Mode réseau (ReseauClient) : plafond d'exploitation (pannes, moteur de secours) de la ligne chez son pilote,
## appliqué ici tel quel ; −1 hors réseau ou quand on la pilote soi-même.
var cap_reseau: float = -1.0
## Mode réseau : appelé à chaque commande du joueur sur une ligne (poste, pupitre : ExploitationRemontee.commande),
## pour en demander la main ; vide hors réseau.
static var sur_geste: Callable = Callable()
const ETATS_RESEAU: Array = ["marche", "arret_normal", "arret", "urgence"]


## État d'exploitation en code réseau (0 marche, 1 arrêt demandé, 2 arrêt, 3 urgence).
func etat_reseau_code() -> int:
	return maxi(ETATS_RESEAU.find(etat), 0)


## Mode réseau : décale ses véhicules de `ds` mètres de ligne (au pas de la table de parcours : les véhicules en gare
## gardent leur file), pour les remettre à la place de ceux du pilote quand la marche du temps ne peut pas le faire
## (ligne arrêtée, ou qui vient d'être construite). Rien pour les va-et-vient, les tronçons jumelés, les téléskis à
## magasin.
func decaler_phase(ds: float) -> void:
	if _tab_s.size() < 2 or vaetvient() or jumele() or not _au_magasin.is_empty() or _vehicules.is_empty():
		return
	var dt: float = ds / maxf(vitesse, 0.1)
	for e in _vehicules:
		e[1] = _s_de_t(_t_de_s(float(e[1])) + dt)
	if _noyau != null:
		_noyau_vehicules(_noyau)


## Tronçons jumelés (Bollin–Fresse) : les deux avancés du même temps, leurs sièges restent accordés.
func decaler_jumelees(dt: float) -> bool:
	var ch: Array = chaine()
	if ch.size() < 2:
		return false
	for l2 in ch:
		if (l2 as LigneRemontee)._tab_s.size() < 2:
			return false
	for l2 in ch:
		for e in l2._vehicules:
			e[1] = l2._s_de_t(l2._t_de_s(float(e[1])) + dt)
		if l2._noyau != null:
			l2._noyau_vehicules(l2._noyau)
	return true


## État et cran reçus du pilote de la ligne : l'arrêt d'urgence et l'arrêt passent par leurs fonctions (onde du
## câble, comme si on avait appuyé), le reste est posé tel quel.
func appliquer_etat_reseau(code: int, k: int, cap: float) -> void:
	var e: String = ETATS_RESEAU[clampi(code, 0, 3)]
	cap_reseau = clampf(cap, 0.0, 1.5)
	if k != cran:
		regler_cran(k)
	if e == etat:
		return
	if e == "marche" and sonnerie_t >= 0.0:
		return                      # (notre sonnerie finit, la ligne part avec elle : quelques dixièmes d'écart)
	if e == "urgence":
		arret_urgence()
	elif e == "arret_normal" and etat == "marche":
		arreter()
	else:
		etat = e


## Évacuation à la corde en cours sous un véhicule de la ligne (retour d'utilisateur du 16/11/2026 : « le TPH est
## reparti alors que j'étais pendu en dessous ») : la ligne ne repart pas tant que l'évacué n'a pas touché le sol.
var corde_en_cours: bool = false
## Mode réseau : un autre joueur descend à la corde sous un véhicule de la ligne (ReseauClient) — même attente.
var corde_tiers: bool = false


## Départ refusé par une panne (portes, frein de parking, panne d'arrêt non traitée…).
func depart_refuse() -> bool:
	return _exploit != null and _exploit.refus_depart() != ""


## Vent en ligne (m/s), pour le pupitre.
func vent_ligne() -> float:
	return _vent_local.length()


## Sonnerie de remise en route (retour d'utilisateur, 23/11/2026 : « faire retentir un buzzer dans les deux gares avant
## la remise en route, audible autour de la gare, qui s'atténue quand on s'éloigne ») : une ligne à l'arrêt ne repart
## qu'après T_SONNERIE s de sonnerie (SonsRemontees._sonneries la fait entendre aux deux gares). Pas pour les va-et-vient
## (leurs départs de quai ont leur propre buzzer) ni pour une ligne qui roule encore ou n'est pas construite.
const T_SONNERIE: float = 5.0
var sonnerie_t: float = -1.0           # s de sonnerie restantes avant la marche ; < 0 : pas de sonnerie


func demarrer() -> void:
	if etat == "arret" or etat == "arret_normal":
		if sonnerie_t >= 0.0:
			return
		if not vaetvient() and pret and roule and is_processing() and vitesse_reelle <= 0.05:
			sonnerie_t = T_SONNERIE
			return
		etat = "marche"


func _avancer_sonnerie(delta: float) -> void:
	if sonnerie_t < 0.0:
		return
	if etat != "arret" and etat != "arret_normal":
		sonnerie_t = -1.0           # (arrêt d'urgence pendant la sonnerie, ou marche reçue d'un autre joueur)
		return
	sonnerie_t -= delta
	if sonnerie_t <= 0.0:
		sonnerie_t = -1.0
		etat = "marche"


func arreter() -> void:
	sonnerie_t = -1.0
	if etat == "marche":
		etat = "arret_normal"
		_exciter_onde(amplitude_onde(a_arret()))


func arret_urgence() -> void:
	sonnerie_t = -1.0
	if etat != "urgence":
		_exciter_onde(amplitude_onde(a_urgence()))
	etat = "urgence"


# --- arrêts : le câble rebondit -------------------------------------------------------
## Retour d'utilisateur, 25/10/2026 : « aux arrêts d'urgence, les sièges et les
## cabines doivent balancer verticalement — oscillation du câble, amortissement »
## (pas au 3S ni aux téléphériques, sur porteurs). Le freinage brusque de la
## poulie lance une onde dans chaque portée : mode fondamental, de pulsation
## ω = π·c / l avec c = √(g·a) (a = H / w, paramètre de chaînette), amorti en
## quelques secondes. Même formule ici (véhicules) et dans cable_shader.
## Amplitude (amplitude_onde, chantier « mécanismes réels », 0014c ; avant : 0,25 × la vitesse à l'urgence, 0,06 × à
## l'arrêt normal, sans la charge ni la ligne) : la décélération du câble change sa tension de la force d'inertie
## des brins, ΔT = (w / g)·L·a (w : poids linéique câble + véhicules + passagers du moment, L : longueur de la
## ligne) ; la flèche d'une portée, f = w·l² / (8·H), varie d'autant (f ∝ 1 / H) : l'onde part avec
## f·ΔT / H, au milieu de la portée moyenne. Plus la ligne est chargée, longue ou freinée fort, plus le câble
## rebondit ; une rampe d'arrêt normal (0,4 m/s²) le fait 3 à 4 fois moins qu'un arrêt d'urgence. La force vient
## d'un coup (échelon) : la portée, peu amortie, dépasse son nouvel équilibre d'autant (facteur 2, AMPLI_ECHELON).
const TAU_ONDE: float = 5.0          # s, amortissement (e⁻¹) — ESTIMÉ, inchangé
const ONDE_MAX: float = 2.0          # m, borne de rendu
const AMPLI_ECHELON: float = 2.0     # réponse d'un oscillateur peu amorti à un échelon : 2 × l'écart statique
var _onde_a0: float = 0.0             # m, amplitude initiale au milieu des portées
var _onde_t: float = 0.0
var _onde_amp: float = 0.0


func _exciter_onde(a: float) -> void:
	if tricable() or vaetvient() or pulsee():
		return
	_onde_a0 = clampf(a, 0.0, ONDE_MAX)
	_onde_t = 0.0


## Secousse à l'accrochage et au décrochage des pinces débrayables (chantier « mécanismes réels », 0014d) : le lanceur
## amène le véhicule à la vitesse du câble à quelques pour cent près, la pince se ferme sur cet écart ; à l'arrivée, le
## ralentisseur le reprend de même. Échelon de vitesse DV_PINCE au point d'attache — ESTIMÉ (2,5 % de 6 m/s ; aucune
## tolérance publiée trouvée) : balancement de dv / √(g·L), 1,6° pour une cabine de 3 m. Pinces fixes, pulsées,
## téléskis, va-et-vient : rien (pas de pince qui s'ouvre en marche).
const DV_PINCE: float = 0.15


func dv_pince() -> float:
	return 0.0 if fixe() or pulsee() or teleski() or vaetvient() else DV_PINCE


## Amplitude initiale de l'onde (m) pour une décélération `a_frein` du câble (voir TAU_ONDE).
func amplitude_onde(a_frein: float) -> float:
	var H: float = tension_h()
	var e: float = maxf(espacement, 8.0)
	var d_c: float = 16.0 if teleski() and diametre_cable >= 30.0 else diametre_cable
	var w_d: float = 0.0039 * d_c * d_c * 9.81 + masse_vehicule() * 9.81 / e
	# (téléskis : le skieur glisse sur la neige, son poids ne charge pas le câble)
	var pax: float = 0.0 if teleski() else OccupationRemontees.PAX_KG * places_vehicule() * 9.81 / e
	var w_m: float = w_d + pax * occupation(true)
	w_d += pax * occupation(false)
	# portée moyenne entre pylônes (et gares)
	if H <= 0.0 or longueur_h() <= 0.0:
		return 0.0
	var l: float = longueur_h() / float(pylones.size() + 1)
	var f: float = w_m * l * l / (8.0 * H)
	var dT: float = 0.5 * (w_m + w_d) / 9.81 * longueur_h() * maxf(a_frein, 0.0)
	return AMPLI_ECHELON * f * dT / H


func _maj_onde(delta: float) -> void:
	if _onde_a0 <= 0.0:
		return
	_onde_t += delta
	_onde_amp = _onde_a0 * exp(-_onde_t / TAU_ONDE)
	if _onde_amp < 0.005:
		_onde_a0 = 0.0
		_onde_amp = 0.0
	var c: float = sqrt(9.81 * _a_montee)
	for m in _mats_charges():
		m.set_shader_parameter("onde_amp", _onde_amp)
		m.set_shader_parameter("onde_t", _onde_t)
		m.set_shader_parameter("onde_c", c)


## Déplacement vertical (vers le bas) dû à l'onde en d, portée [x1, x1 + l].
func _onde(d: float, x1: float, l: float, montee: bool) -> float:
	if _onde_amp <= 0.0:
		return 0.0
	var w: float = PI * sqrt(9.81 * _a_montee) / l
	var ph: float = 0.0 if montee else 1.5708
	return _onde_amp * (1.0 if montee else 0.5) * sin(w * _onde_t + ph) * sin(PI * (d - x1) / l)


## Après un arrêt d'urgence : seulement une fois la ligne arrêtée.
func rearmer() -> bool:
	if etat == "urgence" and vitesse_reelle <= 0.0:
		etat = "arret"
		return true
	return false


func regler_cran(k: int) -> void:
	cran = clampi(k, 0, CRANS.size() - 1)


## Puissance mécanique au câble (kW) : remonter le surpoids du brin montée
## (véhicules et passagers) à la vitesse du câble, plus les pertes (un
## dixième de la puissance nominale à pleine vitesse).
func puissance_kw() -> float:
	var L: float = longueur_h()
	var dh: float = terrain(L) - terrain(0.0)
	var long_c: float = sqrt(L * L + dh * dh)
	var pm: float = 0.0
	var pd: float = 0.0
	for c in _charges[0]:
		pm += (c as Vector2).y * _tension
	for c in _charges[1]:
		pd += (c as Vector2).y * _tension
	var n_brin: float = long_c / maxf(espacement, 8.0)
	if crete != null:
		# (les deux versants chargés montent ensemble : leurs dénivelés s'ajoutent, à la charge de leur part chargée)
		var p_v: float = OccupationRemontees.PAX_KG * places_vehicule() * 9.81 / maxf(espacement, 8.0) * crete.denivele()
		return (p_v * occupation_en(0.0, true) * vitesse_reelle + 0.1 * p_v * OCCUPATION * vitesse * regime()) / 1000.0
	var p_nom: float = (_poids_vehicule(true) - _poids_vehicule(false)) * n_brin * dh / long_c * vitesse
	# pertes : un dixième de la puissance nominale (charge de référence, OCCUPATION en montée), même à vide
	var p_ref: float = OccupationRemontees.PAX_KG * places_vehicule() * OCCUPATION * 9.81 * n_brin * dh / long_c * vitesse
	# (monocâbles : les charges ponctuelles ne couvrent que la zone locale, près du point de vue)
	if zone_locale() or (_charges[0].is_empty() and _charges[1].is_empty()):
		# monocâbles : pas de charges ponctuelles (CHARGES_PONCTUELLES faux), le poste
		# n'affichait que les pertes — charge moyenne des deux brins à la place
		return (p_nom * vitesse_reelle / maxf(vitesse, 0.1) + 0.1 * p_ref * regime()) / 1000.0
	return ((pm - pd) * dh / long_c * vitesse_reelle + 0.1 * p_ref * regime()) / 1000.0


## Galets mobiles : la pince qui passe sur un train de galets fait descendre
## (support) ou monter (compression) chaque paire selon sa surépaisseur.
## Va-et-vient : porteur en dedans de l'axe des cabines (Telepherique) ; 0 ici.
func dx_porteur_tph() -> float:
	return 0.0


func _poser_pylones_treillis() -> void:
	for i in range(pylones.size()):
		var p: Dictionary = pylones[i]
		var d: float = float(p["d"])
		var t: float = terrain(d)
		var py: PyloneTreillis = PyloneTreillis.new()
		py.numero = numero_pylone(i)
		py.voie = voie
		py.ecart_porteurs = VehiculeRemontee.E_PORTEURS_3S
		if vaetvient():
			# deux porteurs par voie (fiches RM.net du Fornet et de la Grande Motte)
			py.porteurs_par_voie = 1 if int(reglage("porteurs", 2)) == 1 else 2
			py.ecart_porteurs = VehiculeRemontee.E_PORTEURS_TPH
			py.va_et_vient = true
			py.dx_porteur = dx_porteur_tph()
			if String(reglage("pylones", "")) == "sombres":
				py.matiere_fut = "peinture_anthracite"
			var tm: Variant = reglage("tetes_pylones", null)
			if tm is Array and i < (tm as Array).size():
				py.tete_midi = String(tm[i])
			elif String(reglage("pylones", "")) == "portiques":
				# portiques bas de la ligne de service de l'Aiguille du Midi (PyloneTreillis._construire_portique)
				py.portique = true
				py.sol_xz = func(x: float, z: float) -> float:
					return _sol(x, -d + z) - t
		# sabots : 7 m, plus longs sur un pylône à grande déviation (le P3
		# de l'Olympique porte 40 galets par voie)
		py.l_sabot = sabot_vv() if vaetvient() else l_sabot_3s(p)
		if tricable():
			var bs: Vector2 = bouts_sabot_3s(p)
			py.forme = String(p.get("forme", "plots_bas"))
			py.l_aval = d - bs.x
			py.l_amont = bs.y - d
			py.x_montee = _x_brin(true)
			py.surhausse_tracteur = LEVEE_3S - LEVEE_SABOT_3S
			py.cable_y = func(z: float, montee: bool) -> float:
				return y_cable(d - z, montee) - t
			py.sol_xz = func(x: float, z: float) -> float:
				return _sol(x, -d + z) - t
		py.sol_z = func(z: float) -> float:
			return terrain(clampf(d - z, 0.0, longueur_h())) - t
		# 3S : le sabot au câble lisse, pas au sommet de la chaînette (2,3 m au-dessus au grand pylône, câbles en l'air)
		py.hauteur = (y_cable(d) if tricable() or vaetvient() else _tetes[i]) - t - (py.hauteur_porteurs() - py.hauteur)
		py.position = Vector3(0, t, -d)
		# fût effilé dans le sens de la ligne : [côté en tête (m), fruit (m par mètre de hauteur)]
		var fp: Variant = reglage("fut_pylone", null)
		if vaetvient() and fp is Array and (fp as Array).size() == 2:
			var tete: float = clampf(float(fp[0]), 2.0, 12.0)
			py.fut_ligne = Vector2(tete + clampf(float(fp[1]), 0.0, 0.4) * maxf(py.hauteur, 0.0), tete)
		var e: float = 6.0
		py.pente = atan2(y_cable(d + e) - y_cable(d - e), 2.0 * e)
		py.deviation = atan2(y_cable(d) - y_cable(d - e), e) - atan2(y_cable(d + e) - y_cable(d), e)
		if tricable() or vaetvient():
			# sabot cintré de toute la déviation, d'un bout à l'autre
			var hs: float = py.l_sabot * 0.5
			py.pente = atan((y_cable(d + 0.25) - y_cable(d - 0.25)) / 0.5)
			py.deviation = atan(_pente_chainette(d - hs - 0.3, true)) - atan(_pente_chainette(d + hs + 0.3, true))
		py.name = "P%d" % (i + 1)
		_enfant(py)
		_pyl_treillis.append(py)
		await py.construire_par_tranches(_pause.bind("pylônes treillis : pièces"))
		await MeshMerge.merge_par_tranches(py, py.mobiles, "Pylone", _garder_pylones(), _pause.bind("pylônes treillis : fusion"))
		await _pause("pylônes treillis")


func _galets() -> void:
	if tricable():
		return
	_caler_galets()
	var touches: Dictionary = {}
	if _noyau != null and _noyau_valide():
		# recherche des véhicules au droit d'un pylône : noyau C++ (0,96 ms par
		# image à Lanches en GDScript, 165 sièges × 15 pylônes)
		if _pyl_tri.size() != _pyl.size():
			_pyl_tri = range(_pyl.size())
			_pyl_tri.sort_custom(func(a2: int, b2: int) -> bool: return float(_pyl[a2][1]) < float(_pyl[b2][1]))
			_pyl_d = PackedFloat32Array()
			for k0 in _pyl_tri:
				_pyl_d.append(float(_pyl[k0][1]))
		var t: PackedFloat32Array = _noyau.touches(_pyl_d, voie)
		var loin2: float = GALETS_ANIMES_JUSQUA * GALETS_ANIMES_JUSQUA
		for j in range(0, t.size(), 3):
			var q0: Array = _pyl[_pyl_tri[int(t[j])]]
			var mt: bool = t[j + 1] > 0.5
			var py0: PyloneRemontee = q0[0]
			# paires invisibles au-delà de 150 m (RemonteesDomaine.GALETS_JUSQUA) : gardées « touchées », sans être
			# reposées (0,27 ms par image au pied des pistes, relevé du 07/11/2026) ; reprises dès le retour en vue
			if not vue_active or Vector2(py0.position.x - point_vue.x, py0.position.z - point_vue.z).length_squared() < loin2:
				py0.passage(mt, t[j + 2])
			touches[[py0, mt]] = true
		_repos_galets(touches)
		return
	var xm: float = _x_brin(true)
	for e in _vehicules:
		var s: float = e[1]
		var p: Vector3 = _point_cable(s)[0]
		if absf(absf(p.x) - voie * 0.5) > 0.3:
			continue                  # sur la poulie : loin des batteries
		var d: float = -p.z
		var montee: bool = _cote(p) == signf(xm)
		for q in _pyl:
			var u: float = float(q[1]) - d
			if absf(u) < 6.0:
				(q[0] as PyloneRemontee).passage(montee, u)
				touches[[q[0], montee]] = true
	_repos_galets(touches)


var _pyl_tri: Array = []
var _pyl_d: PackedFloat32Array = PackedFloat32Array()
## Au-delà, les paires de galets ne se dessinent plus (150 m, plus la marge de la portée) : pas de passage animé.
const GALETS_ANIMES_JUSQUA: float = 175.0


func _repos_galets(touches: Dictionary) -> void:
	for k in _pyl_touches:
		if not touches.has(k):
			(k[0] as PyloneRemontee).repos(k[1])
	# (pylônes calés seulement : les autres ne sont pas parcourus)
	for py2 in _cales_vues:
		if not is_instance_valid(py2):
			continue
		if not touches.has([py2, true]):
			(py2 as PyloneRemontee).repos(true)
		if not touches.has([py2, false]):
			(py2 as PyloneRemontee).repos(false)
	_pyl_touches = touches


## Galets des pylônes proches recalés sur le câble affiché (voir
## PyloneRemontee.caler) — sous 250 m du point de vue, une fois sur deux.
var _cales_vues: Dictionary = {}
var _tour_cales: int = 0


## Galets recalés et pneus animés seulement près du point de vue (au-delà, ils
## font quelques pixels) — audit de fluidité du 26/10/2026 : à 250 m, le calage
## coûtait 1,6 ms par ligne proche et par image.
const CALAGE_JUSQUA: float = 100.0
static var PNEUS_JUSQUA: float = 45.0 if OS.has_feature("web") else 90.0


func _caler_galets() -> void:
	_tour_cales = (_tour_cales + 1) % 2
	if _tour_cales != 0:
		return
	_cales_vues.clear()
	for k in range(_pyl.size()):
		var q: Array = _pyl[k]
		var py: PyloneRemontee = q[0]
		if py._paires[true].is_empty():
			continue
		var d: float = q[1]
		if vue_active and Vector2(py.position.x - point_vue.x, py.position.z - point_vue.z).length() > CALAGE_JUSQUA:
			continue
		var y_t: float = py.position.y + py.hauteur_cable()
		if calage_noyau and _noyau != null and _noyau_valide() and _noyau.has_method("caler"):
			# noyau C++ : même calcul (PyloneRemontee._pose_paire), le câble sans flèche échantillonné une fois
			if not _noyau.a_calage(k):
				_preparer_calage(k, py, d, y_t)
			py.appliquer_calage(_noyau.caler(k))
		else:
			for montee in [true, false]:
				py.caler(montee, func(z: float) -> float:
					var dp: float = _d_calage(py, d, z, montee)
					return y_cable(dp, montee) - _fleche(dp, montee) - y_t)
		_cales_vues[py] = true


## Calage des galets par le noyau (faux : le GDScript, pour comparer). Câble sans flèche échantillonné tous les
## CALAGE_PAS m sur ± CALAGE_DEMI m autour du pylône, une fois, à sa première visite.
static var calage_noyau: bool = true
const CALAGE_PAS: float = 0.05
const CALAGE_DEMI: float = 9.0


func _preparer_calage(k: int, py: PyloneRemontee, d: float, y_t: float, tabs_faites: Array = []) -> void:
	var d0: float = d - CALAGE_DEMI
	var n: int = int(ceil(2.0 * CALAGE_DEMI / CALAGE_PAS)) + 1
	var tabs: Array = tabs_faites
	if tabs.size() != 2:
		tabs = []
		for montee in [true, false]:
			var t: PackedFloat32Array = PackedFloat32Array()
			t.resize(n)
			for j in range(n):
				t[j] = y_cable(_d_calage(py, d, d - d0 - j * CALAGE_PAS, montee), montee)
			tabs.append(t)
	var pp: Array = []
	var pentes: Array = []
	for montee2 in [true, false]:
		var a: PackedVector3Array = PackedVector3Array()
		for e in py._paires[montee2]:
			a.append(Vector3((e[1] as Vector3).z, float(e[5]), absf(float(e[3]) - float(e[4])) * 0.5))
		pp.append(a)
		var tete: Node3D = py.get_node_or_null("TeteMontee" if montee2 else "TeteDescente")
		pentes.append(tete.rotation.x if tete != null else 0.0)
	_noyau.set_calage(k, d, y_t, pentes[0], pentes[1], PyloneRemontee.R_GALET + PyloneRemontee.R_CABLE + 0.11,
		d0, CALAGE_PAS, tabs[0], tabs[1], pp[0], pp[1])


## Galets des pylônes proches : ils tournent à v/R. Plus loin on ne distingue plus leurs bras.
static var ROUES_JUSQUA: float = 25.0 if OS.has_feature("web") else 45.0
var _roues_vues: Array = []
var _roues_tour: int = 0


func _roues_proches(delta: float) -> void:
	# (pas de « not vue_active » : à bord, c'est justement là qu'on regarde les poulies défiler — retour d'utilisateur
	# du 28/11/2026 : « tes nouvelles poulies de TKD ne tournent pas », sur la PWA, perche en main ; point_vue reste tenu)
	if _pyl.is_empty() or tricable() or PerfManager.allege:
		return
	_roues_tour = (_roues_tour + 1) % 8
	if _roues_tour == 0:
		for q in _pyl:
			var py: PyloneRemontee = q[0]
			if not (py is PyloneRemontee):
				continue
			var pres: bool = Vector2(py.position.x - point_vue.x, py.position.z - point_vue.z).length() < ROUES_JUSQUA
			if py._paires[true].is_empty():
				# (TKD : leurs poulies tournent sans rien à reconstruire)
				if (py._poulies_tkd.is_empty() and py._galets_tk.is_empty()) or pres == _roues_vues.has(py):
					continue
				if pres:
					_roues_vues.append(py)
				else:
					_roues_vues.erase(py)
				continue
			if pres != (not py._roues.is_empty()):
				py.roues_tournantes(pres)
				if pres:
					_roues_vues.append(py)
				else:
					_roues_vues.erase(py)
	var dphi: float = maxf(vitesse_reelle, 0.0) * delta / PyloneRemontee.R_GALET
	for py2 in _roues_vues:
		(py2 as PyloneRemontee).tourner_roues(dphi)


## 3S : demi-chariots avant et arrière posés chacun sur le rail du demi-tour de la gare, à sa place et dans sa
## tangente (retour d'utilisateur du 20/11/2026 : « le chariot du 3S s'articule longitudinalement pour que les galets
## roulent dans le support courbe du demi-tour de la gare ») ; en ligne, chariot droit. Le rail suit point(s) à
## ±E_PORTEURS_3S/2 (_lanceurs) : chaque demi-chariot centré sur point(s ± 0,80) suffit.
##
## En ligne (retour d'utilisateur du 21/11/2026, vidéo PWA : « tu vois bien le câble qui bouge sous les galets ») :
## chaque demi-chariot est posé sur le porteur DESSINÉ (y_porteur_dessine : sommets tous les 4 m, creusés sous les
## cabines par le nuanceur), à sa place et dans sa pente — chariot droit, les galets passaient de 5 cm dessous à 10 cm
## au-dessus du porteur au fil du passage du creux d'un sommet à l'autre.
func _articuler_chariot_3s(i: int) -> void:
	var v: VehiculeRemontee = _vehicules[i][0]
	var s: float = s_pose(i)
	if not v.visible or v._pince == null:
		v.articuler_chariot([])
		return
	var en_ligne: bool = zone(s)[0] == "ligne"
	var tc: Transform3D = v.transform * v._pince.transform
	var inv: Transform3D = tc.affine_inverse()
	var a: Vector3 = inv * (point(s + 1.0)[0] as Vector3)
	var b: Vector3 = inv * (point(s - 1.0)[0] as Vector3)
	var dsz: float = 1.0 if a.z >= b.z else -1.0
	var poses: Array = []
	for k in range(2):
		var sk: float = s + v.z_demi_chariot(k) * dsz
		if en_ligne:
			var pk2: Vector3 = inv * point_porteur(sk)
			var f: Vector3 = (inv.basis * (point_porteur(sk + 0.5) - point_porteur(sk - 0.5)) * dsz).normalized()
			var xa: Vector3 = Vector3.UP.cross(f).normalized()
			poses.append(Transform3D(Basis(xa, f.cross(xa), f), pk2))
			continue
		var pk: Vector3 = inv * (point(sk)[0] as Vector3)
		var tk: Vector3 = inv.basis * ((point(sk + 0.5)[0] as Vector3) - (point(sk - 0.5)[0] as Vector3))
		var th: float = atan2(tk.x * dsz, tk.z * dsz)
		poses.append(Transform3D(Basis(Vector3.UP, th), Vector3(pk.x, 0.0, pk.z)))
	v.articuler_chariot(poses)


## 3S : point du câble en s, à la hauteur du porteur dessiné en ligne (ailleurs : point(s)).
func point_porteur(s: float) -> Vector3:
	var p: Vector3 = point(s)[0]
	if _n_appuis >= 2 and zone(s)[0] == "ligne":
		p.y = y_porteur_dessine(-p.z, _cote(p) == signf(_x_brin(true)))
	return p


## TKD : guides des grandes poulies de pylône (PyloneRemontee._monture_poulie_tkd) : deux lisses jaunes, côté
## extérieur de la boucle, à GUIDE_TKD_Y sous le câble, qui s'écartent du câble depuis ±GUIDE_TKD_L du pylône
## jusqu'à GUIDE_TKD_X1 au droit de la roue. L'attache tourne autour du câble pour que son levier glisse dessus.
const GUIDE_TKD_L: float = 1.3
const GUIDE_TKD_E: float = 1.2            # rad, attache tournée à fond au droit de la roue
const GUIDE_TKD_R: float = 0.025          # rayons de la lisse et du levier
const GUIDE_TKD_X1: float = 0.196         # (= x_guide_tkd(0))
const GUIDE_TKD_Y: Array = [0.22, 0.42]
## Écart maximal (rad) d'une perche contre le tube bas des guides en U de la gare motrice : tube à 1,4 m sous le
## câble, à 0,22 m dehors de l'articulation (0,45 m sous le câble), moins les rayons du tube et de la perche.
const PLAFOND_GUIDE_TKD: float = 0.195
var _d_guides: Array = []          # [montée, descente] : abscisses des pylônes à grande poulie


## Attache tournée de θ(dz) (rad), 0 aux bouts du guide, sans à-coup ; la lisse est là où passe alors le levier : bouts
## évasés vers le câble, il glisse dessus peu à peu (27/12/2026 ; avant, il y sautait de 11° d'un coup).
static func theta_guide_tkd(dz: float) -> float:
	return GUIDE_TKD_E * (1.0 - smoothstep(PyloneRemontee.R_POULIE_PYL_TKD + 0.12, GUIDE_TKD_L, absf(dz)))


## Levier : point (x0, −h) tourné de θ autour du câble → x = x0 cos θ + h sin θ.
static func x_guide_tkd(dz: float) -> float:
	var t: float = theta_guide_tkd(dz)
	return VehiculeRemontee.TKD_X_LEVIER * cos(t) + float(GUIDE_TKD_Y[0]) * sin(t) - GUIDE_TKD_R


func ecart_guides_tkd(d: float, montee: bool) -> float:
	if _pyl.is_empty():
		return 0.0
	var av: float = VirageTkd.attache(self, d, montee)
	if not is_nan(av):
		return av
	# (calculée une fois les pylônes posés : les perches sont placées avant)
	if _d_guides.size() != 3 or int(_d_guides[2]) != _pyl.size():
		_d_guides = [[], [], _pyl.size()]
		for e in _pyl:
			var py: PyloneRemontee = e[0]
			if not py.tkd:
				continue
			for brin in [true, false]:
				if (py.cote == 0 or brin == (py.cote == 1)) and py._poulie_tkd_porteuse(brin):
					(_d_guides[0 if brin else 1] as Array).append(float(e[1]))
	var best: float = INF
	for dg in _d_guides[0 if montee else 1]:
		if absf(d - dg) < absf(best):
			best = d - dg
	return theta_guide_tkd(best) if absf(best) < GUIDE_TKD_L else 0.0


var _gare_rail: TeleskiGare = null      # rail du magasin des TKD (_placer)


func _placer(i: int) -> void:
	var v: VehiculeRemontee = _vehicules[i][0]
	# câble élastique : le véhicule pincé sur le câble suit son écart (s_pose)
	var s: float = s_pose(i)
	var signe_montee: float = signf(_x_brin(true))
	var pt: Array = point(s)
	var z: Array = zone(s)
	if jumele():
		pt[0] = _pos_vehicule(i, s)
	# en ligne : la flèche locale sous le poids des véhicules de la portée
	if _n_appuis >= 2 and z[0] == "ligne":
		var p0: Vector3 = pt[0]
		if tricable():
			# (3S : sur le porteur dessiné, pente comprise — voir _articuler_chariot_3s)
			pt[0] = point_porteur(s)
			var zb: float = VehiculeRemontee.Z_BALANCIER_3S
			pt[1] = (point_porteur(s + zb) - point_porteur(s - zb)).normalized()
		else:
			pt[0] = p0 - Vector3(0, _fleche_affichee(-p0.z, _cote(p0) == signe_montee), 0)
	# cap : corde de 3 m centrée sur le véhicule — sur l'arc de la poulie
	# c'est la tangente exacte, et elle tourne continûment ; la direction du
	# segment de la boucle (polygone de 24 côtés autour de la poulie) faisait
	# tourner la cabine par crans de 7,5° (retour d'utilisateur, 23/10/2026)
	# (en ligne, la portée est droite en plan : la tangente suffit, sans les
	# deux points de la corde)
	var dirh: Vector3 = pt[1] if z[0] == "ligne" else (point(s + 1.5)[0] as Vector3) - (point(s - 1.5)[0] as Vector3)
	if axe_coude and v.ecart_tkd != 0.0:          # (poulie de virage : cap continu sur l'arc, sans cran de 12°)
		dirh = (point(s + 0.3)[0] as Vector3) - (point(s - 0.3)[0] as Vector3)
	if jumele():
		dirh = _corde_jumele(i, s)
	dirh.y = 0.0
	if dirh.length() < 0.001:
		dirh = Vector3.FORWARD
	var b: Basis = Basis.looking_at(dirh.normalized(), Vector3.UP)
	# la suspente est toujours à l'EXTÉRIEUR de la boucle : à droite du
	# véhicule si la ligne monte à droite, à gauche sinon (véhicule en
	# miroir) — avant, sur les lignes « Gauche » (Boisses, Marmottes), elle
	# passait côté pylône, dans les balanciers (retour d'utilisateur, 22/10/2026)
	var bv: Basis = b
	if not sens_droite:
		bv = b * Basis.from_scale(Vector3(-1, 1, 1))
	var au_rail: bool = not _au_magasin.is_empty() and _au_magasin[i] >= 0.0
	if au_rail:
		# (une gare de calcul par ligne, pas une par perche et par image)
		if _gare_rail == null:
			_gare_rail = TeleskiGare.new(self)
		pt[0] = vers_ligne_aval(_gare_rail.rail_local(s)) + Vector3(0, 0.10, 0)
	v.transform = Transform3D(bv, pt[0])
	# (brin de montée : la place du véhicule ne change plus d'ici la fin)
	var montee_v: bool = _cote((pt[0] as Vector3)) == signe_montee
	if teleski():
		# perches : guides des pylônes (TKD), pendule sans skieur, rappel amorti au lâcher (PercheMeca)
		PercheMeca.placer(self, v, i, String(z[0]), s, pt[0], montee_v, au_rail, _corps_proche)
	# la pince suit la pente du câble ; la partie suspendue balance
	var d3: Vector3 = pt[1]
	v.inclinaison(atan2(d3.y, Vector2(d3.x, d3.z).length()))
	if tricable() and _dt > 0.0 and _corps_proche:
		v.rouler(vitesse_en(s) * regime() * _dt)
	if tricable():
		_articuler_chariot_3s(i)     # (à toute distance posée : les galets restent sur le porteur dessiné)
	var charge: float = OccupationRemontees.PAX_KG * passagers(i, montee_v) if not teleski() else 0.0
	if _dt > 0.0:
		var m0: float = v.masse
		v.masse = m0 + charge
		# (véhicule guidé en gare : la pince tient le siège droit ; ailleurs, équilibre sous la charge)
		v.psi0 = 0.0
		if z[0] == "ligne" or not guide_psi():
			v.psi0 = v.psi0_joueur if not is_nan(v.psi0_joueur) else (v.psi0_tire if montee_v else 0.0)
		# (air : traînée dans le pendule, en ligne seulement — en gare, abrité)
		v.poser_air(vent_en(v.position), _rho_air, int(round(charge / OccupationRemontees.PAX_KG)), z[0] != "ligne")
		v.dv_pince = dv_pince()
		v.limite_psi = limite_guide(s)
		# siège à pince fixe : pas de guide en gare, il balance librement autour de la poulie
		v.balancer(_dt, z[0] != "ligne", fixe())
		v.masse = m0
	# corps de collision (base directe) : suit aussi le balancement — sur les
	# lignes proches seulement (déplacer des centaines de corps à chaque
	# image coûtait plus que tout le reste)
	if collisions_actives and _corps_proche and i < _corps.size() and _corps[i] != null:
		var sx: float = 1.0 if sens_droite else -1.0
		var pv: Vector3 = Vector3(v.pivot.x * sx, v.pivot.y, v.pivot.z)
		var bal: Transform3D = Transform3D(Basis.from_euler(Vector3(v.phi, 0.0, v.psi * sx)), pv) * Transform3D(Basis.IDENTITY, -pv)
		(_corps[i][0] as Node3D).transform = Transform3D(b, pt[0]) * bal
		_corps_actif(i, true)
	else:
		_corps_actif(i, false)
	# pièces animées selon la place dans la gare
	var ouverture: float = 0.0
	var gc: float = 1.0
	if z[0] != "ligne":
		var x: float = z[1]
		var l: float = z[2]
		ouverture = ouverture_pince(x, l)
		# garde-corps automatique : relevé à la fin de la décélération, baissé
		# au début du lanceur d'accélération (retour d'utilisateur, 23/10/2026)
		# (fixe : relevé avant le débarquement, baissé après l'embarquement)
		var x_haut: float = x_debarquement() - 3.0 if fixe() else L_FREIN - 2.0
		var x_bas: float = x_arret(l) + 2.0 if fixe() else l - L_FREIN
		gc = 1.0 - clampf((x - x_haut) / 2.0, 0.0, 1.0) * clampf((x_bas - x) / 2.0, 0.0, 1.0)
		if traverse(i) and _lie_zone(z[0]):
			gc = 1.0              # il traverse la gare intermédiaire sans s'arrêter
	# siège sans bulle : ce sont les passagers qui baissent le garde-corps — un siège vide monte et redescend
	# garde-corps relevé (retour d'utilisateur du 24/11/2026 ; sièges à bulle inchangés : la bulle est automatique)
	if not v.cabine and v._bulle == null and not teleski() and is_nan(v.psi0_joueur) and passagers(i, montee_v) == 0:
		gc = 0.0
	if crete != null and crete.avance(i, montee_v) > -TelesiegeCrete.LEVE_GARDE_CORPS:
		gc = 0.0
	v.ouvrir_pince(ouverture)
	v.garde_corps(gc)
	v.bulle(gc)
	if v.cabine:
		var porte: float = 0.0
		if z[0] != "ligne":
			var x2: float = z[1]
			var l2: float = z[2]
			porte = clampf((minf(x2, l2 - x2) - L_FREIN) / 2.0, 0.0, 1.0)
			if traverse(i) and arret_inter(z[0]):
				# (quai court de l'intermédiaire à arrêt : ouvertes le long du quai, fermées avant de repartir)
				porte = clampf(minf(x2 - L_FREIN, fin_quai_arret() - x2) / PORTES_ARRET, 0.0, 1.0)
		v.portes(porte)
		if i < _corps.size() and _corps[i] != null:
			for cs in _corps[i][1]:
				(cs as CollisionShape3D).disabled = porte > 0.5


## Axe coudé (pylônes décalés) donné au nuanceur du câble : il juge le brin depuis l'axe, pas depuis x = 0.
func _axe_nuanceur(m: ShaderMaterial) -> void:
	var ad: PackedFloat32Array = PackedFloat32Array()
	var ax: PackedFloat32Array = PackedFloat32Array()
	if axe_coude and not teleski():
		ad.append(0.0)
		ax.append(0.0)
		for p in pylones:
			if ad.size() < 7 and (p as Dictionary).has("x"):
				ad.append(float(p["d"]))
				ax.append(float(p["x"]))
		ad.append(longueur_h())
		ax.append(0.0)
	var n: int = ad.size()
	ad.resize(8)
	ax.resize(8)
	m.set_shader_parameter("axe_d", ad)
	m.set_shader_parameter("axe_x", ax)
	m.set_shader_parameter("n_axe", n)
