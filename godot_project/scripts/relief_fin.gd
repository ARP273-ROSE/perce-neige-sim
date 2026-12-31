class_name ReliefFin
extends Node3D
## Relief fin : tout le domaine à 5 m (IGN RGE ALTI), PC partis au cran 0 seulement.
## La grille fine subdivise les mailles du relief à 25 m (K mailles par côté) : ses
## triangles sont LE sol des mailles touchées, pour l'affichage, les collisions et
## hauteur_sol. Ajouter un écart sur une grille décalée faisait deux surfaces : les plis
## de la grille à 25 m tombaient dans les mailles fines (0,27 m contre la collision,
## banc du ski, 03/11/2026). Une maille sans écart reste celle du relief à 25 m, et
## son bord, droit sur les deux grilles, se raccorde sans trou.
##
## Donnée : écart à relief_hauteurs.png, préparé hors du jeu depuis les demandes WMS de
## l'IGN calées sur leur grille (360/2^23 degré, soit 3,35 × 4,78 m ici : mesuré sur les
## marches des réponses ; que ce soit la résolution d'origine de la donnée reste une
## hypothèse). Une demande décalée revient au plus proche voisin, en marches et en
## quadrillage, absents de l'orthophoto.
## Décodage : module C++ (noyau_remontee.cpp), sur le fil de préparation du relief. Sans
## module, relief à 25 m : une boucle GDScript sur 14,5 M de nœuds n'est pas envisageable.
## Déblais des gares et aménagements restent ceux du relief à 25 m.
## Affichage : grille suiveuse autour de la caméra, reconstruite à côté du fil principal
## quand elle s'est éloignée de son centre ; au-delà, les tuiles, recalées sur les mêmes
## altitudes aux nœuds à 25 m.

const BatimentsReleves = preload("res://scripts/batiments_releves.gd")
const Eglises = preload("res://scripts/eglises.gd")
const CouloirsVoies = preload("res://scripts/couloirs_voies.gd")
const KF: int = 5                    # grille du dépôt : 5,00 m
const KHD: int = 25                  # pack haute définition : 1,00 m
const KMOYEN: int = 10               # voie moyenne : 2,50 m, sans la grille au mètre en mémoire
## (emprise lue de la station par ReliefDonnees : variables, recalées par caler() quand la station change)
static var NCX: int = ReliefDonnees.NX - 1
static var NCZ: int = ReliefDonnees.NZ - 1
static var L_X: float = (ReliefDonnees.X_EST - ReliefDonnees.X_OUEST) / float(NCX)
static var L_Z: float = (ReliefDonnees.Z_SUD - ReliefDonnees.Z_NORD) / float(NCZ)
static var K: int = KF               # mailles fines par maille à 25 m
static var NJ: int = NCX * KF + 1
static var NI: int = NCZ * KF + 1
static var PX: float = L_X / KF
static var PZ: float = L_Z / KF
static var X0: float = ReliefDonnees.X_OUEST
static var Z0: float = ReliefDonnees.Z_NORD


## Reprend l'emprise de ReliefDonnees (données de station rechargées), la finesse en cours gardée.
static func caler() -> void:
	NCX = ReliefDonnees.NX - 1
	NCZ = ReliefDonnees.NZ - 1
	L_X = (ReliefDonnees.X_EST - ReliefDonnees.X_OUEST) / float(NCX)
	L_Z = (ReliefDonnees.Z_SUD - ReliefDonnees.Z_NORD) / float(NCZ)
	X0 = ReliefDonnees.X_OUEST
	Z0 = ReliefDonnees.Z_NORD
	NJ = NCX * K + 1
	NI = NCZ * K + 1
	PX = L_X / K
	PZ = L_Z / K


const FICHIER: String = "res://data/station/relief_fin.bin"
const FONDU: float = 64.0
const R1: float = 256.0              # demi-côté de la grille à 5 m
const R2: float = 640.0              # à 10 m
const R3: float = 1536.0             # à 20 m ; au-delà, les tuiles à 25 m
const SEUIL: float = 48.0            # déplacement qui relance la grille
const JUPE: float = 1.5              # jupe des bords, cache les jointures entre pas

var rel: ReliefBuilder = null
var pret: bool = false
var zone: Rect2 = Rect2(X0, Z0, NCX * L_X, NCZ * L_Z)
var _k_propre: int = KF
var niveau_pose: int = 0
var hd: bool = false                                 # sol au mètre du pack, anneaux, normales
var anneaux: ReliefAnneaux = null
var _couches_normales: Array = []
var _couches_ortho: Array = []
var _cases_arbres: Array = []
var pyramide: Array = []                             # niveaux 1 à 4 des anneaux
var quarts_anneaux: Array = []
var blocs_arbres: Array = []
var _a_envoyer: Array = []                           # [RID, couche, données]
var _rids: Array = []
static var _rids_anciens: Array = []
var foret: ReliefForet = null
var normales_seules: bool = false
var _hn: PackedFloat32Array = PackedFloat32Array()   # altitude des nœuds de la grille fine
var _fine: PackedByteArray = PackedByteArray()       # par maille à 25 m : 1 si la grille fine y est le sol
var _releve: PackedByteArray = PackedByteArray()     # le même à la fusion, avant le raccord autour des aménagements
var _mat: ShaderMaterial = null
var _mi: Array = []
var _centre: Vector2 = Vector2(INF, INF)
var _tache: int = -1
var _resultat: Array = []
var _trou_tuiles: Rect2 = Rect2()
var _demande: Vector2 = Vector2.ZERO


## PC parti au cran 0 : décidé au chargement, le sol ne change plus ensuite (le régulateur
## peut baisser de cran en cours de partie, le skieur reste sur le même sol). Aux autres
## crans et sur le web, rien n'est lu : relief à 25 m, sans surcoût de chargement.
## --relief-fin : force la grille fine (les bancs sans écran ne partent pas forcément au cran 0).
static func voulu(cran: int) -> bool:
	if not (voulu_sans_forcer(cran) or ("--relief-fin" in OS.get_cmdline_user_args() and _permis())):
		return false
	if not ClassDB.class_has_method("NoyauRemontee", "fusion_relief"):
		print("[ReliefFin] module C++ absent : relief à 25 m")
		return false
	return true


static func voulu_sans_forcer(cran: int) -> bool:
	return cran <= PerfManager.relief_fin_jusqua and _permis()


## Pack haute définition : un fichier optionnel à côté de l'exécutable (dossier pack_hd).
## Absent, le jeu tourne comme avant. --pack-hd=dossier pour les essais.
## Pack présent mais illisible (téléchargement tronqué, disque) : signalé au PC par StateReceiver.
static var pack_abime: bool = false


## Un pack par station : le sous-dossier au nom de la station ouverte (réglé par la porte) passe d'abord ; sinon le
## dossier lui-même, comme avant (pack unique).
static var station_pack: String = ""


static func dossier_pack() -> String:
	var base: String = OS.get_executable_path().get_base_dir().path_join("pack_hd")
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--pack-hd="):
			base = a.trim_prefix("--pack-hd=")
	if station_pack.is_valid_filename() and FileAccess.file_exists(base.path_join(station_pack).path_join("relief.pnhd")):
		return base.path_join(station_pack)
	return base


## Niveau de détail du pack selon la machine. 2 : sol au mètre, photo pleine (1,45 Go de grille, 1,1 Go
## de mémoire vidéo). 1 : sol à 2,50 m, photo réduite (230 Mo, 300 Mo). 0 : grille du dépôt.
## Mémoire vidéo inconnue (hors Windows) : la mémoire vive seule décide. --hd-niveau=n force.
const OCTETS_PAR_NOEUD_HD: float = 9.5
static var _trop_grand_dit: bool = false


