class_name DonneesStation
## Données propres à la station que le moteur lisait dans son code : exceptions par appareil (têtes de pylônes
## imposées, teintes, compositions de balanciers…) et entre appareils (jumelages, replats de gares voisines…).
## Elles vivent dans data/station/domaine.json — plus tard dans le paquet signé de la station — et le moteur n'en
## connaît que la FORME : chaque table est lue contre son schéma, valeur par valeur, et refusée en entier au moindre
## écart (type, longueur, clé). Une table absente ou refusée est vide : le moteur tourne alors sans exception.
##
## Schémas : "s" texte, "f" décimal, "i" entier, "b" booléen ; ["l", T] liste ; ["d", K, T] dictionnaire à clés
## K (s, i ou b) ; ["t", T1, T2…] suite de longueur fixe ; ["r", {champ: T}] fiche à champs fixes, ["rf", …] à champs
## facultatifs ; ["o", A, B] l'un
## ou l'autre.

const FICHIER: String = "res://data/station/domaine.json"
const TAILLE_MAX: int = 4 * 1024 * 1024
const PROFONDEUR_MAX: int = 8

const _CLES: Array = ["l", "s"]
const _GALETS: Array = ["l", ["t", "i", "s"]]
const _PAR_PYLONE_F: Array = ["d", "s", ["d", "i", "f"]]
const SCHEMAS: Dictionary = {
	"TSF_DEBUTANTS": _CLES, "BRINS_ECHANGES": _CLES, "RETOUR_DROIT": _CLES, "DEUX_SENS": _CLES,
	"LIGNES_A108": _CLES, "NUMEROS_MELANGES": _CLES, "DEBLAI_NON": _CLES, "DEBLAI_NON_AMONT": _CLES, "GARES_ACCROCHEES": _CLES,
	"LIGNES_LSP": _CLES,
	"JUMELAGES": ["l", _CLES], "CROISEMENTS": ["l", _CLES], "CROISEMENTS_CANDIDATS": ["l", _CLES],
	"AVANCES_AVAL": ["d", "s", "f"], "RECULS_AMONT": ["d", "s", "f"],
	"COMPOS_IMPOSEES": ["d", "s", ["d", "i", ["o", _GALETS, ["d", "s", _GALETS]]]],
	"BATTERIES_MIXTES": ["d", "s", ["d", "i", _GALETS]],
	"BRINS_EGAUX": ["d", "s", ["l", "i"]], "RETOUR_SANS": ["d", "s", ["l", "i"]],
	"PYLONES_AJOUTES": ["d", "s", ["l", ["r", {"f": "f", "retour": "b"}]]],
	"HAUTEURS_MIN": _PAR_PYLONE_F, "TETES_IMPOSEES": _PAR_PYLONE_F,
	"HAUTEURS_CROISEMENT": ["d", "s", ["d", "i", ["t", "f", "f"]]],
	"DIAMETRES_POULIES": ["d", "s", ["t", "f", "f"]],
	"SOCLES_GARES": ["d", "s", ["d", "b", ["t", "s", "f"]]],
	"TEINTES_CABINES": ["d", "s", "s"],
	"REPLATS": ["l", ["t", ["l", ["t", "s", "b", "f"]], "f", "f", "f"]],
	"PALIERS": ["l", ["t", ["l", ["t", "s", "b", "f", "b"]], "f", "f", "f"]],
	"COULOIRS_CABLE": ["l", ["t", "s", "b", "f", "f", "f"]],
	"ARASEMENTS": ["l", ["t", "s", "f", "f", "f", "f"]],
	"PLAFONDS_25": ["l", ["t", "s", "f", "f", "f", "f"]],
	# terrassement des gares sur un versant (Relief._creuser_gare) : quai au relief d'origine au nez
	"TERRASSEMENT_GARES": ["rf", {"quai_au_releve": "b"}],
	# lieu : origine du repère du jeu (latitude, longitude), point et altitude du bulletin météo
	"RELIEF": ["r", {"nx": "i", "nz": "i", "x_ouest": "f", "x_est": "f", "z_nord": "f", "z_sud": "f", "h_base": "f", "h_echelle": "f"}],
	# altitudes (m) entre lesquelles la neige s'installe en hiver ; sans la table : 1 750 à 1 950 m
	"ENNEIGEMENT": ["rf", {"bas": "f", "haut": "f"}],
	"RELIEF_LOINTAIN": ["r", {"n": "i", "x_ouest": "f", "z_nord": "f", "pas": "f", "h_echelle": "f"}],
	# couronne grossière d'un anneau lointain à deux mailles (ReliefBuilder._couronne_lancer) : carré de n nœuds, hauteurs dans
	# relief_couronne.f32 ; nœuds [trou[0], trou[1]] en x et en z = carré de l'anneau fin (pas de couronne dessous) ;
	# uv : cadre de la couronne dans relief_couronne.jpg (u0, v0, u1, v1)
	"RELIEF_COURONNE": ["r", {"n": "i", "x_ouest": "f", "z_nord": "f", "pas": "f", "trou": ["t", "i", "i"],
		"uv": ["t", "f", "f", "f", "f"]}],
	"TUNNEL_PISTE": ["rf", {"a_lat": "f", "a_lon": "f", "b_lat": "f", "b_lon": "f", "ligne": "s", "devant": "f", "cote": "f"}],
	"FUNICULAIRE": ["rf", {"modele": "s"}],
	"DEPART_SKIEUR": ["rf", {"lat": "f", "lon": "f", "cap": "f"}],
	"LIEUX_NOMMES": ["l", ["t", "s", "f", "f", "i"]],
	"LIEU": ["r", {"latitude": "f", "longitude": "f", "meteo_latitude": "f", "meteo_longitude": "f", "meteo_altitude": "f", "fuseau": "s"}],
	# appareils au sol : [nom, [lat, lon] du bas, [lat, lon] du haut]
	"FILS_NEIGE": ["l", ["t", "s", ["t", "f", "f"], ["t", "f", "f"]]],
	"TAPIS": ["l", ["t", "s", ["t", "f", "f"], ["t", "f", "f"]]],
	# rangement des véhicules à la fermeture (rangement_ligne.gd) : table à part et non champ de REGLAGES, qu'une version
	# d'avant refuserait en entier ; une table qu'elle ne connaît pas, elle l'ignore
	"RANGEMENT": ["d", "s", ["rf", {"type": "s", "ou": _CLES, "part": "s", "nombre": "i", "repartition": ["l", "i"], "contour": ["l", "i"]}]],
	# télécabines dont les portes n'ont pas de porte-skis (VehiculeRemontee.sans_porte_skis) : table à part, même raison
	"SANS_PORTE_SKIS": _CLES,
	# télécabines sans l'arche d'accueil à leurs entrées (LigneRemontee._arche_accueil) : table à part, même raison
	"SANS_ARCHE_ACCUEIL": _CLES,
	# gares enterrées et garages dessinés, par bout (gare_enterree.gd ; garage_remontee.gd) : table à part, comme RANGEMENT
	"GARAGES": ["d", "s", ["d", "s", ["rf", {"forme": "s", "terrain": ["l", ["t", "f", "f", "f", "f", "f", "f"]], "salle": ["t", "f", "f", "f", "f"],
		"garage": ["t", "f", "f", "f", "f"], "toit": "f", "rangees": "i", "nom": "s", "edicule": ["t", "f", "f", "f"], "vitre": "s", "mur": ["t", "f", "f", "f"], "sources": "s",
		"contour": ["l", ["t", "f", "f"]], "enterre": "b", "murs": "s", "bandeau": "s", "fenetres": "b"}]]],
	# réglages par appareil (LigneRemontee.reglage) : tous facultatifs, le moteur a la valeur de la famille
	"REGLAGES": ["d", "s", ["rf", {"roues_gare": ["l", "f"], "longueur_gare": "f", "quai_central": "b", "numeros_pylones": ["l", "i"], "gare_aval_funiculaire": "b", "tension_h": "f", "tension_cable": "f", "masse_vehicule": "f", "pylones_bas": "b", "raison_plafond": "s", "diametre_porteur": "f", "masse_porteur": "f", "porteurs": "i", "porteurs_ancres": "b", "tracteurs": "i", "cavaliers": "b", "chariot": "s", "pylones": "s", "gare_batie": "s", "style_gare": "s", "arrivee_pente": "s", "quai_ouvert_amont": "s", "quai_amont": "f", "quai_aval": "f", "gare_haute": "s", "pylones_batis": ["l", "i"], "pulse": ["rf", {"groupe": "i", "trains": "i", "ecart": "f", "arret": "f", "lent": "f", "acc": "f", "va_et_vient": "b", "lie": "b", "monocable": "b"}], "livree_b": "s", "fut_pylone": ["l", "f"], "tetes_pylones": ["l", "s"], "motrice_amont": "b", "entrainement": "s", "voie_porteurs": "f", "voie_aval": "f", "voie_amont": "f", "renvoi_tracteur_aval": "f", "renvoi_tracteur_amont": "f",
		"chalet_oppose": "s", "caisse": "s", "teintes_train": ["l", "s"], "teinte_dernier": "s", "marches": ["rf", {"vitesses": ["l", "f"], "secours": "f", "vent": ["l", "f"]}], "trainage": ["rf", {"convoyage": "f", "contour": "f", "bas_lanceur": "f", "aval": ["rf", {"montee": ["l", "f"], "descente": ["l", "f"], "massif": "s", "pupitre": ["l", "f"], "panneau": ["l", "s"], "barre": ["l", "f"], "poteaux": ["l", "f"], "galets": ["l", "f"]}], "amont": ["rf", {"montee": ["l", "f"], "descente": ["l", "f"], "massif": "s", "pupitre": ["l", "f"], "panneau": ["l", "s"], "barre": ["l", "f"], "poteaux": ["l", "f"], "galets": ["l", "f"]}]}],
		# (gares de téléphérique à beffroi de treillis : GareTreillis)
		"beffrois": ["rf", {"aval": ["rf", {"matiere": "s", "couronne": "f", "debord": "f", "jambes": "b", "nom": "b", "casque": ["rf", {"mur": "s", "sous_toit": "s", "rive": "s", "bardage": "b"}], "murs": ["l", ["rf", {"h": "f", "dx": "f", "m": "s", "cadre": "s", "pas": "f"}]], "toit": "s", "toit_matiere": "s", "sous_toit": "s"}],
			"amont": ["rf", {"matiere": "s", "couronne": "f", "debord": "f", "jambes": "b", "nom": "b", "casque": ["rf", {"mur": "s", "sous_toit": "s", "rive": "s", "bardage": "b"}], "murs": ["l", ["rf", {"h": "f", "dx": "f", "m": "s", "cadre": "s", "pas": "f"}]], "toit": "s", "toit_matiere": "s", "sous_toit": "s"}]}],
		# (gares de funitel : GareFunitel)
		"halles": ["rf", {"aval": ["rf", {"forme": "s", "murs": ["l", ["rf", {"h": "f", "dx": "f", "m": "s", "cadre": "s", "pas": "f", "zig": "b"}]], "avant": ["l", ["rf", {"h": "f", "dx": "f", "m": "s", "cadre": "s", "pas": "f", "zig": "b"}]], "salle": ["l", ["rf", {"h": "f", "dx": "f", "m": "s", "cadre": "s", "pas": "f", "zig": "b"}]],
			"toit": "s", "neige": "b", "debord": "f", "charpente": "s", "interieur": "s", "porte_cote": "b", "auvent": "b", "coque": "b", "verriere": "s", "verriere_ronde": "b", "auvent_m": "s", "sol": "s", "quai": "s", "sol_voie": "s", "dedans": "s", "flancs": "b", "vitres": "b", "galerie": ["rf", {"cotes": ["l", "f"], "ouvert": "f", "bandes": ["l", ["l", "f"]], "mur": "s", "bout": "s", "dessous": "s", "charpente": "s", "jambes": "s", "chevalets": ["l", ["l", "f"]], "etais": ["l", ["l", "f"]], "piles": ["l", ["l", "f"]]}], "pilotis": ["rf", {"m": "s", "piles": ["l", ["l", "f"]]}], "socle": ["rf", {"m": "s", "brut": "b", "rampe": ["l", "f"], "porche": ["l", "f"], "loge": ["l", "f"], "portes": ["l", ["l", "f"]]}], "pied": "s", "renvoi": "s", "sol_fosse": "s", "guide": "s", "rails": "s", "loge_m": "s", "forme_toit": "s", "faite": "f", "fleche": "f", "salle_haut": "f",
			"details": ["l", ["rf", {"forme": "s", "mur": "s", "u": "f", "y": "f", "l": "f", "h": "f", "m": "s"}]],
			"devant": ["rf", {"forme": "s", "l": "f", "jambes": "b", "m": "s", "poteaux": "s"}],
			"ailes": ["l", ["rf", {"x": "f", "z": "f", "l": "f", "p": "f", "h": "f", "angle": "f", "y": "f", "faite": "f", "fleche": "f", "debord": "f", "toit": "s", "forme_toit": "s", "neige": "b", "ouverte": "b", "garage": ["rf", {"y": "f", "voies": "i", "cabines": "i", "plein": ["l", "f"], "plein_m": "s"}],
				"murs": ["l", ["rf", {"h": "f", "dx": "f", "m": "s", "cadre": "s", "pas": "f", "zig": "b"}]]}]], "nom": ["l", "f"], "nom_y": "f", "nom_px": "f"}],
			"amont": ["rf", {"forme": "s", "murs": ["l", ["rf", {"h": "f", "dx": "f", "m": "s", "cadre": "s", "pas": "f", "zig": "b"}]], "avant": ["l", ["rf", {"h": "f", "dx": "f", "m": "s", "cadre": "s", "pas": "f", "zig": "b"}]], "salle": ["l", ["rf", {"h": "f", "dx": "f", "m": "s", "cadre": "s", "pas": "f", "zig": "b"}]],
			"toit": "s", "neige": "b", "debord": "f", "charpente": "s", "interieur": "s", "porte_cote": "b", "auvent": "b", "coque": "b", "verriere": "s", "verriere_ronde": "b", "auvent_m": "s", "sol": "s", "quai": "s", "sol_voie": "s", "dedans": "s", "flancs": "b", "vitres": "b", "galerie": ["rf", {"cotes": ["l", "f"], "ouvert": "f", "bandes": ["l", ["l", "f"]], "mur": "s", "bout": "s", "dessous": "s", "charpente": "s", "jambes": "s", "chevalets": ["l", ["l", "f"]], "etais": ["l", ["l", "f"]], "piles": ["l", ["l", "f"]]}], "pilotis": ["rf", {"m": "s", "piles": ["l", ["l", "f"]]}], "socle": ["rf", {"m": "s", "brut": "b", "rampe": ["l", "f"], "porche": ["l", "f"], "loge": ["l", "f"], "portes": ["l", ["l", "f"]]}], "pied": "s", "renvoi": "s", "sol_fosse": "s", "guide": "s", "rails": "s", "loge_m": "s", "forme_toit": "s", "faite": "f", "fleche": "f", "salle_haut": "f",
			"details": ["l", ["rf", {"forme": "s", "mur": "s", "u": "f", "y": "f", "l": "f", "h": "f", "m": "s"}]],
			"devant": ["rf", {"forme": "s", "l": "f", "jambes": "b", "m": "s", "poteaux": "s"}],
			"ailes": ["l", ["rf", {"x": "f", "z": "f", "l": "f", "p": "f", "h": "f", "angle": "f", "y": "f", "faite": "f", "fleche": "f", "debord": "f", "toit": "s", "forme_toit": "s", "neige": "b", "ouverte": "b", "garage": ["rf", {"y": "f", "voies": "i", "cabines": "i", "plein": ["l", "f"], "plein_m": "s"}],
				"murs": ["l", ["rf", {"h": "f", "dx": "f", "m": "s", "cadre": "s", "pas": "f", "zig": "b"}]]}]], "nom": ["l", "f"], "nom_y": "f", "nom_px": "f"}]}],
		# (pylônes de funitel : PyloneFunitel)
		"dessin_pylones": ["rf", {"forme": "s", "tete": ["t", "f", "f"], "fruit": ["t", "f", "f"], "col": "f", "rayon": "f", "caisson": "b", "panneau": "f", "croix": "b", "poutre": "f", "mailles": "i", "biais": "b", "ferme": "s", "debord": "f", "virole": "f", "manchon": ["l", "f"], "balcons": "s", "echelle": "s", "matelas": "b", "sans_potence": "b", "galets_inclines": "b", "plaques": "b", "anemometre": "b", "numero_zero": "b", "pas": "f", "r_galet": "f", "bouts": "b", "cadres": ["l", ["l", "f"]], "jambes": ["l", "f"], "matiere": "s",
			"troncons": ["l", ["rf", {"de": "f", "a": "f", "forme": "s", "tete": ["t", "f", "f"], "fruit": ["t", "f", "f"], "col": "f", "rayon": "f", "caisson": "b", "panneau": "f", "croix": "b", "poutre": "f", "mailles": "i", "biais": "b", "ferme": "s", "debord": "f", "virole": "f", "manchon": ["l", "f"], "balcons": "s", "echelle": "s", "matelas": "b", "sans_potence": "b", "galets_inclines": "b", "plaques": "b", "anemometre": "b", "numero_zero": "b", "pas": "f", "r_galet": "f", "bouts": "b", "cadres": ["l", ["l", "f"]], "jambes": ["l", "f"], "matiere": "s"}]]}],
		"cabine": "s", "voie_unique": "b", "quai_bati": "s", "sabot_pylone": "f", "sols_pylones": ["l", ["l", "f"]], "fond_porteur_aval": ["l", ["l", "f"]], "fond_porteur_amont": ["l", ["l", "f"]],
		"fond_tracteur_aval": ["l", ["l", "f"]], "fond_tracteur_amont": ["l", ["l", "f"]], "jumelle_aval": "f", "jumelle_amont": "f",
		"pas_galets": "f", "ea_tracteur": "f", "zeta_tracteur": "f", "places": "i", "places_cabine": "i",
		"piques": ["d", "s", ["l", ["t", "s", "s"]]], "k_tracteur": "f", "a_tracteur": "f", "r_tracteur": "f",
		"rouleaux_tracteur": ["l", ["t", "f", "f"]],
		"tapis_embarquement": "b", "crete": "f", "gare_alpha": "s", "modele_gares": "s", "siege": "s", "son_ligne": "s", "groupe_son": "s",
		"marche": ["rf", {"pts": ["l", ["t", "f", "f"]], "a_dem": "f", "a_frein": "f", "v_pas": "f", "d_pas": "f",
			"v_pylone": "f", "garde_apres_pylone": "b"}],
		"souterrain": "b", "profondeur_aval": "f", "profondeur_amont": "f", "sortie_amont": "f", "ecartement": "f",
		"livree": "s", "pentes": ["l", ["t", "f", "f"]], "machinerie": "s",
		"air_libre": "b", "arrets_a_la_demande": "b", "trace": ["l", ["t", "f", "f"]], "evitement": ["t", "f", "f"], "entraxe": "f",
		"arrets": ["l", ["t", "f", "f", "s"]], "masse_rame": "f", "pente_max": "f", "diametre_cable": "f",
		"diametre_inferieur": "f", "ea_retour": "f", "vitesse_evitement": "f",
		"historique": "b", "raccord": "f", "garde_sol": "f", "profil_rails": ["l", ["t", "f", "f", "f"]], "ponts": ["l", "f"], "cadence": "f", "duree_trajet": "f"}]],
}

