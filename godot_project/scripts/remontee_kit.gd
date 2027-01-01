class_name RemonteeKit
extends RefCounted
## Kit commun des remontées mécaniques (pylônes, véhicules, lignes) :
## matériaux partagés et primitives (boîte, cylindre, tube cintré, galet).
## Tout est posé dans le repère LOCAL du parent : X en travers de la ligne,
## Y vers le haut, −Z vers l'amont.

static var _mats: Dictionary = {}

const COULEURS: Dictionary = {
	"galva": [Color(0.70, 0.72, 0.74), 0.45, 0.85],
	"peinture_gris": [Color(0.62, 0.64, 0.66), 0.55, 0.30],      # pylônes Doppelmayr / Poma
	"peinture_anthracite": [Color(0.20, 0.21, 0.23), 0.55, 0.30],
	"acier": [Color(0.48, 0.50, 0.52), 0.35, 0.90],
	"acier_delta": [Color(0.36, 0.42, 0.43), 0.55, 0.25],      # charpente des gares « Delta », gris-vert (photos)
	"acier_noir": [Color(0.09, 0.09, 0.10), 0.45, 0.60],
	"caoutchouc": [Color(0.05, 0.05, 0.05), 0.85, 0.0],
	"beton": [Color(0.66, 0.65, 0.62), 0.95, 0.0],
	"beton_ocre": [Color(0.70, 0.60, 0.44), 0.95, 0.0],      # pile en béton teinté des gares de télésiège (GareTsd) — ESTIMÉ
	"jaune_securite": [Color(0.95, 0.75, 0.08), 0.6, 0.1],
	"tapis_clair": [Color(0.66, 0.67, 0.66), 0.92, 0.0],     # tapis d'embarquement (estimé sur vidéo)
	"tapis_fonce": [Color(0.42, 0.43, 0.43), 0.92, 0.0],
	"tapis_brique": [Color(0.46, 0.20, 0.14), 0.92, 0.0],     # tapis alvéolé des quais (photos, funitel de Péclet ; teinte ESTIMÉE)
	"tapis_ardoise": [Color(0.27, 0.27, 0.28), 0.92, 0.0],    # tapis alvéolé noir des quais, sali (photos, Grand Fond, Perdrix ; teinte ESTIMÉE)
	"rouge_ressort": [Color(0.72, 0.10, 0.08), 0.5, 0.3],
	"jaune_ressort": [Color(0.92, 0.78, 0.10), 0.5, 0.3],
	"bleu_ressort": [Color(0.12, 0.30, 0.72), 0.5, 0.3],
	"assise_bleue": [Color(0.10, 0.26, 0.58), 0.62, 0.0],
	"assise_noire": [Color(0.13, 0.13, 0.15), 0.62, 0.0],          # garniture synthétique, pas un aplat noir
	"assise_grise": [Color(0.36, 0.37, 0.40), 0.70, 0.0],
	"coque_siege": [Color(0.22, 0.23, 0.25), 0.45, 0.15],      # coque plastique du dossier, bac d'assise
	"cable": [Color(0.30, 0.30, 0.30), 0.40, 0.85],
	"caillebotis": [Color(0.55, 0.57, 0.58), 0.6, 0.7],
	"blanc_plaque": [Color(0.94, 0.94, 0.92), 0.6, 0.0],
	"cabine_rouge": [Color(0.72, 0.07, 0.10), 0.35, 0.35],
	"matelas_piste": [Color(0.70, 0.07, 0.07), 0.85, 0.0],
	"cabine_noire": [Color(0.07, 0.07, 0.08), 0.35, 0.35],
	"creme_suspente": [Color(0.80, 0.77, 0.66), 0.55, 0.15],    # vieille peinture crème (photo, téléphérique à un porteur)
	"bordeaux_sancy": [Color(0.47, 0.06, 0.12), 0.40, 0.30],    # chariot et garde-corps du téléphérique du Sancy (photos ; teinte ESTIMÉE)
	"bleu_chariot": [Color(0.08, 0.30, 0.70), 0.40, 0.30],      # chariot et garde-corps de l'ancien téléphérique du Sancy (photos ; teinte ESTIMÉE)
	"cabine_blanche": [Color(0.92, 0.93, 0.94), 0.35, 0.30],
	"cabine_bleue": [Color(0.08, 0.28, 0.62), 0.35, 0.35],
	"joint": [Color(0.04, 0.04, 0.04), 0.9, 0.0],
	# d'après photos de lignes Doppelmayr (Commons, Bürserberg 2024) :
	"galva_pylone": [Color(0.66, 0.68, 0.69), 0.55, 0.75],     # acier galvanisé brut, mat
	"galva_mat": [Color(0.49, 0.51, 0.49), 0.88, 0.20],        # galvanisé vieilli, gris moyen sans reflet (photos de funitel)
	"galva_patine": [Color(0.55, 0.53, 0.48), 0.75, 0.55],     # flasques ternies, rouille légère
	"galva_sombre": [Color(0.34, 0.35, 0.35), 0.62, 0.60],     # flasques de balancier patinées (modèle 2026)
	"garniture": [Color(0.80, 0.78, 0.70), 0.70, 0.0],         # garniture de galet claire
	"moyeu": [Color(0.74, 0.75, 0.76), 0.30, 0.85],            # jante alu
	"moyeu_rouge": [Color(0.70, 0.12, 0.12), 0.45, 0.30],
	"plaque_bleue": [Color(0.06, 0.30, 0.68), 0.5, 0.1],
	"jaune_poulie": [Color(0.93, 0.68, 0.06), 0.45, 0.25],      # poulie de demi-tour (photo Commons)
	# pince D-Line (photos Commons, maquettes Doppelmayr Wolfurt / Valiserabahn)
	"alu_pince": [Color(0.72, 0.73, 0.74), 0.38, 0.80],
	"ressort_gris": [Color(0.62, 0.64, 0.67), 0.45, 0.55],
	"polyurethane": [Color(0.93, 0.91, 0.84), 0.55, 0.0],
	"noir_mat": [Color(0.05, 0.05, 0.06), 0.80, 0.10],
	# pince des télécabines « œuf » et intérieur des cabines récentes, d'après photos (24/12/2026) — teintes ESTIMÉES
	"rouille_mate": [Color(0.27, 0.19, 0.15), 0.92, 0.15],      # barillets brun rouille
	"bandage_bleu": [Color(0.34, 0.44, 0.56), 0.75, 0.0],       # bandage bleu-gris des galets hauts
	"catadioptre": [Color(0.86, 0.06, 0.05), 0.22, 0.10],
	"feutre_anthracite": [Color(0.17, 0.175, 0.185), 0.98, 0.0],  # plafond des cabines
	# modèles achetés du 3S (Cimes-modeles m16, m20) : teintes de leurs rendus d'origine, plus claires que noir_mat
	# et peinture_anthracite (le « noir » de leurs atlas est un gris 0,12 ; la suspente, rendue ≈ 0,27)
	"gris_noir": [Color(0.15, 0.15, 0.16), 0.60, 0.10],
	"anthracite_modele": [Color(0.27, 0.28, 0.28), 0.55, 0.10],
	"bleu_logo": [Color(0.10, 0.30, 0.65), 0.5, 0.0],        # vague du logo STGM (bulles des Lanches)
	"pierre": [Color(0.52, 0.50, 0.46), 0.95, 0.0],            # moellons des cabines de conducteur
	"neige_damee": [Color(0.96, 0.97, 0.99), 0.92, 0.0],       # talus et rampes des gares
	"toit_bardeaux": [Color(0.24, 0.23, 0.22), 0.9, 0.0],
	# carénages de gare par constructeur (photos des reportages, voir GareCarenage)
	"vitrage_sombre": [Color(0.09, 0.11, 0.14), 0.12, 0.35],   # vitres vues de jour, opaques
	"toit_bleu_nuit": [Color(0.07, 0.10, 0.20), 0.35, 0.45],   # toit nervuré UNI-G (Tignes)
	"bleu_doppelmayr": [Color(0.10, 0.24, 0.62), 0.45, 0.15],
	# machinerie amont du Funival (vidéo de visite de la salle des machines)
	"bleu_poulie_funi": [Color(0.10, 0.46, 0.86), 0.45, 0.10],
	"cuivre_garniture": [Color(0.62, 0.40, 0.27), 0.40, 0.55],
	"bleu_reducteur": [Color(0.12, 0.14, 0.40), 0.55, 0.20],
	"bleu_moteur": [Color(0.38, 0.62, 0.80), 0.50, 0.15],
	"vert_sol_machine": [Color(0.10, 0.58, 0.30), 0.85, 0.0],
	"toit_noir": [Color(0.05, 0.05, 0.06), 0.30, 0.40],        # voûte Poma / Ingélo
	"rouge_val": [Color(0.74, 0.07, 0.09), 0.45, 0.15],        # liseré Val d'Isère
	"mousse_rouge": [Color(0.82, 0.14, 0.08), 0.85, 0.0],      # protections des poteaux
	# parements des gares de funitel (GareFunitel), d'après photos — teintes ESTIMÉES
	"vert_noir": [Color(0.16, 0.185, 0.175), 0.55, 0.25],         # bac acier vert très sombre (départ de Péclet, photos)
	"bois_blond": [Color(0.74, 0.55, 0.27), 0.82, 0.0],
	"crepi_gris": [Color(0.72, 0.69, 0.68), 0.95, 0.0],
	"tole_grise": [Color(0.40, 0.40, 0.38), 0.55, 0.25],
	"tole_creme": [Color(0.86, 0.79, 0.60), 0.65, 0.10],        # bac acier crème des années 1970 (photo, Perdrix)
	"tole_passee": [Color(0.44, 0.36, 0.30), 0.80, 0.05],       # (le même, rouillé par bandes)
	"tole_brune": [Color(0.17, 0.12, 0.11), 0.60, 0.20],
	"cuivre_brun": [Color(0.33, 0.24, 0.23), 0.70, 0.15],
	"bois_meleze": [Color(0.56, 0.36, 0.19), 0.80, 0.0],       # bardage des gares de télécabine
	"crepi": [Color(0.86, 0.84, 0.79), 0.95, 0.0],
	# téléskis (photos Commons : Poma, Doppelmayr, enrouleurs)
	"orange_perche": [Color(0.95, 0.40, 0.06), 0.55, 0.05],
	"jaune_perche": [Color(0.86, 0.62, 0.08), 0.50, 0.05],      # perche à rondelle des enrouleurs (photos)
	"alu_boitier": [Color(0.46, 0.47, 0.48), 0.65, 0.35],       # fonte d'aluminium des enrouleurs
	"gris_rondelle": [Color(0.09, 0.09, 0.10), 0.80, 0.0],
	"rouge_rondelle": [Color(0.72, 0.13, 0.06), 0.70, 0.0],
	"corde_brune": [Color(0.17, 0.07, 0.06), 0.90, 0.0],
	"corde_chanvre": [Color(0.78, 0.69, 0.50), 0.95, 0.0],     # cordes des files d'attente (photos du 25/12/2026)
	"fonte_noire": [Color(0.10, 0.11, 0.13), 0.60, 0.45],       # levier et col de cygne des douilles
	"ressort_brun": [Color(0.13, 0.085, 0.07), 0.65, 0.45],     # ressort à spires jointives, brun rouille
	"vert_treillis": [Color(0.08, 0.36, 0.30), 0.55, 0.30],     # portiques Doppelmayr
	"filet_bleu": [Color(0.12, 0.34, 0.82), 0.85, 0.0],
	"filet_orange": [Color(0.93, 0.36, 0.12), 0.85, 0.0],      # filets de couloir des téléskis (photos du Signal, du Montet)
	"mousse_jaune": [Color(0.92, 0.88, 0.22), 0.85, 0.0],
	"mousse_orange": [Color(0.96, 0.33, 0.08), 0.85, 0.0],     # protections des gares de téléski (photos du Chardonnet)
	"bois_vert": [Color(0.24, 0.40, 0.33), 0.85, 0.0],          # cabane du perchman
	"tapis_vert": [Color(0.16, 0.42, 0.20), 0.90, 0.0],
	"feu_vert": [Color(0.10, 0.85, 0.25), 0.30, 0.0],
	"vert_sortie": [Color(0.0, 0.52, 0.24), 0.60, 0.0],          # panneaux « Sortie » (gare de Bellevarde)
	"rouille": [Color(0.36, 0.20, 0.12), 0.80, 0.45],          # cerces du tunnel de piste
	# gares de l'Olympique (vidéos de la ligne) : chalet aval, gare amont
	"toit_brun": [Color(0.30, 0.22, 0.17), 0.85, 0.0],
	"bois_fonce": [Color(0.36, 0.22, 0.14), 0.85, 0.0],
	"bois_grise": [Color(0.47, 0.44, 0.40), 0.85, 0.0],       # bardage de mélèze vieilli (Fornet amont)
	"bleu_ardoise": [Color(0.30, 0.36, 0.43), 0.60, 0.35],     # charpente des sabots de gare (Fornet amont)
	"rouge_roue": [Color(0.66, 0.018, 0.014), 0.62, 0.0],        # roues en tôle pleine de 1974 : rouge franc (photo)
	"cercle_roue": [Color(0.86, 0.85, 0.84), 0.20, 0.55],
	"jante_roue": [Color(0.07, 0.07, 0.075), 0.55, 0.20],
	"rouge_poulie": [Color(0.76, 0.07, 0.08), 0.30, 0.25],     # roue de demi-tour ajourée (photos du 22/12/2026)
	"orange_sabot": [Color(0.78, 0.33, 0.18), 0.70, 0.10],     # garnitures des sabots de porteurs
	"panneau_solaire": [Color(0.08, 0.10, 0.16), 0.25, 0.6],
	# funiculaire ancien (voiture de bois, gares et machinerie de 1898) : teintes ESTIMÉES d'après photos d'un reportage
	"vert_bouteille": [Color(0.11, 0.42, 0.19), 0.45, 0.0],     # caisse
	"vert_pylone_1975": [Color(0.17, 0.29, 0.24), 0.60, 0.10],  # charpentes peintes de Charlannes (photos)
	"brun_treillis_1976": [Color(0.36, 0.32, 0.28), 0.65, 0.10],    # charpentes de treillis de 1976, brun-gris (photos)
	"blanc_treillis_1976": [Color(0.77, 0.76, 0.71), 0.62, 0.05],   # les mêmes, repeintes en blanc cassé
	"vert_wagon_fonce": [Color(0.05, 0.19, 0.13), 0.55, 0.15],  # châssis, ferronneries
	# télécabine de 1974 en fin de carrière : peintures ternies, béton usé et humide (teintes ESTIMÉES sur photos)
	"jaune_rail_use": [Color(0.66, 0.43, 0.13), 0.88, 0.0],      # ocre sali et mat, relevé sur six photos des rails
	"neon": [Color(0.95, 0.97, 1.0), 0.5, 0.0],
	"beton_use": [Color(0.36, 0.35, 0.32), 0.60, 0.0],
	"parpaing": [Color(0.50, 0.485, 0.45), 0.96, 0.0],           # murs de parpaings bruts (photos de la Perdrix)
	"beton_banche": [Color(0.47, 0.46, 0.43), 0.93, 0.0],       # béton coffré à la planche
	"tole_ondulee": [Color(0.50, 0.52, 0.53), 0.60, 0.25],      # dessous de couverture en tôle ondulée
	"beton_tache": [Color(0.78, 0.75, 0.67), 0.92, 0.0],         # massif de béton clair, taché (contrepoids de 1974, photo)
	"beton_garage": [Color(0.31, 0.30, 0.275), 0.97, 0.0],       # sol usé et mat du garage (photos)
	"beton_gras": [Color(0.19, 0.185, 0.17), 0.70, 0.0],         # sol gras et sombre sous les tapis (même gare, photo)
	"crepi_use": [Color(0.44, 0.42, 0.38), 0.92, 0.0],
	"blanc_use": [Color(0.74, 0.73, 0.68), 0.70, 0.0],
	"alu_use": [Color(0.42, 0.42, 0.41), 0.80, 0.15],
	"vert_machine": [Color(0.09, 0.27, 0.15), 0.60, 0.10],
	"tole_machine": [Color(0.19, 0.23, 0.21), 0.65, 0.15],
	"bleu_marine": [Color(0.085, 0.125, 0.22), 0.55, 0.10],     # chariots et suspentes de la Meije (photos)
	"rouille_vive": [Color(0.46, 0.19, 0.09), 0.85, 0.0],        # mors et galets des pinces de 1974 (photo)
	"bleu_chassis": [Color(0.13, 0.22, 0.46), 0.60, 0.10],
	"creme_interieur": [Color(0.93, 0.90, 0.78), 0.60, 0.0],
	"rouge_carmin": [Color(0.55, 0.07, 0.10), 0.50, 0.0],       # bancs de lattes
	"bois_verni": [Color(0.46, 0.25, 0.11), 0.30, 0.0],
	"rideau_blanc": [Color(0.95, 0.95, 0.92), 0.95, 0.0],
	"toile_toit": [Color(0.60, 0.61, 0.59), 0.80, 0.0],
	"laiton": [Color(0.78, 0.60, 0.24), 0.30, 0.85],
	"vert_de_gris": [Color(0.55, 0.72, 0.68), 0.65, 0.0],       # bardage des pignons des halles
	"ardoise": [Color(0.31, 0.33, 0.37), 0.70, 0.0],
	"andesite": [Color(0.41, 0.41, 0.42), 0.92, 0.0],           # moellons sombres
	"joint_clair": [Color(0.74, 0.72, 0.66), 0.95, 0.0],
	"cuir_courroie": [Color(0.42, 0.33, 0.23), 0.80, 0.0],
	"dent_bois": [Color(0.74, 0.60, 0.40), 0.75, 0.0],          # dents de bois de la roue du premier étage
	"jaune_mur": [Color(0.90, 0.82, 0.45), 0.85, 0.0],          # soubassement peint de la salle des machines
	"mosaique": [Color(0.86, 0.84, 0.76), 0.55, 0.0],
}