static func niveau_hd() -> int:
	if "--sans-hd" in OS.get_cmdline_user_args() or not ClassDB.class_exists("ReliefHD") or DonneesStation.pack_hd_refuse:
		return 0
	if not FileAccess.file_exists(dossier_pack().path_join("relief.pnhd")):
		return 0
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--hd-niveau="):
			return clampi(int(a.trim_prefix("--hd-niveau=")), 0, 2)
	var niveau: int = niveau_machine()
	# Grand domaine : le sol au mètre de la station doit tenir en mémoire vive pendant le chargement, sinon la machine
	# écrit sur le disque et l'attente se compte en minutes. Mesuré le 26/12/2026 (vallée de Chamonix, 1,1 milliard de
	# nœuds) : 9,3 octets par nœud au plus fort (grille, niveaux éloignés, normales et photo avant leur envoi à la
	# carte graphique). Au-delà de 70 % de la mémoire vive : voie moyenne (sol à 2,50 m).
	if niveau >= 2 and float(NCX * KHD + 1) * float(NCZ * KHD + 1) * OCTETS_PAR_NOEUD_HD > 0.7 * float(OS.get_memory_info().get("physical", 0)):
		if not _trop_grand_dit:
			_trop_grand_dit = true
			print("[ReliefHD] domaine trop grand pour le sol au mètre sur cette machine : sol à 2,50 m")
		niveau = 1
	return niveau


## Ce que la machine peut porter, pack présent ou non (le pupitre ne le télécharge que si elle s'en sert).
static func niveau_machine() -> int:
	if not ClassDB.class_exists("ReliefHD"):
		return 0
	var ram: float = float(OS.get_memory_info().get("physical", 0)) / 1073741824.0
	var vram: float = float(ClassDB.instantiate("ReliefHD").call("memoire_video"))
	var coeurs: int = OS.get_processor_count()
	# puce intégrée : la « mémoire vidéo » lue n'est que la réserve du BIOS (512 Mo à 2 Go), la vraie est
	# la mémoire vive partagée → niveau 1 (230 Mo de grille, 300 Mo de textures) avec 16 Go
	if PerfManager.type_gpu == "integre":
		return 1 if ram >= 13.0 else 0
	# niveau 2 : la règle des 8 fils retombe à 4 (i5-6600K + GTX 1060 6 Go : 1,45 Go de grille, 1,1 Go de
	# mémoire vidéo, ça tient ; le chargement prend un peu plus longtemps)
	if ram >= 15.0 and coeurs >= 4 and (vram >= 5.5 or vram == 0.0):
		return 2
	if ram >= 7.5 and (vram >= 3.0 or vram == 0.0):
		return 1
	return 0


static func _regler_grille(k: int) -> void:
	K = k
	NJ = NCX * k + 1
	NI = NCZ * k + 1
	PX = L_X / k
	PZ = L_Z / k


static func _permis() -> bool:
	if OS.has_feature("web") or "--sans-relief-fin" in OS.get_cmdline_user_args():
		return false
	return FileAccess.file_exists(DonneesStation.chemin("relief_fin.bin", FICHIER))


## Sans le pack, aux crans où la grille à 5 m n'est pas affichée : ses normales seules, en texture, sur
## le maillage habituel. Crêtes et rochers se lisent au loin ; ni le sol des collisions, ni le relief à
## 25 m, ni le nombre de triangles ne changent.
static func normales_voulues(cran: int) -> bool:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	if voulu_sans_forcer(cran) or "--relief-fin" in args or "--sans-normales" in args or not _permis() or DisplayServer.get_name() == "headless":
		return false
	return RenderingServer.get_current_rendering_method() != "gl_compatibility" and ClassDB.class_exists("ReliefHD") \
		and ClassDB.class_has_method("NoyauRemontee", "fusion_relief")


func preparer_normales(r: ReliefBuilder, h0: PackedFloat32Array) -> void:
	var debut: int = Time.get_ticks_usec()
	_regler_grille(KF)
	var f: FileAccess = FileAccess.open(DonneesStation.chemin("relief_fin.bin", FICHIER), FileAccess.READ)
	if f == null:
		return
	var ecart: PackedByteArray = f.get_buffer(f.get_length()).decompress(NI * NJ * 2, FileAccess.COMPRESSION_DEFLATE)
	var n: RefCounted = ClassDB.instantiate("NoyauRemontee")
	var res: Array = n.call("fusion_relief", r._h, h0, ecart, ReliefDonnees.NX, ReliefDonnees.NZ, K, PackedFloat32Array(), X0, Z0, K * PX, K * PZ)
	if res.size() != 3:
		return
	var hd_n: RefCounted = ClassDB.instantiate("ReliefHD")
	_couches_normales = hd_n.call("normales", res[0], NJ, NI, ReliefAnneaux.TUILE, ReliefAnneaux.TAILLE, ReliefAnneaux.MARGE, PX, PZ)
	normales_seules = true
	pret = not _couches_normales.is_empty()
	print("[ReliefFin] normales à 5 m, sans le pack : %d couches, %d ms" % [_couches_normales.size(), (Time.get_ticks_usec() - debut) / 1000])


## Lit l'écart et calcule les altitudes des nœuds (fil de préparation du relief). Écart
## annulé là où le relief à 25 m a été retouché (déblais) ou sous un aménagement ; les
## nœuds à 25 m du relief prennent les altitudes de la grille fine, pour les tuiles.
func preparer(r: ReliefBuilder, h0: PackedFloat32Array) -> void:
	rel = r
	var debut: int = Time.get_ticks_usec()
	_regler_grille(KF)
	var f: FileAccess = FileAccess.open(DonneesStation.chemin("relief_fin.bin", FICHIER), FileAccess.READ)
	if f == null:
		return
	var compresse: PackedByteArray = f.get_buffer(f.get_length())
	var ecart: PackedByteArray = compresse.decompress(NI * NJ * 2, FileAccess.COMPRESSION_DEFLATE)
	var t_lu: int = Time.get_ticks_usec()
	var rects: PackedFloat32Array = PackedFloat32Array()
	var liste: Array = []
	for am in r.amenagements:
		liste.append((am["rect"] as Rect2).grow(FONDU))
	# galerie de la sortie de secours : sa couverture et son portail restent ceux du relief à 25 m
	liste.append(Rect2(100.0, 2010.0, 80.0, 70.0).grow(FONDU))
	for rc in liste:
		var q: Rect2 = rc
		rects.append_array(PackedFloat32Array([q.position.x, q.position.y, q.end.x, q.end.y]))
	var n: RefCounted = ClassDB.instantiate("NoyauRemontee")
	var res: Array = n.call("fusion_relief", r._h, h0, ecart, ReliefDonnees.NX, ReliefDonnees.NZ, K, rects, X0, Z0, K * PX, K * PZ)
	if res.size() != 3:
		print("[ReliefFin] donnée illisible : relief à 25 m")
		return
	_hn = res[0]
	_fine = res[1]
	_releve = res[1]
	var h_retouche: PackedFloat32Array = r._h
	r._h = res[2]
	_raboter_teleskis(r, h_retouche)
	pret = true
	print("[ReliefFin] %.1f M de nœuds : lecture %d ms, fusion %d ms" % [NI * NJ / 1.0e6, (t_lu - debut) / 1000, (Time.get_ticks_usec() - t_lu) / 1000])
	var niveau: int = niveau_hd()
	r.avance_prepa = 0.08 if niveau > 0 else 1.0
	if niveau > 0:
		r.prepa_hd = true
		# (les gares s'annoncent au fil principal, après le départ de ce fil de préparation)
		var attente: int = Time.get_ticks_msec() + 20000
		while not r.amenagements_poses and Time.get_ticks_msec() < attente:
			OS.delay_msec(5)
		for am in r.amenagements:
			var q2: Rect2 = (am["rect"] as Rect2).grow(FONDU + RACCORD_GARE)
			rects.append_array(PackedFloat32Array([q2.position.x, q2.position.y, q2.end.x, q2.end.y]))
		_preparer_hd(r, h0, h_retouche, rects, niveau)