## Origine du repère du jeu (table LIEU), tenue à jour à chaque chargement : lue à chaque conversion de coordonnées.
static var latitude: float = 0.0
static var longitude: float = 0.0
static var _tables: Dictionary = {}
static var _lu: bool = false
## Tables refusées au dernier chargement (nom → raison) : lues par les bancs.
static var refus: Dictionary = {}
## Fichiers de la station ouverte par la porte (nom → octets, copiés du paquet vérifié sur le fil principal : les
## fils de construction les lisent ensuite sans passer par la liaison), ou null : tout fichier de station est alors
## lu dans le dossier du moteur (bancs, essais depuis les sources).
static var fichiers: Variant = null
## Fichiers déjà lus dans le dossier du moteur : la porte refuse d'ouvrir une station après coup (on ne mélange pas
## deux lieux).
static var lus_du_dossier: PackedStringArray = PackedStringArray()


## Octets du fichier de station `nom` : entrée `moteur/<nom>` du paquet vérifié si une station est ouverte (vide si
## elle ne la porte pas), sinon le fichier `chemin_dossier` du moteur.
static func octets(nom: String, chemin_dossier: String) -> PackedByteArray:
	if fichiers != null:
		if (fichiers as Dictionary).has(nom):
			return fichiers[nom]
		var pose: String = chemin(nom, "")
		return FileAccess.get_file_as_bytes(pose) if pose != "" else PackedByteArray()
	if not porte_passee:
		lus_du_dossier.append(nom)
	return FileAccess.get_file_as_bytes(chemin_dossier) if FileAccess.file_exists(chemin_dossier) else PackedByteArray()