## (Caches sous verrou : les remontées se construisent sur un autre fil.)
static var verrou: Mutex = Mutex.new()


static func mat(nom: String) -> StandardMaterial3D:
	verrou.lock()
	var m: StandardMaterial3D = _mats.get(nom)
	verrou.unlock()
	if m == null:
		m = FilPrincipal.demander(_mat_neuve.bind(nom))      # (verrou rendu : voir FilPrincipal)
	return m


## Au chargement, sur le fil principal : une matière de chaque sorte, en simple et en double face. La première de chaque
## sorte fait compiler son nuanceur (75 à 90 ms) ; à la demande d'un fil, ce serait une image longue en plein jeu.
static func preparer_matieres() -> void:
	if _preparees or DisplayServer.get_name() == "headless" or OS.has_feature("web"):
		return
	_preparees = true
	var t0: int = Time.get_ticks_msec()
	for nom in ["acier", "caoutchouc_pastilles", "bardage_clair", "vitre_chalet", "vitre", "vitre_teintee", "bulle"]:
		_sortes.append(FilPrincipal.copie(mat(nom), {"cull_mode": BaseMaterial3D.CULL_DISABLED}))
	for face in [BaseMaterial3D.CULL_BACK, BaseMaterial3D.CULL_DISABLED]:
		_sortes.append(FilPrincipal.copie(mat("vitre"), {"cull_mode": face}))
		_sortes.append(FilPrincipal.copie(mat("acier"), {"cull_mode": face, "shading_mode": BaseMaterial3D.SHADING_MODE_UNSHADED}))
	if FilPrincipal.controle:
		print("MATIERES du kit prêtes en %d ms" % (Time.get_ticks_msec() - t0))