## Couloir des téléskis (câble bas) : le relevé fin ne monte pas à plus de MARGE_TELESKI au-dessus du sol à 25 m
## sur lequel la ligne est calée, comme une trace damée ; fondu sur RACCORD_LARGEUR au-delà du couloir. Crête de 4 m
## sur 30 m, invisible à 25 m, au TKD du Col du Palet : le câble y passait à 0,11 m du sol fin (relevé du NAS du
## 10/11/2026). Le profil des lignes et la grille à 25 m (PWA) ne changent pas.
## Les creux sont comblés de même jusqu'à MARGE_TELESKI sous ce sol (neige damée dans le couloir) : les pylônes, la trace
## damée et le câble sont calés sur la grille à 25 m ; un ravin du relevé fin, lissé à 25 m, laissait le câble jusqu'à
## 10 m au-dessus de la neige et le skieur hors de portée (Chardonnet, Col du Palet, Montet, Termignon 2 ; 22/12/2026).
const MARGE_TELESKI: float = 1.0
var noeuds_rabotes: int = 0
var noeuds_combles: int = 0
var comble_max: Dictionary = {}                # clé de la ligne → creux comblé au plus (m)


func _raboter_teleskis(r: ReliefBuilder, h25: PackedFloat32Array) -> void:
	for D in RemonteesDonnees.LIGNES:
		if not String(D["famille"]).begins_with("perche"):
			continue
		var cle: String = String(D["cle"])
		var a: Vector2 = RemonteesDomaine.monde(float(D["aval"][0]), float(D["aval"][1]))
		var b: Vector2 = RemonteesDomaine.monde(float(D["amont"][0]), float(D["amont"][1]))
		if a.distance_to(b) < 1.0:
			continue
		var r0: float = float(D["voie"]) * 0.5 + RACCORD_R0
		var r1: float = r0 + RACCORD_LARGEUR
		var axe: PackedVector2Array = RemonteesDomaine.axe_de(D)          # (virages compris)
		var bb: Rect2 = Rect2(a, Vector2.ZERO)
		for q in axe:
			bb = bb.expand(q)
		var j0: int = clampi(int((bb.position.x - r1 - X0) / PX), 0, NJ - 1)
		var j1: int = clampi(int((bb.end.x + r1 - X0) / PX) + 1, 0, NJ - 1)
		var i0: int = clampi(int((bb.position.y - r1 - Z0) / PZ), 0, NI - 1)
		var i1: int = clampi(int((bb.end.y + r1 - Z0) / PZ) + 1, 0, NI - 1)
		for i in range(i0, i1 + 1):
			for j in range(j0, j1 + 1):
				var p: Vector2 = Vector2(X0 + j * PX, Z0 + i * PZ)
				var dist: float = INF
				for ka in range(1, axe.size()):
					dist = minf(dist, p.distance_to(Geometry2D.get_closest_point_to_segment(p, axe[ka - 1], axe[ka])))
				if dist >= r1:
					continue
				var k: int = i * NJ + j
				var h_25: float = r._tri_sur(h25, p.x, p.y, 1)
				var lim: float = h_25 + MARGE_TELESKI
				var lim_bas: float = h_25 - MARGE_TELESKI
				if _hn[k] > lim:
					_hn[k] = lerpf(_hn[k], lim, 1.0 - smoothstep(r0, r1, dist))
					noeuds_rabotes += 1
				elif _hn[k] < lim_bas:
					if dist < r0:
						comble_max[cle] = maxf(float(comble_max.get(cle, 0.0)), lim_bas - _hn[k])
					_hn[k] = lerpf(_hn[k], lim_bas, 1.0 - smoothstep(r0, r1, dist))
					noeuds_combles += 1
				# (pas la grille à 25 m : _h25, sur lequel les lignes sont calées au PC comme sur la PWA, en est tiré)
	if noeuds_rabotes + noeuds_combles > 0:
		print("[ReliefFin] couloirs des téléskis : %d nœuds rabotés, %d comblés" % [noeuds_rabotes, noeuds_combles])
		var pires: Array = comble_max.keys().filter(func(c: String) -> bool: return float(comble_max[c]) > 2.0)
		pires.sort_custom(func(x: String, y: String) -> bool: return float(comble_max[x]) > float(comble_max[y]))
		print("[ReliefFin] creux comblés de plus de 2 m : %s" % ", ".join(pires.map(func(c: String) -> String: return "%s %.1f m" % [c, comble_max[c]])))