## Image de station `nom` (.png ou .jpg) : décodée depuis le paquet vérifié si une station est ouverte (null si
## elle ne la porte pas), sinon la ressource importée `chemin_dossier` du moteur.
static func image(nom: String, chemin_dossier: String) -> Image:
	if fichiers == null:
		var t: Texture2D = load(chemin_dossier) as Texture2D
		return t.get_image() if t != null else null
	var brut: PackedByteArray = octets(nom, "")
	var img: Image = Image.new()
	var err: int = ERR_FILE_NOT_FOUND
	if not brut.is_empty():
		err = img.load_jpg_from_buffer(brut) if nom.get_extension() == "jpg" else img.load_png_from_buffer(brut)
	if err != OK:
		push_error("Station : image %s absente ou illisible" % nom)
		return null
	return img


## Valeur de station `nom` rangée comme les lignes : taille en clair (4 octets), puis la valeur encodée par le
## moteur et compressée (zstd). Décodée sans créer d'objet ; null si le fichier manque ou n'est pas lisible. La
## forme de ce qui est rendu reste à contrôler par l'appelant.
const VARIANT_MAX: int = 64 * 1024 * 1024
static func variant(nom: String, chemin_dossier: String) -> Variant:
	var brut: PackedByteArray = octets(nom, chemin_dossier)
	if brut.size() < 8:
		return null
	var n: int = brut.decode_u32(0)
	if n <= 0 or n > VARIANT_MAX:
		push_error("Station : %s, taille annoncée refusée" % nom)
		return null
	var clair: PackedByteArray = brut.slice(4).decompress(n, FileAccess.COMPRESSION_ZSTD)
	if clair.size() != n:
		push_error("Station : %s illisible" % nom)
		return null
	return bytes_to_var(clair)