static var _preparees: bool = false
static var _sortes: Array = []          # (gardées : le nuanceur d'une sorte disparaît avec sa dernière matière)


static func _mat_neuve(nom: String) -> StandardMaterial3D:
	verrou.lock()
	var m: StandardMaterial3D = _mat(nom)
	verrou.unlock()
	return m


## Matière peinte d'une couleur de livrée, rangée sous `nom` parmi celles du kit (pièces, fusion, nuit comme les autres).
static func mat_couleur(nom: String, c: Color) -> void:
	verrou.lock()
	var deja: bool = _mats.has(nom)
	verrou.unlock()
	if not deja:
		FilPrincipal.demander(_mat_couleur_neuve.bind(nom, c))


static func _mat_couleur_neuve(nom: String, c: Color) -> StandardMaterial3D:
	verrou.lock()
	if not _mats.has(nom):
		var m: StandardMaterial3D = _mat("peinture_gris").duplicate()
		m.resource_name = "remontee_" + nom
		m.albedo_color = c
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		_mats[nom] = m
	var r: StandardMaterial3D = _mats[nom]
	verrou.unlock()
	return r


static func _mat(nom: String) -> StandardMaterial3D:
	if _mats.has(nom):
		return _mats[nom]
	var m: StandardMaterial3D = StandardMaterial3D.new()
	m.resource_name = "remontee_" + nom
	if nom == "caoutchouc_pastilles":
		# dalles de caoutchouc noir à pastilles rondes des quais de télécabine (retour d'essai PC du 29/11/2026 : « il
		# est recouvert d'un caoutchouc noir avec des trous ronds, truc standard ») : pastilles de 2,5 cm au pas de
		# 5 cm, en coordonnées du monde (triplanaire), plus claires et moins rugueuses que le fond
		var n: int = 32
		var im: Image = Image.create(n, n, false, Image.FORMAT_RGB8)
		for y in range(n):
			for x in range(n):
				var dx: float = (x + 0.5) / n - 0.5
				var dy: float = (y + 0.5) / n - 0.5
				var r: float = sqrt(dx * dx + dy * dy)
				var v: float = 0.085 if r < 0.25 else (0.055 if r < 0.30 else 0.07)
				im.set_pixel(x, y, Color(v, v, v))
		im.generate_mipmaps()
		m.albedo_texture = ImageTexture.create_from_image(im)
		m.uv1_triplanar = true
		m.uv1_world_triplanar = true
		m.uv1_scale = Vector3(20.0, 20.0, 20.0)
		m.roughness = 0.85
		m.metallic = 0.0
	elif nom == "vitre_chalet":
		# vitres du chalet d'opérateur : intérieur de bois éclairé, lueur chaude de jour comme de nuit (photo)
		m.albedo_color = Color(0.42, 0.33, 0.22)
		m.roughness = 0.10
		m.metallic = 0.0
		m.emission_enabled = true
		m.emission = Color(1.0, 0.80, 0.52)
		m.emission_energy_multiplier = 0.55
	elif nom in ["beton_use", "beton_garage", "beton_tache", "beton_gras"]:
		# sols et murs de gare anciens : usure et taches d'humidité, en coordonnées du monde (carreau de 6 m)
		var nu: int = 128
		var iu: Image = Image.create(nu, nu, false, Image.FORMAT_RGB8)
		var fn: FastNoiseLite = FastNoiseLite.new()
		fn.seed = 74
		fn.frequency = 0.035
		var base: Color = COULEURS[nom][0]
		var tache: float = 1.0 if nom in ["beton_use", "beton_garage"] else 2.0
		for yu in range(nu):
			for xu in range(nu):
				# (raccord aux bords : quatre tirages fondus)
				var u: float = float(xu) / nu
				var w: float = float(yu) / nu
				var g: float = lerpf(lerpf(fn.get_noise_2d(xu, yu), fn.get_noise_2d(xu - nu, yu), u), lerpf(fn.get_noise_2d(xu, yu - nu), fn.get_noise_2d(xu - nu, yu - nu), u), w)
				var k2: float = 1.0 + 0.30 * g - 0.16 * tache * smoothstep(0.08, 0.40, g) + 0.05 * (float((xu * 73 + yu * 151 + xu * yu * 7) % 17) / 17.0 - 0.5)
				iu.set_pixel(xu, yu, Color(base.r * k2, base.g * k2, base.b * k2))
		iu.generate_mipmaps()
		m.albedo_texture = ImageTexture.create_from_image(iu)
		m.uv1_triplanar = true
		m.uv1_world_triplanar = true
		m.uv1_scale = Vector3.ONE / (6.0 if nom in ["beton_use", "beton_garage"] else 2.5)
		m.roughness = COULEURS[nom][1]
		m.metallic = 0.0
	elif nom in ["parpaing", "beton_banche", "tole_ondulee"]:
		# maçonnerie et tôles des gares de 1974, dessinées d'après photos : blocs de 50 × 20 cm à joints creux ; empreinte des
		# planches de coffrage de 20 cm ; ondes de 15 cm. Coordonnées de la pièce posée dans le monde (même échelle partout)
		var np: int = 128
		var ip: Image = Image.create(np, np, false, Image.FORMAT_RGB8)
		var bp: Color = COULEURS[nom][0]
		var fp: FastNoiseLite = FastNoiseLite.new()
		fp.seed = 1974
		fp.frequency = 0.05
		for yp in range(np):
			for xp in range(np):
				var kp: float = 1.0 + 0.05 * (float((xp * 37 + yp * 91 + xp * yp * 5) % 19) / 19.0 - 0.5)
				var up: float = float(xp) / np
				var gp: float = lerpf(fp.get_noise_2d(xp, yp), fp.get_noise_2d(xp - np, yp), up)
				if nom == "parpaing":                 # carreau de 1 m : deux blocs, cinq rangs
					var rg: int = yp * 5 / np
					var dy: float = absf(fposmod(yp * 5.0 / np, 1.0) - 0.5)
					var dx: float = absf(fposmod(xp * 2.0 / np + 0.5 * (rg % 2), 1.0) - 0.5)
					kp *= 0.94 + 0.05 * float((rg * 7 + int(xp * 2.0 / np + 0.5 * (rg % 2)) % 2 * 3) % 5) / 2.0 + 0.10 * gp
					if dy > 0.455 or dx > 0.482:
						kp *= 0.66
				elif nom == "beton_banche":           # carreau de 1 m : cinq planches
					var pl: int = yp * 5 / np
					kp *= [1.0, 0.93, 1.05, 0.96, 1.02][pl] + 0.14 * gp
					if fposmod(yp * 5.0 / np, 1.0) < 0.05:
						kp *= 0.78
				else:                                 # carreau de 60 cm : quatre ondes, coulures
					kp *= 0.86 + 0.26 * cos(TAU * 4.0 * up) + 0.10 * gp
				ip.set_pixel(xp, yp, Color(bp.r * kp, bp.g * kp, bp.b * kp))
		ip.generate_mipmaps()
		m.albedo_texture = ImageTexture.create_from_image(ip)
		m.uv1_triplanar = true
		m.uv1_world_triplanar = nom != "tole_ondulee"
		m.uv1_scale = Vector3.ONE / (0.6 if nom == "tole_ondulee" else 1.0)
		m.roughness = COULEURS[nom][1]
		m.metallic = COULEURS[nom][2]
	elif nom == "neon":
		# tube fluorescent allumé (plafonds de gare)
		m.albedo_color = Color(0.95, 0.97, 1.0)
		m.emission_enabled = true
		m.emission = Color(0.93, 0.97, 1.0)
		m.emission_energy_multiplier = 1.6
	elif nom == "bardage_clair":
		# bardage de mélèze clair à lames verticales de 14 cm (chalet d'opérateur récent, d'après photo d'utilisateur du
		# 23/12/2026) : quatre lames par carreau de 56 cm, teintes légèrement inégales, joint sombre ; triplanaire en
		# repère de la pièce, les lames restent verticales sur les quatre murs
		var nb: int = 64
		var ib: Image = Image.create(nb, 4, false, Image.FORMAT_RGB8)
		var tons: Array = [1.0, 0.93, 1.05, 0.97]
		for xb in range(nb):
			var k: float = float(tons[(xb * 4) / nb])
			if xb % (nb / 4) == 0:
				k = 0.50
			elif xb % (nb / 4) == 1:
				k *= 0.86
			for yb in range(4):
				ib.set_pixel(xb, yb, Color(0.74 * k, 0.60 * k, 0.44 * k))
		ib.generate_mipmaps()
		m.albedo_texture = ImageTexture.create_from_image(ib)
		m.uv1_triplanar = true
		m.uv1_scale = Vector3(1.0 / 0.56, 1.0 / 0.56, 1.0 / 0.56)
		m.roughness = 0.85
		m.metallic = 0.0
	elif nom == "vitre":
		m.albedo_color = Color(0.55, 0.68, 0.74, 0.35)
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.roughness = 0.05
		m.metallic = 0.4
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
	elif nom == "vitre_bleue":
		m.albedo_color = Color(0.10, 0.42, 0.62, 0.62)   # vitrage bleuté (Grande Motte)
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.roughness = 0.04
		m.metallic = 0.5
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
	elif nom == "vitre_bleu_clair":
		m.albedo_color = Color(0.42, 0.66, 0.80, 0.50)   # vitrage bleuté clair (Olympique, vidéos)
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.roughness = 0.04
		m.metallic = 0.4
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
	elif nom == "vitre_teintee":
		m.albedo_color = Color(0.20, 0.21, 0.23, 0.55)  # polycarbonate gris (Omega)
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.roughness = 0.04
		m.metallic = 0.5
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
	elif nom == "bulle":
		m.albedo_color = Color(0.30, 0.31, 0.33, 0.45)    # polycarbonate fumé gris neutre (vidéos des Lanches)
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.roughness = 0.08
		m.metallic = 0.2
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
	else:
		var c: Array = COULEURS.get(nom, [Color(1, 0, 1), 0.5, 0.0])
		m.albedo_color = c[0]
		m.roughness = c[1]
		m.metallic = c[2]
	m.set_meta(&"metal0", m.metallic)
	m.metallic *= _k_metal
	_mats[nom] = m
	return m