## Sol au mètre : le relevé LiDAR du pack, sauf sous les ouvrages, où reste la grille à 5 m sur
## laquelle ils sont réglés. Couloir de chaque ligne (gares, rampes, pylônes, véhicules) et
## aménagements : hauteur_sol ne change pas, ni le profil des lignes qui y est lu.
func _preparer_hd(r: ReliefBuilder, h0: PackedFloat32Array, h_retouche: PackedFloat32Array, rects: PackedFloat32Array, niveau: int) -> void:
	var t0: int = Time.get_ticks_usec()
	var n: RefCounted = ClassDB.instantiate("ReliefHD")
	var kv: int = KHD if niveau >= 2 else KMOYEN
	var nj1: int = NCX * kv + 1
	var ni1: int = NCZ * kv + 1
	var chemin: String = ProjectSettings.globalize_path(dossier_pack().path_join("relief.pnhd"))
	var leve: PackedFloat32Array = PackedFloat32Array()
	r.prepa_pas = 1                    # (1 lecture du sol, 2 raccord, 3 niveaux éloignés, 4 photo, 5 forêt)
	if niveau >= 2:
		leve = n.call("decoder", chemin, 0, nj1, ni1)
	else:
		# le niveau à 2 m du pack (10 538 × 8 626), puis les nœuds à 2,50 m
		var sj: int = NCX * KHD / 2 + 1
		var si: int = NCZ * KHD / 2 + 1
		var deux: PackedFloat32Array = n.call("decoder", chemin, 1, sj, si)
		if not deux.is_empty():
			leve = n.call("reechantillonner", deux, sj, si, nj1, ni1, float(KHD) / kv / 2.0)
	if leve.is_empty():
		print("[ReliefHD] pack illisible : grille à 5 m")
		pack_abime = true          # (le PC efface le marqueur et le retélécharge)
		return
	var t1: int = Time.get_ticks_usec()
	r.avance_prepa = 0.3
	r.prepa_pas = 2
	var caps: PackedFloat32Array = PackedFloat32Array()
	for D in RemonteesDonnees.LIGNES:
		var a: Vector2 = RemonteesDomaine.monde(float(D["aval"][0]), float(D["aval"][1]))
		var b: Vector2 = RemonteesDomaine.monde(float(D["amont"][0]), float(D["amont"][1]))
		if a.distance_to(b) < 1.0:
			continue
		var u: Vector2 = (b - a).normalized()
		a -= u * RACCORD_BOUT
		b += u * RACCORD_BOUT
		var r0: float = float(D["voie"]) * 0.5 + RACCORD_R0
		var fam: String = String(D["famille"])
		# (télécabine à très longues portées, câble haut de même — marche pulsée du genre de la Meije, 25/12/2026 : le
		# couloir lissait et déboisait un éperon rocheux que le câble survole)
		var portee_moy: float = a.distance_to(b) / float((D["pylones"] as Array).size() + 1)
		if fam == "cabine_tph" or fam == "cabine_3s" or (fam.begins_with("cabine") and portee_moy > PORTEE_HAUTE):
			# câble haut au-dessus du sol : le sol réglé aux gares et aux pieds des pylônes seulement (retour
			# d'utilisateur du 24/11/2026 : « une grosse zone en élévation sous le tracé du TPH de la Grande Motte » —
			# le glacier a fondu de 6 m en moyenne, jusqu'à 16 m, entre la grille à 5 m et le relevé LiDAR)
			var ab: float = a.distance_to(b)
			caps.append_array(PackedFloat32Array([a.x, a.y, (a + u * (RACCORD_BOUT + GARE_HAUTE)).x, (a + u * (RACCORD_BOUT + GARE_HAUTE)).y, r0, r0 + RACCORD_LARGEUR]))
			caps.append_array(PackedFloat32Array([(b - u * (RACCORD_BOUT + GARE_HAUTE)).x, (b - u * (RACCORD_BOUT + GARE_HAUTE)).y, b.x, b.y, r0, r0 + RACCORD_LARGEUR]))
			var a0: Vector2 = a + u * RACCORD_BOUT
			for py in D["pylones"]:
				var pp: Vector2 = a0 + u * clampf(float(py["d"]), 0.0, ab)
				caps.append_array(PackedFloat32Array([pp.x, pp.y, pp.x, pp.y, PIED_PYLONE, PIED_PYLONE + RACCORD_LARGEUR]))
			continue
		# autres lignes : le couloir par tronçons, raccordé au relevé en pente douce selon l'écart entre les deux
		# sols (retour d'utilisateur du 24/11/2026 : bandes de 5 à 30 m sous les téléskis du glacier, fondu en
		# 2026 sous le câble posé sur la grille à 5 m) ; téléskis : la seule trace, plus large aux gares
		var perche: bool = fam.begins_with("perche")
		var ab2: float = a.distance_to(b)
		var nt: int = maxi(int(ceil(ab2 / TRONCON)), 1)
		var pire: float = 0.0
		var coude: Array = RemonteesDomaine.coude_de(D)          # (virages : le couloir suit l'axe)
		var nrm: Vector2 = Vector2(-u.y, u.x)
		for t in range(nt):
			var s0: float = ab2 * t / nt
			var s1: float = ab2 * (t + 1) / nt
			var q0: Vector2 = a + u * s0 + nrm * RemonteesDomaine._x_coude(coude, s0 - RACCORD_BOUT)
			var q1: Vector2 = a + u * s1 + nrm * RemonteesDomaine._x_coude(coude, s1 - RACCORD_BOUT)
			var rt: float = r0
			if perche and s0 > RACCORD_BOUT + GARE_HAUTE and s1 < ab2 - RACCORD_BOUT - GARE_HAUTE:
				rt = float(D["voie"]) * 0.5 + R0_TRACE
			var ecart: float = 0.0
			var s: float = s0
			while s <= s1 + 0.01:
				var c: Vector2 = a + u * s + nrm * RemonteesDomaine._x_coude(coude, s - RACCORD_BOUT)
				for x in [-rt, 0.0, rt]:
					var w: Vector2 = c + Vector2(-u.y, u.x) * x
					ecart = maxf(ecart, absf(_sur_grille(_hn, NJ, NI, PX, PZ, w) - _sur_grille(leve, nj1, ni1, L_X / kv, L_Z / kv, w)))
				s += 5.0
			var rl: float = clampf(PENTE_RACCORD * ecart, RACCORD_LARGEUR, RACCORD_MAXI)
			caps.append_array(PackedFloat32Array([q0.x, q0.y, q1.x, q1.y, rt, rt + rl]))
			pire = maxf(pire, ecart)
		if pire > 4.0:
			print("[ReliefHD] %s : couloir à %.1f m du relevé au pire, raccord en pente douce" % [String(D["cle"]), pire])
	var masque_pistes: PackedByteArray = PackedByteArray()
	var masque_largeur: int = 0
	if n.has_method("set_pistes"):
		var im: Image = PistesPlus.masque("res://textures/pistes_masque.png")
		if im != null:
			if im.is_compressed():
				im.decompress()
			im.convert(Image.FORMAT_L8)
			masque_pistes = im.get_data()
			masque_largeur = im.get_width()
			n.call("set_pistes", masque_pistes, masque_largeur, LISSE_PISTES)
	var reference: PackedFloat32Array = _hn
	var affiche: bool = DisplayServer.get_name() != "headless" or "--hd-complet" in OS.get_cmdline_user_args()   # (--hd-complet : banc_chargement)
	# Raccord écrit dans le relevé lui-même quand le module le sait : une grille au mètre en mémoire au lieu de deux.
	# Vallée de Chamonix, 1,1 milliard de nœuds : 14,4 Go au plus fort du chargement avec les deux, de quoi faire écrire
	# sur le disque une machine de 16 Go (« cinq minutes sur Relief… 4 % », 26/12/2026). Les normales, tirées du relevé
	# lissé, le sont alors dans le même appel, avant qu'il soit écrasé.
	var sur_place: bool = n.has_method("raccorder_sur_place") and not "--raccord-copie" in OS.get_cmdline_user_args()
	# Normales et photo au fil de l'eau : chaque lot de couches part vers la carte graphique (fil principal, pomper)
	# et est rendu avant le suivant. Les 289 couches de normales et les 289 de photo de la vallée de Chamonix attendaient
	# toutes en mémoire, 3,2 Go, à côté du sol au mètre.
	var flux: bool = affiche and sur_place and n.has_method("normales_lot") and n.has_method("couches_lot") \
			and not "--sans-flux" in OS.get_cmdline_user_args()
	var t_lisse: int = Time.get_ticks_usec()
	var t_norm: int = t_lisse
	if flux:
		n.call("lisser_pistes", leve, nj1, ni1, L_X / kv)
		# (déjà fait : rayon nul, le raccord ne lisse pas une seconde fois ; le masque reste, la forêt s'en sert)
		n.call("set_pistes", masque_pistes, masque_largeur, 0.0)
		t_lisse = Time.get_ticks_usec()
		var nb_n: int = ((ni1 - 1 + ReliefAnneaux.TUILE - 1) / ReliefAnneaux.TUILE) * ((nj1 - 1 + ReliefAnneaux.TUILE - 1) / ReliefAnneaux.TUILE)
		_flux_ouvert[0] = true
		_flux_pousser([0, -1, RenderingDevice.DATA_FORMAT_BC5_UNORM_BLOCK, ReliefAnneaux.TAILLE, nb_n])
		var qn: int = 0
		while qn < nb_n:
			var lot: Array = n.call("normales_lot", leve, nj1, ni1, ReliefAnneaux.TUILE, ReliefAnneaux.TAILLE, ReliefAnneaux.MARGE,
				L_X / kv, L_Z / kv, qn, qn + _flux_lot())
			if lot.is_empty():
				break
			for c in lot:
				_flux_pousser([0, qn, c])
				qn += 1
			r.avance_prepa = 0.3 + 0.16 * float(qn) / nb_n
		if qn < nb_n:
			_flux_annule[0] = true
		t_norm = Time.get_ticks_usec()
	var res: Array = []
	if sur_place:
		res = n.call("raccorder_sur_place", leve, _hn, _fine, h_retouche, h0, ReliefDonnees.NX, ReliefDonnees.NZ, kv, KF,
			caps, rects, RACCORD_LARGEUR, X0, Z0, L_X / kv, L_Z / kv,
			PackedInt32Array([ReliefAnneaux.TUILE, ReliefAnneaux.TAILLE, ReliefAnneaux.MARGE]) if affiche and not flux else PackedInt32Array())
		if res.size() == 4:
			leve = PackedFloat32Array()
	else:
		res = n.call("raccorder", leve, _hn, _fine, h_retouche, h0, ReliefDonnees.NX, ReliefDonnees.NZ, kv, KF,
			caps, rects, RACCORD_LARGEUR, X0, Z0, L_X / kv, L_Z / kv)
	if res.size() != (4 if sur_place else 3):
		print("[ReliefHD] raccord impossible : grille à 5 m")
		flux_abandon = true
		_flux_annule = [true, true]
		_flux_verrou.lock()
		_flux.clear()
		_flux_verrou.unlock()
		return
	_hn = res[0]
	_fine = res[1]
	r._h = res[2]
	if "--garder-reference" in OS.get_cmdline_user_args():
		r._h0_ref = h0
		r._hn5_ref = reference
	_regler_grille(kv)
	_k_propre = kv
	hd = true
	niveau_pose = niveau
	ReliefAnneaux.regler_niveaux(niveau)
	var t2: int = Time.get_ticks_usec()
	r.avance_prepa = 0.62
	r.prepa_pas = 3
	if affiche:
		pyramide = n.call("pyramide", _hn, NJ, NI, ReliefAnneaux.NIVEAUX)
		quarts_anneaux = ReliefAnneaux.preparer_quarts()
		# (du relevé, partout : le sol réglé des ouvrages, en facettes à 25 m, marquait l'ombrage ;
		# le détail reste lisible le long des lignes)
		if flux:
			pass
		elif sur_place:
			_couches_normales = res[3]
		else:
			_couches_normales = n.call("normales", leve, NJ, NI, ReliefAnneaux.TUILE, ReliefAnneaux.TAILLE, ReliefAnneaux.MARGE, PX, PZ)
	leve = PackedFloat32Array()        # (4 octets par nœud rendus avant la photo et la forêt)
	res = []
	r.avance_prepa = 0.72
	r.prepa_pas = 4
	print("[ReliefHD] niveau %d, sol à %.1f m, %.0f M de nœuds : pack %d ms, raccord %d ms, normales %d ms" % [niveau, PX, NI * NJ / 1.0e6,
		(t1 - t0) / 1000, (t2 - t1) / 1000, (Time.get_ticks_usec() - t2) / 1000])
	if flux:
		print("[ReliefHD] au fil de l'eau : pistes lissées %d ms, normales %d ms, raccord seul %d ms" % [
			(t_lisse - t1) / 1000, (t_norm - t_lisse) / 1000, (t2 - t_norm) / 1000])
	var f_ortho: String = dossier_pack().path_join("ortho.pnhd")
	if affiche and FileAccess.file_exists(f_ortho):
		var t3: int = Time.get_ticks_usec()
		var saut: int = 0 if niveau >= 2 else 1
		if flux:
			var tete: Array = n.call("couches_lot", f_ortho, saut, 0, 0)
			var nb_o: int = int(tete[2]) if tete.size() >= 3 else 0
			if nb_o > 0:
				_flux_ouvert[1] = true
				_flux_pousser([1, -1, RenderingDevice.DATA_FORMAT_BC7_SRGB_BLOCK, int(tete[1]), nb_o])
				var qo: int = 0
				while qo < nb_o:
					var lot_o: Array = n.call("couches_lot", f_ortho, saut, qo, qo + _flux_lot())
					if lot_o.size() < 4:
						break
					for k in range(3, lot_o.size()):
						_flux_pousser([1, qo, lot_o[k]])
						qo += 1
					r.avance_prepa = 0.72 + 0.13 * float(qo) / nb_o
				if qo < nb_o:
					_flux_annule[1] = true          # (fichier abîmé : la photo du dépôt, comme sans le fichier)
			print("[ReliefHD] orthophoto : %d couches, %d ms" % [nb_o, (Time.get_ticks_usec() - t3) / 1000])
		else:
			_couches_ortho = n.call("couches", f_ortho, saut)
			print("[ReliefHD] orthophoto : %d couches, %d ms" % [maxi(_couches_ortho.size() - 2, 0), (Time.get_ticks_usec() - t3) / 1000])
	r.avance_prepa = 0.85
	r.prepa_pas = 5
	# arbres du pack, puis ceux du paquet de station : versants des pays voisins, absents de certains packs (arbres_voisins.py)
	var f_arbres: PackedStringArray = PackedStringArray()
	for fa in [dossier_pack().path_join("arbres.pnhd"), DonneesStation.chemin("arbres_voisins.pnhd", "res://data/station/arbres_voisins.pnhd")]:
		if fa != "" and FileAccess.file_exists(fa):
			f_arbres.append(fa)
	# (--foret : aussi sans affichage — banc des heurts de la dameuse contre les troncs)
	if (affiche or "--foret" in OS.get_cmdline_user_args()) and not f_arbres.is_empty() \
			and not "--sans-foret" in OS.get_cmdline_user_args():
		var t4: int = Time.get_ticks_usec()
		var caps_foret: PackedFloat32Array = caps.duplicate()
		caps_foret.append_array(PistesPlus.couloirs())       # (anciennes pistes : clairières d'époque)
		caps_foret.append_array(CouloirsVoies.capsules())    # (voies ferrées et funiculaires, hors tunnels)
		_cases_arbres = []
		if n.has_method("set_decor"):          # (ni toit ni chaussée sous un arbre ; ancien module de calcul : comme avant)
			var f_decor: String = DonneesStation.chemin("decor.bin", "res://data/station/decor.bin")
			n.call("set_decor", FileAccess.get_file_as_bytes(f_decor) if f_decor != "" and FileAccess.file_exists(f_decor) else PackedByteArray(),
				BatimentsReleves.octets(), _emprises_eglises())
		for fa in f_arbres:
			_cases_arbres.append_array(n.call("foret", fa, _hn, NJ, NI, X0, Z0, PX, PZ, caps_foret, rects))
		blocs_arbres = ReliefForet.preparer_blocs(_cases_arbres)
		print("[ReliefHD] forêt : %d cases, %d ms" % [_cases_arbres.size(), (Time.get_ticks_usec() - t4) / 1000])
	r.avance_prepa = 1.0