## Vrai si le tableau ne contient que des nombres finis.
static func nombres(t: Array) -> bool:
	for x in t:
		if not ((x is float or x is int) and is_finite(float(x))):
			return false
	return true


## Pack haute définition refusé par la porte (bordereau absent, faux, ou fichier altéré) : le moteur s'en passe.
static var pack_hd_refuse: bool = false
## Vrai une fois la porte passée : la source des données est fixée pour tout le lancement.
static var porte_passee: bool = false
## Dossier où la porte a déposé les fichiers de la station ouverte (un par lancement), ou "".
static var dossier_pose: String = ""
static var noms_poses: PackedStringArray = PackedStringArray()
## Station ouverte par la porte : identifiant et nom affiché (descripteur du paquet, ou sommaire de la station cuite
## pour la page web) ; vides avec les données intégrées au moteur (Tignes – Val d'Isère). Écrits sur les panneaux.
static var id_station: String = ""
static var nom_station: String = ""


## Chemin du fichier de station `nom`, pour les lecteurs qui ouvrent un fichier : celui que la porte a déposé depuis
## le paquet vérifié si une station est ouverte ("" si elle ne le porte pas), sinon `chemin_dossier` du moteur.
static func chemin(nom: String, chemin_dossier: String) -> String:
	if fichiers != null:
		return dossier_pose.path_join(nom) if nom in noms_poses else ""
	if not porte_passee:
		lus_du_dossier.append(nom)
	return chemin_dossier