## La nuit, les métaux des remontées (pylônes galvanisés à 0,75, jantes, pinces, câbles) n'ont plus que le ciel noir à
## refléter : presque sans diffusion, ils passaient au noir et la ligne construite devenait monochrome, alors que sa
## version cuite (lumière cuite dans la couleur), montrée pendant la construction, gardait ses gris et ses couleurs
## (retour d'essai PWA du 21/11/2026 : « quand la remontée se construit c'est pas blafard mais ensuite c'est blafard de
## nuit »). Part métallique réduite avec la nuit (main._maj_jour), rendue le jour.
const REDUCTION_METAL_NUIT: float = 0.8
static var _k_metal: float = 1.0


static func regler_nuit(n: float) -> void:
	var k: float = 1.0 - REDUCTION_METAL_NUIT * clampf(n, 0.0, 1.0)
	if absf(k - _k_metal) < 0.01 and not (k == 1.0 and _k_metal != 1.0):
		return
	verrou.lock()
	_k_metal = k
	for m in _mats.values():
		if (m as StandardMaterial3D).has_meta(&"metal0"):
			(m as StandardMaterial3D).metallic = float((m as StandardMaterial3D).get_meta(&"metal0")) * k
	verrou.unlock()


## Peintures et inscriptions dessinées sans ombrage (textes, logos, bleu des tracés, voûte sombre d'un tunnel) : la nuit,
## elles restaient à leur couleur de plein jour et brillaient sur des murs sombres (27/12/2026). Une peinture n'émet rien :
## de nuit, dehors, elle reçoit la lumière comme son support (ombrage par pixel), de jour rien ne change. Celles dont le
## maillage n'a pas de normales sont seulement multipliées par la lumière du relief. Ce qui luit vraiment (pendule d'un
## portique, chronomètre) n'est pas inscrit. Une matière translucide au soleil (bâche) : son émission suit le jour.
static var _peintures: Array = []          # [WeakRef d'un BaseMaterial3D, couleur de jour, mode, émission de jour]
const PEINT_OMBRE: int = 0
const PEINT_TEINTE: int = 1
const PEINT_TRANSLUCIDE: int = 2
static var peintures_ombrees: bool = false
static var _decor_peintures: Color = Color(1, 1, 1)
const GROUPE_PEINT: StringName = &"inscription_peinte"      # Label3D peints : ombrés la nuit


static func peinture(m: BaseMaterial3D, mode: int = PEINT_OMBRE) -> BaseMaterial3D:
	verrou.lock()
	var e: Array = [weakref(m), m.albedo_color, mode, m.emission_energy_multiplier]
	_peintures.append(e)
	_peindre(m, e)
	verrou.unlock()
	return m


static func _peindre(m: BaseMaterial3D, e: Array) -> void:
	if e[2] == PEINT_TRANSLUCIDE:
		m.emission_energy_multiplier = float(e[3]) * _decor_peintures.get_luminance()
	elif e[2] == PEINT_TEINTE:
		var c: Color = e[1]
		var l: Color = c.srgb_to_linear()
		var t: Color = Color(l.r * _decor_peintures.r, l.g * _decor_peintures.g, l.b * _decor_peintures.b).linear_to_srgb()
		m.albedo_color = Color(t.r, t.g, t.b, c.a)
	else:
		m.shading_mode = BaseMaterial3D.SHADING_MODE_PER_PIXEL if peintures_ombrees else BaseMaterial3D.SHADING_MODE_UNSHADED
		if FilPrincipal.ici():
			m.get_rid()        # (nuanceur changé tout de suite, pas à la prochaine pose faite par un fil)


## `ombrees` : nuit dehors ; `decor` : lumière du relief (CycleJour, linéaire ; blanc de jour ou sous terre).
static func eclairer_peintures(ombrees: bool, decor: Color) -> void:
	var bascule: bool = ombrees != peintures_ombrees
	var teinte: bool = absf(decor.r - _decor_peintures.r) + absf(decor.g - _decor_peintures.g) + absf(decor.b - _decor_peintures.b) > 0.004
	if not bascule and not teinte:
		return
	verrou.lock()
	peintures_ombrees = ombrees
	_decor_peintures = decor
	var garde: Array = []
	for e in _peintures:
		var m: BaseMaterial3D = (e[0] as WeakRef).get_ref()
		if m == null:
			continue
		garde.append(e)
		if bascule or int(e[2]) != PEINT_OMBRE:
			_peindre(m, e)
	_peintures = garde
	verrou.unlock()


## Inscriptions rangées ailleurs, par couleur (VehiculeRemontee._mats_texte : numéros des véhicules) : prises au passage.
static func suivre_peintures(d: Dictionary) -> void:
	for m in d.values():
		if m is BaseMaterial3D and not (m as BaseMaterial3D).has_meta(&"peinture"):
			(m as BaseMaterial3D).set_meta(&"peinture", true)
			(m as BaseMaterial3D).resource_name = "texte_peint"
			peinture(m)


## Label3D peint (nom d'une gare, plaque) : même règle.
static func etiquette_peinte(l: Label3D) -> void:
	l.add_to_group(GROUPE_PEINT)
	l.shaded = peintures_ombrees


static func facteur_metal() -> float:
	return _k_metal


static func _mi(parent: Node3D, mesh: Mesh, xf: Transform3D, nom: String) -> MeshInstance3D:
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.mesh = mesh
	mi.name = nom
	mi.transform = xf
	parent.add_child(mi)
	return mi


## Primitives partagées le temps d'une construction : chacune part à la carte
## graphique dès qu'elle est posée sur un nœud, puis la fusion la jette. 40 000
## par ligne (banc des 66 lignes, 02/11/2026) : ~150 000 tampons créés et détruits
## à l'entrée en skieur sur la PWA. Pièces identiques → un seul envoi.
static var _primitives: Dictionary = {}
const MAX_PRIMITIVES: int = 4000


static func _retenir_primitive(cle: String, m: Mesh) -> void:
	verrou.lock()
	if _primitives.size() >= MAX_PRIMITIVES:
		_primitives.clear()
	_primitives[cle] = m
	verrou.unlock()


static func vider_primitives() -> void:
	verrou.lock()
	_primitives.clear()
	verrou.unlock()



## Texte posé par le fil de construction. Un Label3D y remet sa mise en forme et
## son maillage au fil principal, par un appel différé : 41 Label3D « STOP » des
## portillons faisaient une file différée de 59 ms d'un bloc pendant la
## construction de Bollin (relevé du 740M, 07/11/2026). Ici, un maillage de
## texte (TextMesh) calculé une fois, sur le fil qui le crée, figé en ArrayMesh
## et partagé par texte, taille et couleur. Texte centré, lisible depuis +Z,
## sans éclairage, comme le Label3D.
static var _textes_figes: Dictionary = {}
static var _mats_textes: Dictionary = {}


static func texte_fige(parent: Node3D, texte: String, taille: int, px: float, coul: Color,
		aligne: HorizontalAlignment = HORIZONTAL_ALIGNMENT_CENTER, gras: bool = false, lumineux: bool = false) -> MeshInstance3D:
	var am: ArrayMesh = maillage_texte(texte, taille, px, 4.0, aligne, gras)
	var kc: String = coul.to_html() + ("|lumineux" if lumineux else "")
	verrou.lock()
	var m: StandardMaterial3D = _mats_textes.get(kc)
	verrou.unlock()
	if m == null:
		m = FilPrincipal.demander(func() -> StandardMaterial3D:
			var mt: StandardMaterial3D = StandardMaterial3D.new()
			mt.albedo_color = coul
			mt.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			mt.resource_name = "texte_lumineux" if lumineux else "texte_peint"
			if not lumineux:
				peinture(mt)
			return mt)
		verrou.lock()
		_mats_textes[kc] = m
		verrou.unlock()
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.mesh = am
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.set_meta("detail", true)      # de près seulement, comme un Label3D (remontees_domaine)
	mi.set_meta(MeshMerge.SANS_FUSION, true)
	mi.set_meta("sans_collision", true)
	parent.add_child(mi)
	return mi