## Quatre coins (x, z) par église de la station : elles ne sont pas toutes dans decor.bin.
static func _emprises_eglises() -> PackedFloat32Array:
	var res: PackedFloat32Array = PackedFloat32Array()
	var lues: Eglises = Eglises.new()
	lues.lire(Eglises.octets())
	for e in lues.eglises:
		var u: Vector2 = e["axe"]
		var v: Vector2 = Vector2(-u.y, u.x)
		var b: Array = e["r"]
		for coin in [[0, 2], [1, 2], [1, 3], [0, 3]]:
			var p: Vector2 = e["c"] + u * float(b[coin[0]]) + v * float(b[coin[1]])
			res.append_array(PackedFloat32Array([p.x, p.y]))
	lues.free()
	return res


const RACCORD_R0: float = 12.0        # couloir d'une ligne, au-delà de sa demi-voie : le sol réglé
const RACCORD_LARGEUR: float = 16.0   # raccord vers le relevé
const RACCORD_GARE: float = 30.0      # abords des gares du funiculaire (rampes, terrasses, au ras du sol)
const RACCORD_BOUT: float = 60.0      # couloir prolongé derrière chaque gare (rampes)
const GARE_HAUTE: float = 60.0        # téléphériques et 3S : sol réglé devant chaque gare, puis le relevé
const PORTEE_HAUTE: float = 300.0          # m : portée moyenne au-delà de laquelle le câble passe haut (ESTIMÉ)
const PIED_PYLONE: float = 14.0       # téléphériques et 3S : sol réglé au pied de chaque pylône
const TRONCON: float = 40.0          # couloir des autres lignes, par tronçons
const R0_TRACE: float = 4.0           # téléskis : trace, au-delà de la demi-voie, hors des gares
const PENTE_RACCORD: float = 4.0      # raccord au relevé : 4 m de large par mètre d'écart (14°)
const RACCORD_MAXI: float = 140.0
const LISSE_PISTES: float = 4.0       # pistes damées : relevé lissé sur ± 4 m (ornières, blocs, crevasses comblés)