## Amorce : les données du dossier du moteur sont lues dès que cette classe est chargée, avant le premier usage de
## `latitude` par un autre script (certains convertissent des coordonnées à leur propre chargement). La porte les
## remplace ensuite par celles du paquet de la station. À garder APRÈS les autres variables statiques.
static var _amorce: bool = charger(FICHIER)


## La table `nom`, dans les types de son schéma. Ne pas la modifier : elle est partagée.
static func table(nom: String) -> Variant:
	if not _lu:
		charger(FICHIER)
	return _tables[nom]


## (Re)charge toutes les tables depuis le fichier `chemin`. Faux s'il manque ou si une table est refusée.
static func charger(chemin: String) -> bool:
	var texte: String = ""
	if not FileAccess.file_exists(chemin) and OS.has_feature("template"):
		# (moteur exporté : il ne porte aucune station, c'est la porte qui apportera les données)
		vider()
		return false
	if FileAccess.file_exists(chemin):
		var f: FileAccess = FileAccess.open(chemin, FileAccess.READ)
		if f != null and f.get_length() <= TAILLE_MAX:
			texte = f.get_as_text()
	return charger_texte(texte, chemin)


## Vide toutes les tables : station qui ne porte aucune donnée pour le moteur (aucune exception, origine nulle).
static func vider() -> void:
	_lu = true
	refus = {}
	for n in SCHEMAS:
		_tables[n] = _vide(SCHEMAS[n])
	latitude = 0.0
	longitude = 0.0