## Module C++ (OutilsTexte.maillage : mêmes tableaux que le TextMesh, octet pour octet, sans passer par la carte
## graphique) ; sans lui (PWA) ou `texte_cpp_desactive`, le TextMesh. Son get_mesh_arrays() relit le maillage sur la
## carte : sur le fil de construction, chaque nouveau texte bloquait le fil principal ~32 ms (une image de 48 ms sur
## quatre ou cinq près d'une ligne en construction, relevé du PC du 10/11/2026).
static var texte_cpp_desactive: bool = false
static var _ot: Object = null
static var _ot_cherche: bool = false


static func _outils_texte() -> Object:
	if texte_cpp_desactive:
		return null
	if not _ot_cherche:
		verrou.lock()
		if not _ot_cherche:
			if ClassDB.class_exists("OutilsTexte"):
				_ot = ClassDB.instantiate("OutilsTexte")
			_ot_cherche = true
		verrou.unlock()
	return _ot


## Maillage de texte figé (ArrayMesh, tableaux retenus), partagé par texte, taille, pixel, pas de courbe et
## alignement, dans la police des Label3D du jeu. Le TextMesh qui le calcule part avec la fonction : sa mise à jour
## différée ne passe pas au fil principal (un Label3D y faisait aussi générer ses glyphes MSDF : 41 à 70 ms d'appels
## différés vers la salle, relevé du PC du 07/11/2026).
## Pas des courbes de 4 px par défaut : « STOP » 3 015 → 414 sommets, recopiés dans chaque vantail fusionné
## (WebKit : +10 Mo de tampons au pas de 0,5, relevé du NAS).
static func maillage_texte(texte: String, taille: int, px: float, pas_courbe: float = 4.0,
		aligne: HorizontalAlignment = HORIZONTAL_ALIGNMENT_CENTER, gras: bool = false) -> ArrayMesh:
	var cle: String = "%s|%d|%.5f|%.2f|%d" % [texte, taille, px, pas_courbe, aligne] + ("|g" if gras else "")
	var police: Font = PolicesJeu.grasse() if gras else PolicesJeu.reguliere()
	verrou.lock()
	var am: ArrayMesh = _textes_figes.get(cle)
	verrou.unlock()
	if am != null:
		return am
	am = ArrayMesh.new()
	var arr: Array = []
	var ot: Object = _outils_texte()
	if ot != null:
		arr = ot.maillage(police, texte, taille, px, pas_courbe, aligne, TranslationServer.get_tool_locale())
	if arr.is_empty():
		var tm: TextMesh = TextMesh.new()
		tm.text = texte
		tm.font_size = taille
		tm.pixel_size = px
		tm.depth = 0.0
		tm.curve_step = pas_courbe
		tm.horizontal_alignment = aligne
		tm.font = police
		arr = tm.get_mesh_arrays()
	if arr.size() > Mesh.ARRAY_VERTEX and arr[Mesh.ARRAY_VERTEX] != null \
			and not (arr[Mesh.ARRAY_VERTEX] as PackedVector3Array).is_empty():
		if arr[Mesh.ARRAY_NORMAL] == null:
			var nz: PackedVector3Array = PackedVector3Array()      # (texte à plat, face +Z : ombré la nuit)
			nz.resize((arr[Mesh.ARRAY_VERTEX] as PackedVector3Array).size())
			nz.fill(Vector3(0, 0, 1))
			arr[Mesh.ARRAY_NORMAL] = nz
		am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		MeshMerge.retenir(am, 0, arr)
	verrou.lock()
	_textes_figes[cle] = am
	verrou.unlock()
	return am


## Boîte en ArrayMesh (tableaux de MeshMerge, retenus), partagée par taille et matériau.
static var _boites_partagees: Dictionary = {}


static func maillage_boite(taille: Vector3, m: Material) -> ArrayMesh:
	taille = taille.snappedf(0.0001)      # (la pièce a les dimensions de sa clé : voir cylindre)
	var cle: String = "MB%.4f|%.4f|%.4f|%d" % [taille.x, taille.y, taille.z, m.get_instance_id()]
	verrou.lock()
	var b: ArrayMesh = _boites_partagees.get(cle)
	verrou.unlock()
	if b == null:
		b = MeshMerge.maillage_retenu(MeshMerge.arrays_boite(taille), m)
		b.set_meta(MeshMerge.PRIM_BOITE, taille)
		verrou.lock()
		_boites_partagees[cle] = b
		verrou.unlock()
	return b


## Boîte de dimensions `taille`, centrée en `xf`.
static func boite(parent: Node3D, taille: Vector3, xf: Transform3D, m: String) -> MeshInstance3D:
	taille = taille.snappedf(0.0001)      # (la pièce a les dimensions de sa clé : voir cylindre)
	var cle: String = "B%.4f|%.4f|%.4f|%s" % [taille.x, taille.y, taille.z, m]
	verrou.lock()
	var b: ArrayMesh = _primitives.get(cle)
	verrou.unlock()
	if b == null:
		b = MeshMerge.maillage_retenu(MeshMerge.arrays_boite(taille), mat(m))
		b.set_meta(MeshMerge.PRIM_BOITE, taille)
		_retenir_primitive(cle, b)
	return _mi(parent, b, xf, m)


static func boite_en(parent: Node3D, taille: Vector3, centre: Vector3, m: String) -> MeshInstance3D:
	return boite(parent, taille, Transform3D(Basis.IDENTITY, centre), m)


## Cylindre d'axe Y local (r_bas, r_haut, hauteur h), centré en `xf`.
static func cylindre(parent: Node3D, r_bas: float, r_haut: float, h: float, xf: Transform3D, m: String,
		seg: int = 16) -> MeshInstance3D:
	# la pièce a les dimensions de sa clé (au dixième de millimètre) : sinon elle gardait celles du premier demandeur,
	# et la même barre sortait sous deux formes selon l'ordre de construction des lignes (rail du lanceur de
	# Grattalu, écart d'empreinte une fois sur dix — 05/12/2026)
	r_bas = snappedf(r_bas, 0.0001)
	r_haut = snappedf(r_haut, 0.0001)
	h = snappedf(h, 0.0001)
	var cle: String = "C%.4f|%.4f|%.4f|%d|%s" % [r_bas, r_haut, h, seg, m]
	verrou.lock()
	var c: ArrayMesh = _primitives.get(cle)
	verrou.unlock()
	if c == null:
		c = MeshMerge.maillage_retenu(MeshMerge.arrays_cylindre(r_bas, r_haut, h, seg), mat(m))
		_retenir_primitive(cle, c)
	return _mi(parent, c, xf, m)


## Roue de demi-tour ajourée (photos d'une poulie de retour de télésiège, 22/12/2026) : disque épais de rayon r_ext
## et de hauteur h, axe Y, percé de dix fenêtres identiques en trapèze aux angles arrondis, entre dix rayons
## égaux à bords parallèles. Les parois des fenêtres et le chant font partie de la pièce.
const N_RAYONS_ROUE: int = 10       # compté sur la photo (22/12/2026)


static func roue_ajouree(parent: Node3D, r_ext: float, h: float, xf: Transform3D, m: String) -> MeshInstance3D:
	r_ext = snappedf(r_ext, 0.001)
	h = snappedf(h, 0.001)
	var cle: String = "RA%.3f|%.3f|%s" % [r_ext, h, m]
	verrou.lock()
	var c: ArrayMesh = _primitives.get(cle)
	verrou.unlock()
	if c == null:
		c = _maillage_roue_ajouree(r_ext, h)
		if c.get_surface_count() > 0:
			c.surface_set_material(0, mat(m))
		_retenir_primitive(cle, c)
	return _mi(parent, c, xf, m)


## Fenêtres de la roue ajourée (plan de la roue, centre à l'origine) : dix fenêtres identiques, une tous les 36°,
## entre dix rayons de même largeur à bords parallèles (ESTIMÉ sur photo : proportions rapportées au rayon).
static func fenetres_roue_ajouree(r_ext: float) -> Array:
	var out: Array = []
	var r_in: float = r_ext * 0.30
	var r_out: float = r_ext * 0.80
	var conge: float = r_ext * 0.022
	for k in range(N_RAYONS_ROUE):
		var w0: float = r_ext * 0.066
		var w1: float = w0
		var t0: float = TAU * k / float(N_RAYONS_ROUE)
		var t1: float = TAU * (k + 1) / float(N_RAYONS_ROUE)
		var pts: PackedVector2Array = PackedVector2Array()
		for i in range(7):            # bord extérieur, de t0 vers t1
			var a: float = lerpf(t0 + asin(w0 / r_out), t1 - asin(w1 / r_out), i / 6.0)
			pts.append(Vector2(cos(a), sin(a)) * r_out)
		for i in range(3):            # bord intérieur, retour
			var a2: float = lerpf(t1 - asin(w1 / r_in), t0 + asin(w0 / r_in), i / 2.0)
			pts.append(Vector2(cos(a2), sin(a2)) * r_in)
		# angles arrondis : on rentre du congé, puis on ressort en arrondi
		var arrondi: PackedVector2Array = pts
		var dedans: Array = Geometry2D.offset_polygon(pts, -conge)
		if dedans.size() == 1:
			var dehors: Array = Geometry2D.offset_polygon(dedans[0], conge, Geometry2D.JOIN_ROUND)
			if dehors.size() == 1:
				arrondi = dehors[0]
		out.append(arrondi)
	return out