## Couches au fil de l'eau. Le fil de préparation pousse [genre, couche, données] (genre 0 : normales, 1 : photo ;
## couche −1 : création du tableau, [genre, −1, format, texels, nombre]) ; le fil principal les envoie à la carte
## graphique (pomper, à chaque image pendant la préparation, puis envoyer_couches). La file est bornée tant que le fil
## principal la vide : sinon (préparation sur le fil principal, image figée) elle grossit comme avant, sans blocage.
var _flux: Array = []
var _flux_verrou: Mutex = Mutex.new()
var _flux_pompe_ms: int = -1                         # dernier passage du fil principal
var flux_abandon: bool = false                       # scène quittée pendant le chargement
var _flux_ouvert: Array = [false, false]
var _flux_annule: Array = [false, false]
var _flux_tex: Array = [null, null]
var _flux_rid: Array = [RID(), RID()]
## Banc : les couches sont gardées (condensats), par genre.
static var garder_couches: bool = false
var couches_gardees: Array = [[], []]


static func _flux_lot() -> int:
	return maxi(OS.get_processor_count(), 4)


func _flux_pousser(m: Array) -> void:
	while not flux_abandon:
		_flux_verrou.lock()
		var vide: bool = _flux_pompe_ms >= 0 and Time.get_ticks_msec() - _flux_pompe_ms < 3000
		if _flux.size() < 2 * _flux_lot() or not vide:
			_flux.append(m)
			_flux_verrou.unlock()
			return
		_flux_verrou.unlock()
		OS.delay_msec(1)


func _flux_traiter(m: Array, rd: RenderingDevice) -> void:
	var g: int = m[0]
	if int(m[1]) < 0:
		if garder_couches:
			(couches_gardees[g] as Array).resize(int(m[4]))
		if rd != null and not _flux_rid[g].is_valid():
			_flux_rid[g] = _creer_tableau(rd, int(m[4]), int(m[2]), int(m[3]))
			var t: Texture2DArrayRD = Texture2DArrayRD.new()
			t.texture_rd_rid = _flux_rid[g]
			_flux_tex[g] = t
		return
	if garder_couches:
		couches_gardees[g][int(m[1])] = m[2]
	if rd != null and _flux_rid[g].is_valid():
		rd.texture_update(_flux_rid[g], int(m[1]), m[2])


## Fil principal : envoie les couches en attente jusqu'à l'échéance (une au moins). Vrai quand la file est vide.
func pomper(fin_us: int) -> bool:
	var rd: RenderingDevice = RenderingServer.get_rendering_device()
	while true:
		_flux_verrou.lock()
		_flux_pompe_ms = Time.get_ticks_msec()
		var m: Array = _flux.pop_front() if not _flux.is_empty() else []
		_flux_verrou.unlock()
		if m.is_empty():
			return true
		_flux_traiter(m, rd)
		if Time.get_ticks_usec() >= fin_us:
			break
	return false


## Tableau du genre g créé par le flux (sa création passe devant les couches en attente), ou null.
func _flux_texture(g: int) -> Texture2DArrayRD:
	if _flux_annule[g]:
		return null
	_flux_verrou.lock()
	var m: Array = []
	for k in range(_flux.size()):
		if int(_flux[k][0]) == g and int(_flux[k][1]) < 0:
			m = _flux[k]
			_flux.remove_at(k)
			break
	_flux_verrou.unlock()
	if not m.is_empty():
		_flux_traiter(m, RenderingServer.get_rendering_device())
	return _flux_tex[g]


## Scène quittée avant que ce nœud entre dans l'arbre : ses tableaux sont rendus au prochain chargement.
func rendre_textures() -> void:
	_rids_anciens.append_array(_rids)
	_rids = []


func _creer_tableau(rd: RenderingDevice, nombre: int, format: int, taille: int) -> RID:
	# (scène rechargée : la précédente n'est plus dessinée)
	for r in _rids_anciens:
		rd.free_rid(r)
	_rids_anciens = []
	var ft: RDTextureFormat = RDTextureFormat.new()
	ft.format = format
	ft.width = taille
	ft.height = taille
	ft.array_layers = nombre
	ft.mipmaps = int(round(log(float(taille)) / log(2.0))) + 1
	ft.texture_type = RenderingDevice.TEXTURE_TYPE_2D_ARRAY
	ft.usage_bits = RenderingDevice.TEXTURE_USAGE_SAMPLING_BIT | RenderingDevice.TEXTURE_USAGE_CAN_UPDATE_BIT
	# (couleurs : vue sRGB, le moteur veut en plus pouvoir créer la vue linéaire)
	if format == RenderingDevice.DATA_FORMAT_BC7_SRGB_BLOCK:
		ft.add_shareable_format(RenderingDevice.DATA_FORMAT_BC7_UNORM_BLOCK)
		ft.add_shareable_format(RenderingDevice.DATA_FORMAT_BC7_SRGB_BLOCK)
	var rid: RID = rd.texture_create(ft, RDTextureView.new())
	_rids.append(rid)
	return rid


## Tableau de textures vide (fil principal), rempli couche par couche par envoyer_couches : le créer
## plein gelait l'image 1,3 s. Null s'il n'y a rien à envoyer.
func _tableau(couches: Array, format: int, taille: int) -> Texture2DArrayRD:
	if couches.is_empty():
		return null
	var rd: RenderingDevice = RenderingServer.get_rendering_device()
	if rd == null:
		return null
	var rid: RID = _creer_tableau(rd, couches.size(), format, taille)
	for k in range(couches.size()):
		_a_envoyer.append([rid, k, couches[k]])
	var t: Texture2DArrayRD = Texture2DArrayRD.new()
	t.texture_rd_rid = rid
	return t


func normales_texture() -> Texture2DArrayRD:
	if _flux_ouvert[0]:
		return _flux_texture(0)
	if garder_couches:
		couches_gardees[0] = _couches_normales
	var t: Texture2DArrayRD = _tableau(_couches_normales, RenderingDevice.DATA_FORMAT_BC5_UNORM_BLOCK, ReliefAnneaux.TAILLE)
	_couches_normales = []
	return t