## (Re)charge toutes les tables depuis un texte JSON — celui que la porte tire du paquet signé de la station.
## `source` : pour le journal. Un texte vide ou illisible laisse toutes les tables vides.
static func charger_texte(texte: String, source: String) -> bool:
	vider()
	var brut: Variant = JSON.parse_string(texte) if not texte.is_empty() and texte.length() <= TAILLE_MAX else null
	if not (brut is Dictionary and (brut as Dictionary).get("tables") is Dictionary):
		refus["*"] = "données absentes, trop grosses ou illisibles"
		push_error("Station : %s absent ou illisible, aucune donnée de station" % source)
		return false
	var lues: Dictionary = brut["tables"]
	for n in SCHEMAS:
		if not lues.has(n):
			continue
		var r: Array = _lire(lues[n], SCHEMAS[n], 0)
		if r.is_empty():
			refus[n] = "forme inattendue"
			push_error("Station : table %s refusée (forme inattendue)" % n)
		else:
			_tables[n] = r[0]
	latitude = float((_tables["LIEU"] as Dictionary).get("latitude", 0.0))
	longitude = float((_tables["LIEU"] as Dictionary).get("longitude", 0.0))
	return refus.is_empty()


static func _vide(schema: Variant) -> Variant:
	return {} if schema is Array and String(schema[0]) in ["d", "r", "rf"] else []