static func _maillage_roue_ajouree(r_ext: float, h: float) -> ArrayMesh:
	var fen: Array = fenetres_roue_ajouree(r_ext)
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var y: float = h * 0.5
	# triangle orienté pour que sa face avant regarde vers n (Godot : faces avant dans le sens horaire)
	var tri = func(a: Vector3, b: Vector3, c: Vector3, n: Vector3) -> void:
		if (c - a).cross(b - a).dot(n) < 0.0:
			var t: Vector3 = b
			b = c
			c = t
		for p in [a, b, c]:
			st.set_normal(n)
			st.add_vertex(p)
	# flasques : une part de 36° autour de chaque rayon, entre les axes de deux fenêtres, moins ces deux fenêtres
	# (aucune part n'a de trou : chaque fenêtre mord son bord)
	var pas: int = 6
	var bord: PackedVector2Array = PackedVector2Array()
	for k in range(N_RAYONS_ROUE):
		var part: PackedVector2Array = PackedVector2Array([Vector2.ZERO])
		for i in range(pas + 1):
			var a: float = TAU * (k - 0.5 + float(i) / pas) / float(N_RAYONS_ROUE)
			part.append(Vector2(cos(a), sin(a)) * r_ext)
			if i < pas:
				bord.append(Vector2(cos(a), sin(a)) * r_ext)
		var restes: Array = [part]
		for f in [fen[(k + N_RAYONS_ROUE - 1) % N_RAYONS_ROUE], fen[k]]:
			var suite: Array = []
			for q in restes:
				for r in Geometry2D.clip_polygons(q, f):
					if not Geometry2D.is_polygon_clockwise(r):
						suite.append(r)
			restes = suite
		for q in restes:
			var poly: PackedVector2Array = q
			var idx: PackedInt32Array = Geometry2D.triangulate_polygon(poly)
			for i in range(0, idx.size() - 2, 3):
				for sy in [1.0, -1.0]:
					tri.call(Vector3(poly[idx[i]].x, sy * y, poly[idx[i]].y), Vector3(poly[idx[i + 1]].x, sy * y, poly[idx[i + 1]].y),
						Vector3(poly[idx[i + 2]].x, sy * y, poly[idx[i + 2]].y), Vector3(0, sy, 0))
	# parois : chant extérieur (vers le dehors) et tour de chaque fenêtre (vers son centre)
	var contours: Array = [[bord, false]]
	for f in fen:
		contours.append([f, true])
	for ct in contours:
		var poly2: PackedVector2Array = ct[0]
		var centre: Vector2 = Vector2.ZERO
		for p in poly2:
			centre += p / float(poly2.size())
		for i in range(poly2.size()):
			var p0: Vector2 = poly2[i]
			var p1: Vector2 = poly2[(i + 1) % poly2.size()]
			if p0.distance_to(p1) < 0.0005:
				continue
			var n2: Vector2 = (p1 - p0).orthogonal().normalized()
			var vers_centre: bool = n2.dot(centre - (p0 + p1) * 0.5) > 0.0
			if vers_centre != bool(ct[1]):
				n2 = -n2
			var n3: Vector3 = Vector3(n2.x, 0, n2.y)
			var a3: Vector3 = Vector3(p0.x, -y, p0.y)
			var b3: Vector3 = Vector3(p1.x, -y, p1.y)
			var c3: Vector3 = Vector3(p1.x, y, p1.y)
			var d3: Vector3 = Vector3(p0.x, y, p0.y)
			tri.call(a3, b3, c3, n3)
			tri.call(a3, c3, d3, n3)
	return MeshMerge.valider(st)


## Barre cylindrique de a à b (repère du parent).
static func barre(parent: Node3D, a: Vector3, b: Vector3, r: float, m: String, seg: int = 8) -> MeshInstance3D:
	var l: float = a.distance_to(b)
	if l < 0.001:
		return null
	var y: Vector3 = (b - a) / l
	var x: Vector3 = y.cross(Vector3.FORWARD if absf(y.z) < 0.9 else Vector3.RIGHT).normalized()
	var z: Vector3 = x.cross(y)
	return cylindre(parent, r, r, l, Transform3D(Basis(x, y, z), (a + b) * 0.5), m, seg)


## Barre de section rectangulaire (largeur w, épaisseur e) de a à b ; `haut`
## oriente l'épaisseur.
static func poutre(parent: Node3D, a: Vector3, b: Vector3, w: float, e: float, m: String,
		haut: Vector3 = Vector3.UP) -> MeshInstance3D:
	var l: float = a.distance_to(b)
	if l < 0.001:
		return null
	var z: Vector3 = (b - a) / l
	var x: Vector3 = haut.cross(z)
	if x.length() < 0.01:
		x = Vector3.RIGHT.cross(z)
	x = x.normalized()
	var y: Vector3 = z.cross(x)
	return boite(parent, Vector3(w, e, l), Transform3D(Basis(x, y, z), (a + b) * 0.5), m)


## Tube cintré : section circulaire de rayon r balayée le long de `pts`.
## `matiere` : matériau imposé (câble à torons) ; le tube reçoit alors les
## UV du shader des câbles du funiculaire : UV.x = tour autour du câble,
## UV.y = 2 × abscisse (m).
static func tube(parent: Node3D, pts: PackedVector3Array, r: float, m: String, seg: int = 10,
		matiere: Material = null) -> MeshInstance3D:
	if pts.size() < 2:
		return null
	return tube_de_tableaux(parent, tube_tableaux(pts, r, seg), m, matiere)


## Le tube posé, de ses tableaux (tube_tableaux, ou ses plages mises bout à bout).
static func tube_de_tableaux(parent: Node3D, a: Array, m: String, matiere: Material = null) -> MeshInstance3D:
	var mesh: ArrayMesh = ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	MeshMerge.retenir(mesh, 0, a)
	mesh.surface_set_material(0, matiere if matiere != null else mat(m))
	return _mi(parent, mesh, Transform3D.IDENTITY, m)


## Tableaux du tube (sommets, normales, UV ; triangles non indexés), écrits
## directement — par SurfaceTool, sommet par sommet, le câble de l'Olympique
## figeait l'image 70 ms (banc du 27/10/2026). Mêmes sommets, même ordre.
static func tube_tableaux(pts: PackedVector3Array, r: float, seg: int) -> Array:
	return tube_tableaux_plage(pts, r, seg, 0, pts.size() - 1, [Vector3.ZERO, 0.0])


## Module C++ (OutilsMaillage.tube_plage, mêmes sommets) ; sans lui (PWA) ou `tube_cpp_desactive`, le GDScript ci-dessous.
static var tube_cpp_desactive: bool = false
static var _om_tube: Object = null
static var _om_tube_cherche: bool = false


static func _outils_tube() -> Object:
	if tube_cpp_desactive:
		return null
	if not _om_tube_cherche:
		verrou.lock()          # (premier appel possible sur le fil de construction)
		if not _om_tube_cherche:
			if ClassDB.class_exists("OutilsMaillage") and ClassDB.class_has_method("OutilsMaillage", "tube_plage"):
				_om_tube = ClassDB.instantiate("OutilsMaillage")
			_om_tube_cherche = true
		verrou.unlock()
	return _om_tube