## Tableau de textures de l'orthophoto au mètre, ou null sans le fichier.
func ortho_texture() -> Texture2DArrayRD:
	if _flux_ouvert[1]:
		return _flux_texture(1)
	if _couches_ortho.size() < 3:
		return null
	if garder_couches:
		couches_gardees[1] = _couches_ortho.slice(2)
	var t: Texture2DArrayRD = _tableau(_couches_ortho.slice(2), RenderingDevice.DATA_FORMAT_BC7_SRGB_BLOCK, _couches_ortho[1])
	_couches_ortho = []
	return t


## Envoie des couches jusqu'à l'échéance. Vrai quand il n'en reste plus.
func envoyer_couches(fin_us: int) -> bool:
	if not pomper(fin_us):
		return false
	var rd: RenderingDevice = RenderingServer.get_rendering_device()
	while not _a_envoyer.is_empty() and Time.get_ticks_usec() < fin_us:
		var e: Array = _a_envoyer.pop_back()
		rd.texture_update(e[0], e[1], e[2])
	return _a_envoyer.is_empty()


## Repli en jeu, avant de toucher aux effets du moteur. Vrai s'il restait un cran à retirer.
const REPLI_MAX: int = 3
var repli: int = 0


func baisser_repli() -> bool:
	if repli >= REPLI_MAX:
		return false
	_appliquer_repli(repli + 1)
	return true


func monter_repli() -> bool:
	if repli <= 0:
		return false
	_appliquer_repli(repli - 1)
	return true


func _appliquer_repli(n: int) -> void:
	repli = n
	if foret != null:
		foret.regler_repli(mini(n, 2))
	if anneaux != null:
		anneaux.regler_detail(n < 3 and not _rel_leger())
	print("[ReliefHD] repli %d/%d" % [n, REPLI_MAX])


func _rel_leger() -> bool:
	var r: Node = get_parent()
	return r != null and bool(r.get("_leger"))


func noeuds_grille() -> PackedFloat32Array:
	return _hn


func mailles_fines() -> PackedByteArray:
	return _fine


## Altitude sur les triangles de cette grille, où que soit (x, z) (bancs).
func hauteur_grille(x: float, z: float) -> float:
	var px: float = L_X / _k_propre
	var pz: float = L_Z / _k_propre
	var nj: int = NCX * _k_propre + 1
	var ni: int = NCZ * _k_propre + 1
	var fx: float = clampf((x - X0) / px, 0.0, nj - 1.001)
	var fz: float = clampf((z - Z0) / pz, 0.0, ni - 1.001)
	var j: int = int(fx)
	var i: int = int(fz)
	var u: float = fx - j
	var v: float = fz - i
	var a: int = i * nj + j
	if u + v <= 1.0:
		return _hn[a] + (_hn[a + 1] - _hn[a]) * u + (_hn[a + nj] - _hn[a]) * v
	var d: float = _hn[a + nj + 1]
	return d + (_hn[a + nj] - d) * (1.0 - u) + (_hn[a + 1] - d) * (1.0 - v)


## Banc : la grille à 5 m seule, sur le relief d'origine et les mêmes aménagements.
static func reference_5m(r: ReliefBuilder) -> ReliefFin:
	if r._h0_ref.is_empty():
		return null
	var rf: ReliefFin = ReliefFin.new()
	rf._hn = r._hn5_ref
	rf._k_propre = KF
	return rf


## La grille fine est-elle le sol au point (x, z) ?
func fine_ici(x: float, z: float) -> bool:
	var cj: int = int(floor((x - X0) / L_X))
	var ci: int = int(floor((z - Z0) / L_Z))
	return cj >= 0 and ci >= 0 and cj < NCX and ci < NCZ and _fine[ci * NCX + cj] == 1


## Relevé fin présent en (x, z), qu'un aménagement voisin l'y ait remplacé ou non : le raccord
## du relief HD éteint fine_ici autour des gares, selon l'ordre d'arrivée des fils.
func releve_ici(x: float, z: float) -> bool:
	var cj: int = int(floor((x - X0) / L_X))
	var ci: int = int(floor((z - Z0) / L_Z))
	return cj >= 0 and ci >= 0 and cj < NCX and ci < NCZ and ci * NCX + cj < _releve.size() and _releve[ci * NCX + cj] == 1


## Altitude sur les triangles de la grille fine ; (x, z) dans une maille où fine_ici est vrai.
func hauteur(x: float, z: float) -> float:
	var fx: float = (x - X0) / PX
	var fz: float = (z - Z0) / PZ
	var j: int = mini(int(fx), NJ - 2)
	var i: int = mini(int(fz), NI - 2)
	var u: float = fx - j
	var v: float = fz - i
	var a: int = i * NJ + j
	# même découpe que la grille affichée et les collisions : (a, a+1, a+NJ) puis (a+1, a+NJ+1, a+NJ)
	if u + v <= 1.0:
		return _hn[a] + (_hn[a + 1] - _hn[a]) * u + (_hn[a + NJ] - _hn[a]) * v
	var d: float = _hn[a + NJ + 1]
	return d + (_hn[a + NJ] - d) * (1.0 - u) + (_hn[a + 1] - d) * (1.0 - v)


## Nœud (i, j) de la grille fine, en coordonnées du jeu.
func noeud(i: int, j: int) -> Vector3:
	return Vector3(X0 + j * PX, _hn[i * NJ + j], Z0 + i * PZ)


func _ready() -> void:
	if normales_seules:
		set_process(false)
		return
	if DisplayServer.get_name() == "headless":
		set_process(false)
		# (--foret : les troncs seuls, sans MultiMesh — banc des heurts de la dameuse)
		if hd and "--foret" in OS.get_cmdline_user_args() and not _cases_arbres.is_empty():
			foret = ReliefForet.new()
			add_child(foret)
			foret.set_process(false)
			foret.demarrer(rel, _cases_arbres, blocs_arbres)
		return                 # (bancs : le sol suit, sans rien à afficher)
	name = "ReliefFin"
	if hd:
		set_process(false)
		anneaux = ReliefAnneaux.new()
		add_child(anneaux)
		anneaux.demarrer(self, rel)
		if not _cases_arbres.is_empty():
			foret = ReliefForet.new()
			# puce intégrée : forêt sans ombres, proches à 200 m, et conifères moyens jusqu'à 900 m (panneaux au-delà),
			# d'office (cran HD allégé). Au repli 1, les conifères moyens allaient à 2,5 km : 1,47 M primitives et
			# 1,5 ms sur les 2,0 ms du quai de la Tovière, souvent derrière le relief (banc 1080p en puce intégrée
			# simulée, 15/11/2026 : pire vue 1,64 → 0,88 ms, médiane 0,72 → 0,50 ms). --foret-repli=N (bancs)
			if PerfManager.type_gpu == "integre":
				foret.repli_voulu = 2
				repli = 2
			for a in OS.get_cmdline_user_args():
				if a.begins_with("--foret-repli="):
					foret.repli_voulu = int(a.substr(14))
					repli = foret.repli_voulu
			add_child(foret)
			foret.demarrer(rel, _cases_arbres, blocs_arbres)
			_cases_arbres = []
			blocs_arbres = []
		return
	_mat = (rel._mat_terrain as ShaderMaterial).duplicate()
	var noir: Image = Image.create(2, 2, false, Image.FORMAT_RF)
	noir.fill(Color(0, 0, 0))
	_mat.set_shader_parameter("trous", ImageTexture.create_from_image(noir))
	_mat.set_shader_parameter("piece", 1.0)
	_mat.set_shader_parameter("perce_tkd", 1.0)          # (traces des TKD : ReliefBuilder._poser_masque_tkd)
	_mat.set_shader_parameter("emprise", Vector4(zone.position.x, zone.position.y, zone.end.x, zone.end.y))
	rel._mats_hiver.append(_mat)
	rel._poser_volumes_sur(_mat)
	_mat.set_shader_parameter("hiver", rel._hiver)
	for k in range(3):
		var mi: MeshInstance3D = MeshInstance3D.new()
		mi.name = "Grille%d" % k
		mi.layers = 1 | Cabin.LAYER_RELIEF
		mi.set_meta("sans_collision", true)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)
		_mi.append(mi)
	_relancer(_point_vue())