static func _entier(x: Variant) -> Variant:
	if x is float and is_finite(x) and x == floorf(x) and absf(x) < 1.0e9:
		return int(x)
	if x is String and (x as String).is_valid_int() and (x as String).length() <= 10:
		return (x as String).to_int()
	return null


## [valeur] si `x` suit `schema`, [] sinon.
static func _lire(x: Variant, schema: Variant, prof: int) -> Array:
	if prof > PROFONDEUR_MAX:
		return []
	if schema is String:
		match schema:
			"s":
				return [x] if x is String else []
			"b":
				return [x] if x is bool else []
			"f":
				return [x] if x is float and is_finite(x) else []
			"i":
				var e: Variant = _entier(x) if x is float else null
				return [e] if e != null else []
		return []
	var s: Array = schema
	match String(s[0]):
		"l":
			if not x is Array:
				return []
			var l: Array = []
			for e in (x as Array):
				var r: Array = _lire(e, s[1], prof + 1)
				if r.is_empty():
					return []
				l.append(r[0])
			return [l]
		"t":
			if not (x is Array and (x as Array).size() == s.size() - 1):
				return []
			var t: Array = []
			for i in range(s.size() - 1):
				var r: Array = _lire(x[i], s[i + 1], prof + 1)
				if r.is_empty():
					return []
				t.append(r[0])
			return [t]
		"d":
			if not x is Dictionary:
				return []
			var d: Dictionary = {}
			for k in (x as Dictionary):
				var cle: Variant = null
				match String(s[1]):
					"s":
						cle = k if k is String else null
					"i":
						cle = _entier(k) if k is String else null
					"b":
						cle = true if k == "true" else (false if k == "false" else null)
				var r: Array = _lire(x[k], s[2], prof + 1)
				if cle == null or r.is_empty() or d.has(cle):
					return []
				d[cle] = r[0]
			return [d]
		"r", "rf":
			var champs: Dictionary = s[1]
			var facultatifs: bool = String(s[0]) == "rf"
			if not x is Dictionary or (not facultatifs and (x as Dictionary).size() != champs.size()):
				return []
			for c in (x as Dictionary):
				if not champs.has(c):
					return []
			var f: Dictionary = {}
			for c in champs:
				if not (x as Dictionary).has(c):
					if facultatifs:
						continue
					return []
				var r: Array = _lire(x[c], champs[c], prof + 1)
				if r.is_empty():
					return []
				f[c] = r[0]
			return [f]
		"o":
			for i in range(1, s.size()):
				var r: Array = _lire(x, s[i], prof + 1)
				if not r.is_empty():
					return r
	return []