## Tranches du tube sur les segments [i0, i1[ (les sommets des points i0 à i1) : `etat` = [x du repère au point
## précédent, abscisse au point i0], mis à jour pour la plage suivante. Mis bout à bout dans l'ordre, les
## tableaux sont ceux du tube entier (même calcul, mêmes sommets) : le câble d'une ligne se fait ainsi en
## plusieurs tranches (18 ms d'un bloc à Solaise, relevé du 07/11/2026).
static func tube_tableaux_plage(pts: PackedVector3Array, r: float, seg: int, i0: int, i1: int, etat: Array) -> Array:
	var om: Object = _outils_tube()
	if om != null:
		var c: Array = om.tube_plage(pts, r, seg, i0, i1, etat[0], etat[1])
		etat[0] = c[3]
		etat[1] = c[4]
		var ac: Array = []
		ac.resize(Mesh.ARRAY_MAX)
		ac[Mesh.ARRAY_VERTEX] = c[0]
		ac[Mesh.ARRAY_NORMAL] = c[1]
		ac[Mesh.ARRAY_TEX_UV] = c[2]
		return ac
	var n: int = pts.size()
	var na: int = seg + 1
	var m: int = i1 - i0 + 1
	var ap: PackedVector3Array = PackedVector3Array()
	var an: PackedVector3Array = PackedVector3Array()
	ap.resize(m * na)
	an.resize(m * na)
	var prec_x: Vector3 = etat[0]
	var x_suite: Vector3 = prec_x
	for i in range(i0, i1 + 1):
		var t: Vector3
		if i == 0:
			t = pts[1] - pts[0]
		elif i == n - 1:
			t = pts[n - 1] - pts[n - 2]
		else:
			t = pts[i + 1] - pts[i - 1]
		t = t.normalized()
		var x: Vector3
		if i == 0:
			x = t.cross(Vector3.UP if absf(t.y) < 0.95 else Vector3.RIGHT).normalized()
		else:
			x = (prec_x - t * prec_x.dot(t)).normalized()     # transport parallèle
		prec_x = x
		if i == i1 - 1:
			x_suite = x
		var y: Vector3 = t.cross(x)
		for k in range(na):
			var ang: float = TAU * float(k) / seg
			var nrm: Vector3 = x * cos(ang) + y * sin(ang)
			ap[(i - i0) * na + k] = pts[i] + nrm * r
			an[(i - i0) * na + k] = nrm
	var nv: int = (m - 1) * seg * 6
	var vs: PackedVector3Array = PackedVector3Array()
	var ns: PackedVector3Array = PackedVector3Array()
	var uvs: PackedVector2Array = PackedVector2Array()
	vs.resize(nv)
	ns.resize(nv)
	uvs.resize(nv)
	var w: int = 0
	var absc: float = etat[1]
	for i in range(m - 1):
		var v0: float = absc * 2.0
		absc += pts[i0 + i].distance_to(pts[i0 + i + 1])
		var v1: float = absc * 2.0
		for k in range(seg):
			# (p00, v0) (p10, v1) (p11, v1) (p00, v0) (p11, v1) (p01, v0)
			var i00: int = i * na + k
			var i10: int = i00 + na
			var u0: float = float(k) / seg
			var u1: float = float(k + 1) / seg
			var p00: Vector3 = ap[i00]
			var p11: Vector3 = ap[i10 + 1]
			var n00: Vector3 = an[i00]
			var n11: Vector3 = an[i10 + 1]
			vs[w] = p00
			ns[w] = n00
			uvs[w] = Vector2(u0, v0)
			vs[w + 1] = ap[i10]
			ns[w + 1] = an[i10]
			uvs[w + 1] = Vector2(u0, v1)
			vs[w + 2] = p11
			ns[w + 2] = n11
			uvs[w + 2] = Vector2(u1, v1)
			vs[w + 3] = p00
			ns[w + 3] = n00
			uvs[w + 3] = Vector2(u0, v0)
			vs[w + 4] = p11
			ns[w + 4] = n11
			uvs[w + 4] = Vector2(u1, v1)
			vs[w + 5] = ap[i00 + 1]
			ns[w + 5] = an[i00 + 1]
			uvs[w + 5] = Vector2(u1, v0)
			w += 6
	etat[0] = x_suite
	etat[1] = absc
	var a: Array = []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = vs
	a[Mesh.ARRAY_NORMAL] = ns
	a[Mesh.ARRAY_TEX_UV] = uvs
	return a


## UV2 d'accrochage des sommets du tube de la plage [i0, i1] (même ordre que tube_tableaux_plage) : (pente dy/dd,
## demi-pas) de l'anneau de chaque sommet, d = −z. Le shader du câble glisse l'anneau le plus proche d'un véhicule
## jusque sous lui (retour d'utilisateur du 24/11/2026 : « une onde qui se propage sur le câble » — la cassure, entre
## deux anneaux tous les 3 m, sautait d'un anneau à l'autre au passage de chaque véhicule).
static func uv2_accrochage(pts: PackedVector3Array, seg: int, i0: int, i1: int) -> PackedVector2Array:
	var n: int = pts.size()
	var par_anneau: PackedVector2Array = PackedVector2Array()
	par_anneau.resize(i1 - i0 + 1)
	for i in range(i0, i1 + 1):
		var ip: int = maxi(i - 1, 0)
		var isu: int = mini(i + 1, n - 1)
		var dzp: float = absf(pts[i].z - pts[ip].z) if ip != i else INF
		var dzs: float = absf(pts[isu].z - pts[i].z) if isu != i else INF
		var dz: float = pts[ip].z - pts[isu].z
		var h: float = 0.5 * minf(dzp, dzs)
		# (anneaux de la ligne seulement : en gare, sur la poulie, le câble ne va pas tout droit selon −z)
		if absf(dz) < 0.05 or not is_finite(h) or absf(pts[isu].x - pts[ip].x) > 0.2 * absf(dz):
			par_anneau[i - i0] = Vector2.ZERO
		else:
			par_anneau[i - i0] = Vector2((pts[isu].y - pts[ip].y) / dz, h)
	var nv: int = (i1 - i0) * seg * 6
	var o: PackedVector2Array = PackedVector2Array()
	o.resize(nv)
	var dec: PackedInt32Array = PackedInt32Array([0, 1, 1, 0, 1, 0])
	for w in range(nv):
		@warning_ignore("integer_division")
		o[w] = par_anneau[w / 6 / seg + dec[w % 6]]
	return o


## Câble tracteur : le shader à torons du câble du funiculaire (Fatzer 52 mm,
## 6 torons, pas 0,45 m), pas mis à l'échelle du diamètre (mm) ; sa phase
## (`cable_phase`, m) fait défiler les torons à la vitesse du câble (retour
## d'utilisateur, 23/10/2026 : « le câble tracteur est le même que celui du funi »).
static func materiau_cable_tracteur(diametre_mm: float) -> ShaderMaterial:
	return FilPrincipal.demander(_materiau_cable_neuf.bind(diametre_mm))


static func _materiau_cable_neuf(diametre_mm: float) -> ShaderMaterial:
	var m: ShaderMaterial = ShaderMaterial.new()
	m.shader = load("res://scripts/cable_shader.gdshader")
	m.set_shader_parameter("cut_below_s", -1.0)
	m.set_shader_parameter("cable_phase", 0.0)
	m.set_shader_parameter("strand_pitch", 0.45 * diametre_mm / 52.0)
	return m


## Arc de cercle (pour tube) : centre c, dans le plan (u, v), de a0 à a1.
static func arc(c: Vector3, u: Vector3, v: Vector3, r: float, a0: float, a1: float, n: int = 10) -> PackedVector3Array:
	var out: PackedVector3Array = PackedVector3Array()
	for i in range(n + 1):
		var a: float = lerpf(a0, a1, float(i) / n)
		out.append(c + (u * cos(a) + v * sin(a)) * r)
	return out


## Câble tendu sur une suite de poulies de même plan (u, v) : [[a, b, rayon, sens, x], …], (a, b) le centre dans ce plan,
## sens +1 de u vers v, −1 l'inverse, rayon 0 pour un point de passage, x le décalage le long de `w` (gorge). Entre deux
## poulies le câble suit leur tangente commune et ne touche chacune que d'un point de tangence à l'autre (les angles
## d'enroulement écrits à la main le laissaient collé trop loin — retour d'utilisateur du 01/01/2027).
static func chemin_poulies(o: Vector3, u: Vector3, v: Vector3, w: Vector3, etapes: Array) -> PackedVector3Array:
	var out: PackedVector3Array = PackedVector3Array()
	var arrivee: float = 0.0
	for i in range(etapes.size()):
		var e: Array = etapes[i]
		var c: Vector2 = Vector2(e[0], e[1])
		var r: float = e[2]
		var sens: float = e[3]
		var depart: float = arrivee
		if i + 1 < etapes.size():
			var f: Array = etapes[i + 1]
			var d: Vector2 = Vector2(f[0], f[1]) - c
			var phi: float = d.angle() + asin(clampf((sens * r - float(f[3]) * float(f[2])) / maxf(d.length(), 0.001), -1.0, 1.0))
			# (point de contact : le rayon perpendiculaire à la marche, du côté opposé au sens de rotation)
			depart = phi - PI * 0.5 * sens
			if r > 0.0:
				var a0: float = arrivee if i > 0 else depart
				var tour: float = fposmod((depart - a0) * sens, TAU)
				var n: int = maxi(1, int(ceil(tour / 0.08)))
				for k in range(n + 1):
					var a: float = a0 + sens * tour * float(k) / float(n)
					out.append(o + u * (c.x + cos(a) * r) + v * (c.y + sin(a) * r) + w * float(e[4]))
			arrivee = phi - PI * 0.5 * float(f[3])
		elif r > 0.0:
			out.append(o + u * (c.x + cos(arrivee) * r) + v * (c.y + sin(arrivee) * r) + w * float(e[4]))
		if r <= 0.0:
			out.append(o + u * c.x + v * c.y + w * float(e[4]))
	return out


## Galet de balancier (garniture caoutchouc sur jante acier) d'axe X local,
## rayon extérieur `r`, largeur `l`, centré en `c`.
static var _galet_mesh: ArrayMesh = null


## Galet : EXACTEMENT celui du funiculaire (RollerMesh : joues évasées en
## alliage, bande de roulement caoutchouc au fond de la gorge, moyeu à bras),
## mis à l'échelle en gardant ses proportions (retour d'utilisateur, 22/10/2026) —
## `r` est le rayon au fond de la gorge, là où appuie le câble, comme
## RollerMesh.R_BANDE ; l'axe du câble est donc à r + rayon du câble de l'axe
## du galet. Axe du galet selon X local, centre en `c`.
## `ligne` : galet à bandage noir et jante zinguée des pylônes modèle 2026 (RollerMesh.build_galet_ligne),
## même rayon de contact.
static var _galet_ligne_mesh: ArrayMesh = null