func _point_vue() -> Vector2:
	var cam: Camera3D = get_viewport().get_camera_3d()
	if cam == null:
		return Vector2(0.0, 0.0)
	return Vector2(cam.global_position.x, cam.global_position.z)


func _process(_dt: float) -> void:
	if _tache >= 0 and WorkerThreadPool.is_task_completed(_tache):
		WorkerThreadPool.wait_for_task_completion(_tache)
		_tache = -1
		_poser()
	if _tache < 0 and _point_vue().distance_to(_centre) > SEUIL:
		_relancer(_point_vue())


func _relancer(p: Vector2) -> void:
	p.x = clampf(snappedf(p.x, 32.0), zone.position.x, zone.end.x)
	p.y = clampf(snappedf(p.y, 32.0), zone.position.y, zone.end.y)
	_demande = p
	_centre = p
	_tache = WorkerThreadPool.add_task(_calculer, true, "relief fin")   # attendue par le fil principal : jamais derrière une construction


func _calculer() -> void:
	var c: Vector2 = _demande
	var r1: Rect2i = _rect(c, R1, 2)
	var r2: Rect2i = _rect(c, R2, 4)
	# bord extérieur sur des nœuds à 25 m : les tuiles y ont les mêmes altitudes
	var r3: Rect2i = _rect(c, R3, 4 * K)
	_trou_tuiles = Rect2(X0 + r3.position.x * PX, Z0 + r3.position.y * PZ, r3.size.x * PX, r3.size.y * PZ)
	_resultat = [_tableaux(r1, 1, Rect2i()), _tableaux(r2, 2, r1), _tableaux(r3, 4, r2)]


## Carré autour de c, en nœuds de la grille fine, calé sur un multiple de s.
func _rect(c: Vector2, r: float, s: int) -> Rect2i:
	var fin_j: int = (NJ - 1) / s * s
	var fin_i: int = (NI - 1) / s * s
	var ja: int = clampi(int(round((c.x - r - X0) / (PX * s))) * s, 0, fin_j)
	var ia: int = clampi(int(round((c.y - r - Z0) / (PZ * s))) * s, 0, fin_i)
	var jb: int = clampi(int(round((c.x + r - X0) / (PX * s))) * s, 0, fin_j)
	var ib: int = clampi(int(round((c.y + r - Z0) / (PZ * s))) * s, 0, fin_i)
	return Rect2i(ja, ia, jb - ja, ib - ia)


## Maillage d'un carré de nœuds, un nœud sur s, moins le carré `trou`.
func _tableaux(r: Rect2i, s: int, trou: Rect2i) -> Array:
	var nj: int = r.size.x / s + 1
	var ni: int = r.size.y / s + 1
	var nb: int = ni * nj
	var v: PackedVector3Array = PackedVector3Array()
	var n: PackedVector3Array = PackedVector3Array()
	var uv: PackedVector2Array = PackedVector2Array()
	v.resize(nb)
	n.resize(nb)
	uv.resize(nb)
	var lx: float = (ReliefDonnees.NX - 1) * rel._dx
	var lz: float = (ReliefDonnees.NZ - 1) * rel._dz
	for i in range(ni):
		var gi: int = r.position.y + i * s
		for j in range(nj):
			var gj: int = r.position.x + j * s
			var k: int = i * nj + j
			var p: Vector3 = noeud(gi, gj)
			var gx: float = _hn[gi * NJ + mini(gj + s, NJ - 1)] - _hn[gi * NJ + maxi(gj - s, 0)]
			var gz: float = _hn[mini(gi + s, NI - 1) * NJ + gj] - _hn[maxi(gi - s, 0) * NJ + gj]
			v[k] = p
			n[k] = Vector3(-gx / (2.0 * s * PX), 1.0, -gz / (2.0 * s * PZ)).normalized()
			uv[k] = Vector2((p.x - ReliefDonnees.X_OUEST) / lx, (p.z - ReliefDonnees.Z_NORD) / lz)
	var idx: PackedInt32Array = PackedInt32Array()
	var av_trou: bool = trou.has_area()
	for i in range(ni - 1):
		for j in range(nj - 1):
			if av_trou and trou.has_point(Vector2i(r.position.x + j * s, r.position.y + i * s)):
				continue
			var a: int = i * nj + j
			idx.append_array(PackedInt32Array([a, a + 1, a + nj, a + 1, a + nj + 1, a + nj]))
	# jupe du bord : descend sous la grille voisine, plus grossière, et cache la jointure
	var bords: Array = []
	for j in range(nj - 1):
		bords.append([j, j + 1])
		bords.append([(ni - 1) * nj + j + 1, (ni - 1) * nj + j])
	for i in range(ni - 1):
		bords.append([(i + 1) * nj, i * nj])
		bords.append([i * nj + nj - 1, (i + 1) * nj + nj - 1])
	for b in bords:
		var ka: int = v.size()
		v.append(v[b[0]] + Vector3.DOWN * JUPE)
		v.append(v[b[1]] + Vector3.DOWN * JUPE)
		n.append(n[b[0]])
		n.append(n[b[1]])
		uv.append(uv[b[0]])
		uv.append(uv[b[1]])
		idx.append_array(PackedInt32Array([b[0], b[1], ka, b[1], ka + 1, ka]))
	var arr: Array = []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v
	arr[Mesh.ARRAY_NORMAL] = n
	arr[Mesh.ARRAY_TEX_UV] = uv
	arr[Mesh.ARRAY_INDEX] = idx
	return arr


func _poser() -> void:
	for k in range(_resultat.size()):
		var m: ArrayMesh = ArrayMesh.new()
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, _resultat[k])
		m.surface_set_material(0, _mat)
		(_mi[k] as MeshInstance3D).mesh = m
	_resultat = []
	rel.percer("relief_fin", _trou_tuiles)


func _exit_tree() -> void:
	# (rendues au prochain chargement : les matériaux peuvent encore les dessiner une image)
	rendre_textures()
	# (la grille HD reste K = 25 d'une scène à l'autre tant que preparer ne la remet pas)
	if _tache >= 0:
		LigneRemontee.fermeture = true
		LigneRemontee.attendre_fil(_tache)
		_tache = -1


## Hauteur d'une grille (nj × ni nœuds, pas px × pz depuis X0, Z0) en w, en bilinéaire.
static func _sur_grille(g: PackedFloat32Array, nj: int, ni: int, px: float, pz: float, w: Vector2) -> float:
	var fx: float = clampf((w.x - X0) / px, 0.0, nj - 1.001)
	var fz: float = clampf((w.y - Z0) / pz, 0.0, ni - 1.001)
	var j: int = int(fx)
	var i: int = int(fz)
	var tx: float = fx - j
	var tz: float = fz - i
	var k: int = i * nj + j
	return lerpf(lerpf(g[k], g[k + 1], tx), lerpf(g[k + nj], g[k + nj + 1], tx), tz)