static func galet(parent: Node3D, c: Vector3, r: float = 0.21, _l: float = 0.0, _moyeu: String = "",
		_garniture: String = "", ligne: bool = false) -> void:
	verrou.lock()
	var gm: ArrayMesh = _galet_ligne_mesh if ligne else _galet_mesh
	verrou.unlock()
	if gm == null:
		# (verrou rendu : le galet demande ses matières au fil principal, qui peut attendre ce verrou — le jeu restait
		# figé pour de bon au chargement, 28/12/2026 ; voir FilPrincipal)
		var neuf: ArrayMesh = RollerMesh.build_galet_ligne(false) if ligne else RollerMesh.build_galet(false)
		verrou.lock()
		if ligne:
			_galet_ligne_mesh = neuf if _galet_ligne_mesh == null else _galet_ligne_mesh
			gm = _galet_ligne_mesh
		else:
			_galet_mesh = neuf if _galet_mesh == null else _galet_mesh
			gm = _galet_mesh
		verrou.unlock()
	var k: float = r / RollerMesh.R_BANDE
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.mesh = gm
	mi.name = "Galet"
	# axe Y du maillage → X local, mise à l'échelle uniforme
	mi.transform = Transform3D(Basis(Vector3.FORWARD, PI * 0.5).scaled(Vector3(k, k, k)), c)
	parent.add_child(mi)


## Coussin : boîte aux arêtes arrondies (rayon r), taille `taille`, centrée
## en `xf`. Maillage partagé par (taille, r) ; un pas d'arrondi par arête
## (normales lissées) pour rester léger : des dizaines de sièges à l'écran.
static var _coussins: Dictionary = {}


static func coussin(parent: Node3D, taille: Vector3, xf: Transform3D, m: String, r: float = 0.04) -> MeshInstance3D:
	taille = taille.snappedf(0.001)       # (la pièce a les dimensions de sa clé : voir cylindre)
	r = snappedf(r, 0.001)
	var cle: String = "%.3f|%.3f|%.3f|%.3f" % [taille.x, taille.y, taille.z, r]
	verrou.lock()
	if not _coussins.has(cle):
		_coussins[cle] = _maillage_coussin(taille * 0.5, minf(r, minf(taille.x, minf(taille.y, taille.z)) * 0.5 - 0.001))
	var mesh: ArrayMesh = _coussins[cle]
	verrou.unlock()
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat(m)
	mi.name = m
	mi.transform = xf
	parent.add_child(mi)
	return mi


static func _maillage_coussin(h: Vector3, r: float) -> ArrayMesh:
	# abscisses d'une face : bord, un pas sur l'arrondi, intérieur, symétrique
	var axe = func(hh: float) -> Array:
		var out: Array = [-hh, -hh + r * (1.0 - cos(PI / 4.0)), -hh + r]
		var o2: Array = out.duplicate()
		o2.reverse()
		for v in o2:
			out.append(-float(v))
		return out
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var inner: Vector3 = h - Vector3(r, r, r)
	# six faces : (axe normal, signe)
	for f in [[0, 1.0], [0, -1.0], [1, 1.0], [1, -1.0], [2, 1.0], [2, -1.0]]:
		var n: int = f[0]
		var sg: float = f[1]
		var u_ax: int = (n + 1) % 3
		var v_ax: int = (n + 2) % 3
		var us: Array = axe.call(h[u_ax])
		var vs: Array = axe.call(h[v_ax])
		var grille: Array = []
		for u in us:
			var ligne: Array = []
			for v in vs:
				var q: Vector3 = Vector3.ZERO
				q[n] = sg * h[n]
				q[u_ax] = u
				q[v_ax] = v
				var c: Vector3 = q.clamp(-inner, inner)
				var d: Vector3 = (q - c).normalized()
				ligne.append([c + d * r, d])
			grille.append(ligne)
		for i in range(us.size() - 1):
			for j in range(vs.size() - 1):
				var quad: Array = [grille[i][j], grille[i + 1][j], grille[i + 1][j + 1], grille[i][j + 1]]
				var tri: Array = [quad[0], quad[1], quad[2], quad[0], quad[2], quad[3]]
				if sg > 0.0:          # Godot : faces avant dans le sens horaire
					tri = [quad[0], quad[2], quad[1], quad[0], quad[3], quad[2]]
				for p in tri:
					st.set_normal(p[1])
					st.add_vertex(p[0])
	return MeshMerge.valider(st)


## Caisson lisse : section rectangulaire balayée le long de `pts` (dans un
## plan vertical) ; largeur (dans le plan de la courbe) de l0 à l1,
## épaisseur e hors du plan (selon `hors`). Pour les suspentes en caisson.
static func caisson(parent: Node3D, pts: PackedVector3Array, l0: float, l1: float, e: float, m: String,
		hors: Vector3 = Vector3.FORWARD) -> MeshInstance3D:
	var n: int = pts.size()
	if n < 2:
		return null
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(-1)
	var anneaux: Array = []
	for i in range(n):
		var t: Vector3 = (pts[mini(i + 1, n - 1)] - pts[maxi(i - 1, 0)]).normalized()
		var lat: Vector3 = hors.cross(t).normalized()          # dans le plan de la courbe
		var w: float = lerpf(l0, l1, float(i) / (n - 1)) * 0.5
		var c: Vector3 = pts[i]
		anneaux.append([c + lat * w + hors * e * 0.5, c - lat * w + hors * e * 0.5,
			c - lat * w - hors * e * 0.5, c + lat * w - hors * e * 0.5])
	for i in range(n - 1):
		for k in range(4):
			var a0: Vector3 = anneaux[i][k]
			var a1: Vector3 = anneaux[i][(k + 1) % 4]
			var b0: Vector3 = anneaux[i + 1][k]
			var b1: Vector3 = anneaux[i + 1][(k + 1) % 4]
			var nrm: Vector3 = (b0 - a0).cross(a1 - a0).normalized()
			var ordre: Array = [a0, b0, b1, a0, b1, a1]
			if nrm.dot((a0 + a1) * 0.5 - pts[i]) < 0.0:
				nrm = -nrm
				ordre = [a0, b1, b0, a0, a1, b1]
			# Godot : face avant dans le sens horaire vue de la normale
			if (ordre[1] - ordre[0]).cross(ordre[2] - ordre[0]).dot(nrm) > 0.0:
				ordre = [ordre[0], ordre[2], ordre[1], ordre[3], ordre[5], ordre[4]]
			for v in ordre:
				st.set_normal(nrm)
				st.add_vertex(v)
	# bouts
	for bout in [0, n - 1]:
		var r: Array = anneaux[bout]
		var nb: Vector3 = (pts[bout] - pts[1 if bout == 0 else n - 2]).normalized()
		for v in [r[0], r[1], r[2], r[0], r[2], r[3]]:
			st.set_normal(nb)
			st.add_vertex(v)
	var mesh: ArrayMesh = MeshMerge.valider(st)
	var mt: StandardMaterial3D = FilPrincipal.copie(mat(m), {"cull_mode": BaseMaterial3D.CULL_DISABLED})
	mesh.surface_set_material(0, mt)
	return _mi(parent, mesh, Transform3D.IDENTITY, m)


## Demi-cône ouvert par-dessous (gouttière évasée) d'axe a → b, rayon r0
## en a et r1 en b ; seule la moitié haute (+Y) est tracée, double face.
static func demi_cone(parent: Node3D, a: Vector3, b: Vector3, r0: float, r1: float, m: String, seg: int = 10) -> MeshInstance3D:
	var ax: Vector3 = (b - a).normalized()
	var x: Vector3 = Vector3.UP.cross(ax).normalized()
	if x.length() < 0.01:
		x = Vector3.RIGHT
	var y: Vector3 = ax.cross(x).normalized()
	if y.y < 0.0:
		y = -y
		x = -x
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for k in range(seg):
		var t0: float = PI * float(k) / seg
		var t1: float = PI * float(k + 1) / seg
		var d0: Vector3 = x * cos(t0) + y * sin(t0)
		var d1: Vector3 = x * cos(t1) + y * sin(t1)
		for q in [[a + d0 * r0, d0], [b + d0 * r1, d0], [b + d1 * r1, d1], [a + d0 * r0, d0], [b + d1 * r1, d1], [a + d1 * r0, d1]]:
			st.set_normal(q[1])
			st.add_vertex(q[0])
	var mesh: ArrayMesh = MeshMerge.valider(st)
	var mt: StandardMaterial3D = FilPrincipal.copie(mat(m), {"cull_mode": BaseMaterial3D.CULL_DISABLED})
	mesh.surface_set_material(0, mt)
	return _mi(parent, mesh, Transform3D.IDENTITY, m)


## Ressort hélicoïdal d'axe `axe` (unitaire), de longueur `l`.
static func ressort(parent: Node3D, base: Vector3, axe: Vector3, l: float, r: float, rf: float, spires: int, m: String) -> void:
	var x: Vector3 = axe.cross(Vector3.UP if absf(axe.y) < 0.9 else Vector3.RIGHT).normalized()
	var y: Vector3 = axe.cross(x)
	var pts: PackedVector3Array = PackedVector3Array()
	var n: int = spires * 12
	for i in range(n + 1):
		var t: float = float(i) / n
		var a: float = TAU * spires * t
		pts.append(base + axe * (l * t) + (x * cos(a) + y * sin(a)) * r)
	tube(parent, pts, rf, m, 6)
