class_name PerfManager
extends Node
## Réglages graphiques selon la machine, puis ajustés EN DIRECT pour rester
## fluide (demande d'un utilisateur du 04/10/2026 : « détecter la config du PC —
## CPU, cœurs, GPU, RAM — et adapter les réglages pour que ça reste fluide »,
## « détecter les saccades en direct pour t'adapter en live »).
##
## 1. Au lancement : processeur, cœurs, mémoire vive, carte graphique (nom,
##    fabricant, intégrée / dédiée / logicielle), pilote, écran → un CRAN de
##    départ (0 = tout, 6 = minimum).
## 2. En jeu, par fenêtres de 2 s : durée de CHAQUE image (pas seulement la
##    moyenne), à-coups (image ≥ 1,9 × le budget, une image vsync sautée),
##    1 % des pires images, et temps de rendu réel de la carte graphique
##    quand le pilote le donne. Saccades → on retire un effet ; marge
##    durable → on en remet un, sans retenter de sitôt un cran qui a échoué.
##
## Crans (chacun = un état complet, on peut monter et descendre).
## PC (08/10/2026, retour d'utilisateur : « sur le PC du père c'est super pixélisé, on ne
## peut pas lire les noms des boutons ni les chiffres de l'écran du
## cockpit ») : la RÉSOLUTION du rendu est le tout dernier recours, et
## jamais sous 85 % — avant elle, on coupe les effets puis on verrouille la
## cadence à 30 i/s, lisible :
##   0 tout : SDFGI, brouillard volumétrique, MSAA (×4), halo, rendu 100 %
##   1 sans SDFGI (éclairage indirect)
##   2 + sans MSAA (SMAA à la place)
##   3 + sans brouillard volumétrique
## (15/11/2026, mesuré au banc --decoupe, 15 vues : le MSAA coûte 10-12 % du
## temps de carte, le brouillard ≤ 2 % → le MSAA part avant ; OpenGL : MSAA
## coupé au cran 3 comme avant, il n'a pas de brouillard)
##   4 + sans halo (glow)
##   5 + cadence verrouillée à 30 i/s (régulière plutôt que 40-55 en dents de scie)
##   6 + rendu 3D à 85 % (FSR 1 en Vulkan, bilinéaire en OpenGL)
## PWA (réglage mesuré sur iPad, v1.15.37, inchangé) :
##   3 sans MSAA, rendu 85 % · 4 rendu 70 % · 5 rendu 60 %, sans halo · 6 30 i/s
## Le rendu OpenGL (PWA, PC sans Vulkan) n'a ni SDFGI, ni brouillard
## volumétrique, ni SSR : il démarre au moins au cran 2.
##
## Économies hors de la vue (06/10/2026 : « un beau truc qui ne consomme pas
## énormément de ressources ») : fenêtre réduite → 5 images/s, fenêtre en
## arrière-plan → 20 images/s (version autonome ; la PWA, le navigateur s'en
## charge ; la 3D embarquée dans le PC, c'est le programme PC qui la
## pilote). Les mesures sont suspendues pendant ce temps.
## `cran_courant` : lu par les constructeurs (relief, panorama) pour choisir
## la taille des textures et la finesse des maillages.

## 6 sur le web ; 7 ailleurs (cartes intégrées : voir _appliquer_cran_igpu).
const CRAN_MAX_WEB: int = 6
const CRAN_MAX_PC: int = 7
const IPS_REDUITE: int = 5
const IPS_ARRIERE_PLAN: int = 20
static var cran_courant: int = 0
## PC sans carte graphique dédiée : remontées aux portées courtes et véhicules allégés, à tous les crans.
static var allege: bool = false
## Dernier cran qui garde le relief fin et le pack. Décidé par la machine et non plus par le cran
## de départ (audit du 14/11/2026 : partie au cran 2, une GTX 1060 perdait le HD ; une puce
## intégrée ne l'avait jamais) : tous les crans, ou aucun.
static var relief_fin_jusqua: int = 0
## Type de carte détecté (« dedie », « integre », « apple », « logiciel », « inconnu »).
static var type_gpu: String = "inconnu"
## Choix du joueur au PC (--decor-hd=auto|oui|non, case du menu Affichage).
static var decor_hd: String = "auto"
## PWA : niveau de secours après une perte du contexte WebGL (0, 1 ou 2), posé
## par la page (window.__pn_secours) et gardé pour cette version et cet appareil.
static var secours_web: int = 0
const PRIORITE_CHRONO: int = 1000000   # le chrono du travail encadre tous les scripts
const FENETRE_S: float = 2.0
const CHAUFFE_S: float = 6.0        # compilation des shaders, chargement
const APRES_CHANGEMENT_S: float = 2.5
const MONTEE_BONNES_FENETRES: int = 10   # 20 s de marge avant de remonter
const ECHEC_INTERDIT_S: float = 180.0    # un cran qui a échoué : pas avant 3 min

var main: Node = null
var mode: String = "auto"           # auto | high | medium | low
var cran: int = 0
var cran_min: int = 0               # plafond de qualité (rendu OpenGL, web)
## --cran=N (captures, bancs) : aucun ajustement. Les modes du menu (haute, moyenne, basse)
## ne figent plus rien : ils donnent le départ et le plafond de qualité, et le régulateur
## peut encore alléger quand ça saccade (14/11/2026 : chez le père, « haute » tenait le
## cran 0 avec tous les effets sur la Vega 8, p95 33 ms, sans que rien ne bouge).
var _fige: bool = false
var machine: Dictionary = {}
var _env: Environment = null
var _rd: bool = true                # renderer RenderingDevice (Forward+/Mobile)
var _web: bool = false

var _t_chauffe: float = CHAUFFE_S
var _t_fen: float = 0.0
var _durees: PackedFloat32Array = []
## Les trois chronomètres de l'image (ms) : fil principal (logique du jeu),
## fil de rendu (tri, ordres de dessin), carte graphique — pour agir sur le
## bon levier.
var _t_princ: PackedFloat32Array = []
var _debut_image: _DebutImage = null   # chrono du travail réel, voir _travail_ms
var _t_rendu: PackedFloat32Array = []
var _t_gpu: PackedFloat32Array = []
var _t_arbre: PackedFloat32Array = []  # fin de l'arbre : transformations envoyées au rendu, appels différés
var cause: String = ""              # dernier goulot : gpu / rendu / principal / attente (voir coupable)
var _bonnes: int = 0
var _derniere_montee_t: float = -1e9
var _cran_avant_montee: int = -1
var _echecs: Dictionary = {}         # cran → instant jusqu'auquel il est interdit
var _horloge: float = 0.0
var _t_prec_us: int = 0
var _vp_rid: RID
var _mesure_gpu: bool = false
var _msaa_origine: int = Viewport.MSAA_4X   # réglage du projet (anti_aliasing/quality/msaa_3d)
var dernier_bilan: String = ""
var _retrait: int = 0                # 0 au premier plan, 1 arrière-plan, 2 réduite
var _t_retrait: float = 0.0


func setup(p_main: Node, p_env: Environment, p_mode: String) -> void:
	main = p_main
	process_priority = PRIORITE_CHRONO
	_debut_image = _DebutImage.new()
	add_child(_debut_image)
	# plafond passé au lancement (--max-fps, vue embarquée sous XWayland
	# sans V-Sync : 13/10/2026) — gardé : sans lui, la carte calculerait des
	# centaines d'images pour rien
	_ips_base = Engine.max_fps
	_env = p_env
	mode = p_mode if p_mode in ["auto", "high", "medium", "low"] else "auto"
	_web = OS.has_feature("web")
	var methode: String = RenderingServer.get_current_rendering_method()
	_rd = methode != "gl_compatibility"
	if main.get_viewport() != null:
		_vp_rid = main.get_viewport().get_viewport_rid()
		_msaa_origine = main.get_viewport().msaa_3d
	# sans écran (bancs --headless) le serveur de rendu n'a pas de viewport
	_mesure_gpu = _vp_rid.is_valid() and DisplayServer.get_name() != "headless"
	if _mesure_gpu:
		RenderingServer.viewport_set_measure_render_time(_vp_rid, true)
	machine = _detecter()
	if DisplayServer.get_name() != "headless":
		_prevoir_essai(ESSAI_SUIVANT_S)          # relevés d'une partie précédente restés sur la machine
	# bancs : se faire passer pour une puce intégrée (Vega 8 du 5700G, Radeon 740M) sur une carte dédiée
	if "--simuler-integre" in OS.get_cmdline_user_args():
		machine["type"] = "integre"
		machine["ram_go"] = maxf(float(machine.get("ram_go", 0.0)), 15.0)
	# choix du joueur au PC (menu Affichage → Carte graphique « intégrée », 21/11/2026 : une carte dédiée qui
	# plante) : la 3D tourne sur la puce du processeur, réglée comme telle même si le pilote se présente mal
	if "--carte=integree" in OS.get_cmdline_user_args() and machine.get("type", "") != "logiciel":
		machine["type"] = "integre"
	var type_gpu: String = machine.get("type", "inconnu")
	allege = not _web and (type_gpu in ["integre", "logiciel"] or "--allege" in OS.get_cmdline_user_args())
	PerfManager.type_gpu = type_gpu
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--decor-hd="):
			decor_hd = a.trim_prefix("--decor-hd=")
	relief_fin_jusqua = CRAN_MAX_PC if hd_par_machine(type_gpu, machine) else -1
	cran_min = 0 if _rd else 2
	var plancher_web: int = 4  # PWA : départ au réglage bas (mesuré sur iPad)
	if _web:
		secours_web = clampi(int(JavaScriptBridge.eval("window.__pn_secours||0", true)), 0, 2)
		# la PWA DÉMARRE au cran 4 mais peut REMONTER jusqu'au rendu à 100 %
		# (cran 2) si l'appareil a de la marge — avant, elle restait à 70 %
		# au mieux et le pupitre était illisible (retour d'utilisateur, 09/10/2026)
		cran_min = 2
		if secours_web > 0:
			cran_min = 5 if secours_web == 1 else 6
			plancher_web = cran_min
	var depart: int = maxi(_cran_de_depart(), plancher_web) if (_web and mode == "auto") else _cran_de_depart()
	# --cran=N : cran imposé, sans adaptation (captures de contrôle)
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--cran="):
			depart = int(a.substr(7))
			mode = "high"
			_fige = true      # cran imposé : _evaluer ne touche plus à rien
	_appliquer(depart, "profil de départ")
	_log("[Perf] machine : %s" % _resume_machine())


## Décor HD (relief fin et pack) : carte dédiée oui ; puce intégrée seulement avec 16 Go de mémoire
## et 8 fils (le 5700G du père : oui, en anneaux allégés) ; rendu logiciel jamais. « oui » / « non »
## du joueur l'emportent (sauf rendu logiciel).
static func hd_par_machine(t: String, m: Dictionary) -> bool:
	if decor_hd == "non" or t == "logiciel":
		return false
	if decor_hd == "oui":
		return true
	# sans écran (bancs) : relief à 25 m, sauf --relief-fin (ReliefFin.voulu) — comme avant
	if DisplayServer.get_name() == "headless":
		return false
	if t == "dedie" or t == "apple" or t == "inconnu":
		return true
	if t == "integre":
		# (16 Go physiques moins la réserve de la puce graphique : ~14-15 Go vus)
		return float(m.get("ram_go", 0.0)) >= 13.0 and int(m.get("coeurs", 0)) >= 8
	return false


func set_mode(p_mode: String) -> void:
	if p_mode == mode or not p_mode in ["auto", "high", "medium", "low"]:
		return
	mode = p_mode
	_echecs.clear()
	_appliquer(_cran_de_depart(), "réglage « %s »" % mode)


# --- Détection -----------------------------------------------------------

func _detecter() -> Dictionary:
	var mem: Dictionary = OS.get_memory_info()
	var ram_go: float = float(mem.get("physical", 0)) / 1.0e9
	var nom: String = RenderingServer.get_video_adapter_name()
	var vendeur: String = RenderingServer.get_video_adapter_vendor()
	var hz: float = DisplayServer.screen_get_refresh_rate()
	if is_nan(hz) or hz <= 0.0:
		hz = 60.0
	return {
		"cpu": OS.get_processor_name(),
		"coeurs": OS.get_processor_count(),
		"ram_go": snappedf(ram_go, 0.1),
		"gpu": nom,
		"fabricant": vendeur,
		"type": _type_gpu(nom, vendeur),
		"rendu": "%s / %s" % [RenderingServer.get_current_rendering_method(),
			RenderingServer.get_current_rendering_driver_name()],
		"ecran": DisplayServer.screen_get_size(),
		"hz": hz,
	}


## dedie / integre / apple / logiciel / inconnu
func _type_gpu(nom: String, vendeur: String) -> String:
	var n: String = (nom + " " + vendeur).to_lower()
	if n.contains("llvmpipe") or n.contains("swiftshader") or n.contains("softpipe") \
			or n.contains("microsoft basic render"):
		return "logiciel"
	if _rd:
		match RenderingServer.get_video_adapter_type():
			RenderingDevice.DEVICE_TYPE_DISCRETE_GPU:
				return "dedie"
			RenderingDevice.DEVICE_TYPE_INTEGRATED_GPU:
				return "apple" if n.contains("apple") else "integre"
			RenderingDevice.DEVICE_TYPE_CPU:
				return "logiciel"
	# OpenGL : le type n'est pas fourni, on le lit dans le nom
	if n.contains("apple"):
		return "apple"
	if n.contains("nvidia") or n.contains("geforce") or n.contains("quadro") \
			or n.contains("radeon rx") or n.contains("radeon pro") or n.contains("arc a"):
		return "dedie"
	if n.contains("intel") or n.contains("radeon(tm) graphics") or n.contains("radeon graphics") \
			or n.contains("vega") or (n.contains("radeon") and n.contains("m graphics")) \
			or n.contains("adreno") or n.contains("mali"):
		return "integre"
	if n.contains("radeon") and (n.ends_with("m") or n.contains("m ")):
		return "integre"      # Radeon 680M / 740M / 780M (APU)
	return "inconnu"


func _cran_de_depart() -> int:
	match mode:
		"high":
			return maxi(0, cran_min)
		"medium":
			return maxi(2, cran_min)
		"low":
			return maxi(4, cran_min)
	var t: String = machine.get("type", "inconnu")
	var c: int = 1
	match t:
		"dedie":
			c = _cran_carte_dediee()
		"apple":
			c = 1
		"integre":
			# (puce intégrée partie au cran 1 : 1 à 20 s par image, rapport du 24/10/2026.
			# Partir bas : le régulateur remonte tout seul s'il reste de la marge.)
			c = 4
		"logiciel":
			c = 5
		_:
			c = 1
	# écran très défini (> 2560 × 1600) : rendu 3D réduit d'office — sauf carte
	# dédiée (relevés du 26/10/2026 : écran 4K + RTX 5070 Ti → cran 3, sans
	# éclairage indirect ni anti-crénelage, pour une carte à 1 ms par image)
	if _ecran_tres_defini() and t != "dedie":
		c = maxi(c, 3)
	return clampi(maxi(c, cran_min), 0, _cran_max())


func _ecran_tres_defini() -> bool:
	var ecran: Vector2i = machine.get("ecran", Vector2i(1920, 1080))
	return ecran.x * ecran.y > 2560 * 1600


## Carte dédiée : sa mémoire vidéo sert d'indice de puissance. 8 Go ou inconnue : tout ; 6 Go : sans
## éclairage indirect, le plus cher des effets ; moins : sans anti-crénelage, et sans halo sur un écran
## très défini. Le régulateur remonte tout seul s'il reste de la marge.
func _cran_carte_dediee() -> int:
	var go: float = _memoire_video_go()
	if go <= 0.0 or go >= 7.5:
		return 0
	# écran très défini : la résolution du rendu d'abord, les effets ensuite (ordre_4k)
	if ordre_4k():
		return 1 if go >= 5.0 else 2
	if go >= 5.0:
		return 3 if _ecran_tres_defini() else 1
	return 4 if _ecran_tres_defini() else 3


func _memoire_video_go() -> float:
	if vram_simulee >= 0.0:
		return vram_simulee
	# bancs : --simuler-vram=6 (GTX 1060 6 Go)
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--simuler-vram="):
			return float(a.substr(15))
	if not ClassDB.class_exists("ReliefHD"):
		return 0.0
	return float(ClassDB.instantiate("ReliefHD").call("memoire_video"))


# --- Application d'un cran ------------------------------------------------

func _appliquer(c: int, pourquoi: String) -> void:
	cran = clampi(maxi(c, cran_min), 0, _cran_max())
	var ce: int = _cran_effets(cran)
	if _env != null and _rd:
		_env.sdfgi_enabled = ce <= 0
		_env.volumetric_fog_enabled = ce <= 2
	if _env != null:
		_env.glow_enabled = ce <= (4 if _web else 3)
	cran_courant = ce
	_appliquer_ips()
	# néons des quais : un sur deux dès le cran 3 (puce intégrée, mesuré le 06/11/2026)
	var st: Node = main.get("stations") as Node if main != null else null
	if not _web and st != null and st.has_method("set_neons_alleges"):
		st.call("set_neons_alleges", ce >= 3)
	for nom_rame in ["cabin", "cabin_ghost"]:
		var rame: Node = main.get(nom_rame) as Node if main != null else null
		if not _web and rame != null and rame.has_method("set_pare_brise_simple"):
			rame.call("set_pare_brise_simple", ce >= 3)
	# dernier cran (PC à carte intégrée) : portées de la PWA, détail minimal
	var rm_loin: Node = main.get("remontees") as Node if main != null else null
	if _env != null and _env.sky != null and _env.sky.sky_material is ShaderMaterial:
		(_env.sky.sky_material as ShaderMaterial).set_shader_parameter("nuages", 0.0 if ce >= 3 or allege else 1.0)
	var reduites: bool = cran >= CRAN_MAX_PC or allege
	if not _web and rm_loin != null and reduites != _portees_reduites:
		_portees_reduites = reduites
		rm_loin.call("set_portees_reduites", reduites)
	var vp: Viewport = main.get_viewport() if main != null else null
	if vp != null:
		if not _web:
			# MSAA ×4 garanti aux crans 0-2 (diagnostic du 08/10/2026 sur le
			# PC du père : « crénelage net au réglage haute ») — on ne se fie
			# plus à la valeur lue sur la fenêtre, on l'impose
			var cran_msaa: int = 1 if _rd else 2
			vp.msaa_3d = maxi(_msaa_origine, Viewport.MSAA_4X) if ce <= cran_msaa else Viewport.MSAA_DISABLED
			# puce intégrée : ×2 suffit (bande passante de la mémoire partagée)
			if ce <= cran_msaa and type_gpu == "integre":
				vp.msaa_3d = Viewport.MSAA_2X
			# sans MSAA : anticrénelage d'écran plutôt que rien (crénelage reproché le 08/10/2026),
			# SMAA en Vulkan, FXAA en OpenGL ; ~0,3-0,5 ms
			# filtrage anisotrope ×4 sur puce intégrée (le projet impose ×8)
			if type_gpu == "integre" and "anisotropic_filtering_level" in vp:
				vp.set("anisotropic_filtering_level", Viewport.ANISOTROPY_4X)
			vp.screen_space_aa = Viewport.SCREEN_SPACE_AA_DISABLED if vp.msaa_3d != Viewport.MSAA_DISABLED \
				else (Viewport.SCREEN_SPACE_AA_SMAA if _rd else Viewport.SCREEN_SPACE_AA_FXAA)
		if _web:
			# jamais plus de ×2 sur le web : le ×4 prenait 60 Mo de tampons à
			# 1671×1167, et il ne s'éteignait à aucun cran
			vp.msaa_3d = Viewport.MSAA_2X if cran <= 5 and secours_web <= 1 else Viewport.MSAA_DISABLED
		var echelle: float = _echelle(cran)
		if echelle < 0.999:
			# FSR 1, et plus FSR 2 : mesuré aux crans 6 et 7, FSR 2 coûtait 50 à 100 % de temps de
			# carte de plus qu'au cran 5, à 100 % de résolution ; bilinéaire en OpenGL
			if _rd:
				vp.scaling_3d_mode = Viewport.SCALING_3D_MODE_FSR
			else:
				vp.scaling_3d_mode = Viewport.SCALING_3D_MODE_BILINEAR
		else:
			vp.scaling_3d_mode = Viewport.SCALING_3D_MODE_BILINEAR
		vp.scaling_3d_scale = echelle
	_t_chauffe = maxf(_t_chauffe, APRES_CHANGEMENT_S)
	_durees.clear()
	_t_fen = 0.0
	_bonnes = 0
	var aa: String = ""
	if vp != null:
		aa = [" ; MSAA –", " ; MSAA ×2", " ; MSAA ×4", " ; MSAA ×8"][clampi(vp.msaa_3d, 0, 3)] \
			+ " ; rendu %d %%" % int(round(vp.scaling_3d_scale * 100.0))
	_log("[Perf] cran %d/%d — %s (%s)%s%s" % [cran, _cran_max(), libelle(cran), pourquoi, aa,
		(" — " + dernier_bilan) if dernier_bilan != "" else ""])
	# le PC l'écrit dans son journal de bord (« c'est super pixélisé » :
	# on veut savoir où en est la 3D)
	if main != null:
		var sr: Node = main.get("state_receiver") as Node
		if sr != null and sr.has_method("envoyer"):
			sr.envoyer({"perf": cran, "perf_max": _cran_max(), "perf_txt": "%s (%s)%s%s" % [
				libelle(cran), pourquoi, aa, (" — " + dernier_bilan) if dernier_bilan != "" else ""]})


## Bancs : mémoire vidéo imposée (Go ; < 0 : lue sur la carte).
var vram_simulee: float = -1.0


## État du décor, pour le relevé (retour d'utilisateur du 20/11/2026 : « mon relief est-il au détail max ? ») :
## relief fin et son pas, pack haute définition, repli du relief fin (ReliefFin.repli), échelle du rendu 3D.
func etat_decor() -> String:
	var rel: Node = main.get("relief") as Node if main != null else null
	var fin: ReliefFin = rel.get("fin") as ReliefFin if rel != null else null
	var t: String = "décor : "
	if fin == null or not fin.pret:
		t += "relief fin non (tuiles à 25 m)"
	else:
		t += "relief fin oui, pas de %s m" % String.num(ReliefFin.PX, 2).trim_suffix("0").trim_suffix("0").trim_suffix(".")
	var niv: int = ReliefFin.niveau_hd() if not _web else 0
	if fin != null and fin.hd:
		t += " ; pack HD oui (niveau %d/2)" % niv
	else:
		t += " ; pack HD non" + (" (pack abîmé)" if ReliefFin.pack_abime else "")
	if fin != null:
		t += " ; repli du relief fin %d/%d%s" % [fin.repli, ReliefFin.REPLI_MAX, " (en cours)" if fin.repli > 0 else ""]
	var vp: Viewport = main.get_viewport() if main != null else null
	if vp != null:
		t += " ; rendu 3D %d %%%s" % [int(round(vp.scaling_3d_scale * 100.0)),
			(" (FSR 1)" if vp.scaling_3d_mode == Viewport.SCALING_3D_MODE_FSR and vp.scaling_3d_scale < 0.999 else "")]
	if ordre_4k():
		t += " ; écran très défini : résolution avant les effets"
	return t


## Écran très défini (plus de 2560×1600) sur carte dédiée, au PC : la résolution du rendu 3D baisse AVANT les
## effets (retour d'utilisateur du 20/11/2026, portable 4K — GTX 1050 Ti Max-Q, écran 4K, parti au cran 5,
## 30 i/s : « garder les effets en 4K »). Sur un tel écran, 85 % puis 70 % (FSR 1) restent plus fins qu'un écran
## 1440p, et coûtent bien moins que l'éclairage indirect ou le MSAA à pleine définition. Crans :
##   0 tout · 1 rendu 85 % · 2 rendu 70 % · 3 + sans éclairage indirect · 4 + SMAA · 5 + sans brouillard ·
##   6 + sans halo · 7 + 30 i/s, remontées proches.
## Les écrans ≤ 2560×1600 gardent l'ordre et la règle « jamais sous 85 % avant le cran 6 » ; une carte puissante
## reste au cran 0, à 100 %.
func ordre_4k() -> bool:
	return not _web and type_gpu == "dedie" and _ecran_tres_defini()


## Cran des effets (échelle de l'ordre habituel) au cran `c` : en ordre_4k, les deux premiers crans ne touchent
## que la résolution. Lu pour les effets, les néons, les pare-brise, la cadence, et publié (cran_courant).
func _cran_effets(c: int) -> int:
	if ordre_4k():
		return [0, 0, 0, 1, 2, 3, 4, 5][clampi(c, 0, 7)]
	return c


## Cadence verrouillée à 30 i/s au cran `c`.
func _ips_30(c: int) -> bool:
	if _web:
		return c >= 6
	return _cran_effets(c) >= 5


## Échelle du rendu 3D au cran `c` : PC jamais sous 85 %, PWA comme mesuré.
func _cran_max() -> int:
	return CRAN_MAX_WEB if _web else CRAN_MAX_PC


func _echelle(c: int) -> float:
	if _web:
		# modes allégés : écran à densité 1,5 (index.html). Même nombre de pixels 3D et même
		# mémoire qu'à 60 % sur l'écran entier, bien plus net (« tout pixelisé », 03/11/2026)
		if secours_web >= 2:
			return 0.8
		if secours_web == 1:
			return 1.0
		return [1.0, 1.0, 1.0, 0.85, 0.75, 0.7, 0.7][c]
	if ordre_4k():
		return [1.0, 0.85, 0.7, 0.7, 0.7, 0.7, 0.7, 0.7][c]
	return [1.0, 1.0, 1.0, 1.0, 1.0, 1.0, 0.85, 0.7][c]


## Ce que fait le cran `c`, en clair (journal, PC).
func libelle(c: int) -> String:
	if _web:
		return ["tout", "sans éclairage indirect", "sans brouillard ni reflets",
			"rendu 85 %", "rendu 75 %", "rendu 70 %, sans halo",
			"30 i/s, sans anti-crénelage"][c]
	if ordre_4k():
		return ["tout", "rendu à 85 %", "rendu à 70 %", "rendu à 70 %, sans éclairage indirect",
			"rendu à 70 %, anti-crénelage léger", "rendu à 70 %, sans brouillard", "rendu à 70 %, sans halo",
			"rendu à 70 %, 30 i/s, remontées proches seulement"][c]
	if _rd:
		return ["tout", "sans éclairage indirect", "anti-crénelage léger (SMAA)",
			"sans brouillard", "sans halo", "30 i/s", "rendu à 85 %",
			"rendu à 70 %, remontées proches seulement"][c]
	return ["tout", "sans éclairage indirect", "sans brouillard ni reflets",
		"sans anti-crénelage", "sans halo", "30 i/s", "rendu à 85 %",
		"rendu à 70 %, remontées proches seulement"][c]


## Plafond d'images par seconde : cran 6 (30 i/s) et retrait de la fenêtre.
var _ips_base: int = 0


func _appliquer_ips() -> void:
	var ips: int = 30 if _ips_30(cran) else 0
	# puce intégrée sur un écran à plus de 60 Hz : 60 i/s au plus (chaleur, ventilateur, mémoire
	# partagée avec le processeur ; au-delà, le gain ne se voit pas sur ce type de machine)
	if ips == 0 and not _web and type_gpu == "integre" and float(machine.get("hz", 60.0)) > 61.0:
		ips = 60
	if _ips_base > 0:
		ips = _ips_base if ips == 0 else mini(ips, _ips_base)
	if _retrait == 2:
		ips = IPS_REDUITE
	elif _retrait == 1:
		ips = IPS_ARRIERE_PLAN if ips == 0 else mini(ips, IPS_ARRIERE_PLAN)
	Engine.max_fps = ips


## (écrit au journal : un arrêt brutal du moteur, code -1073741819, survenu en jeu ou pendant la fermeture ne se
## distinguait pas — la fin du journal ne disait rien de la fermeture)
func _exit_tree() -> void:
	_log("[Perf] fermeture : la scène se défait")


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		_log("[Perf] fermeture demandée (fenêtre)")
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_APPLICATION_FOCUS_IN:
		_verifier_retrait()


## Fenêtre réduite / en arrière-plan (version autonome seulement).
## Bancs de mesure avec fenêtre : pas de bridage quand la fenêtre perd le
## focus (relevés du PC à distance, 26/10/2026 : passe faussée à 20 i/s).
var banc: bool = false


## Vue 3D embarquée dans le PC : c'est le PC qui sait si sa fenêtre est derrière une autre
## application ou réduite (champ « arriere_plan » de l'état, StateReceiver) — avant, rien ne
## bridait la 3D embarquée, qui dessinait plein pot derrière un navigateur.
func set_arriere_plan_pc(oui: bool) -> void:
	if _arriere_plan_pc != oui:
		_arriere_plan_pc = oui
		_verifier_retrait()


var _arriere_plan_pc: bool = false


func _verifier_retrait() -> void:
	if _web or main == null or DisplayServer.get_name() == "headless" or banc:
		return
	var r: int = 0
	if bool(main.get("client_mode")):
		r = 1 if _arriere_plan_pc else 0
	elif DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_MINIMIZED:
		r = 2
	elif not DisplayServer.window_is_focused():
		r = 1
	if r == _retrait:
		return
	_retrait = r
	_appliquer_ips()
	# les images au ralenti ne sont pas des saccades : on reprend les
	# mesures de zéro au retour
	_durees.clear()
	_t_fen = 0.0
	_t_chauffe = maxf(_t_chauffe, APRES_CHANGEMENT_S)
	_log("[Perf] fenêtre %s" % ["au premier plan", "en arrière-plan (%d i/s)" % IPS_ARRIERE_PLAN,
		"réduite (%d i/s)" % IPS_REDUITE][r])


# --- Mesure en direct -------------------------------------------------------

## Premier nœud servi à chaque image : top de départ du chrono des scripts.
class _DebutImage extends Node:
	var t_us: int = 0
	var t_phys_us: int = 0
	var phys_ms: float = 0.0
	var t_fin_us: int = 0       # fin des scripts de l'image précédente (posé par le PerfManager)
	var apres_ms: float = 0.0   # de cette fin au début de l'image suivante : dessin, synchro, attente
	# Découpe de « après » : fin de l'arbre (transformations envoyées, appels différés), dessin, puis hors de l'image
	# (plafond d'images par seconde, son, entrées). Le dessin contient l'attente de la carte et de l'écran.
	var t_avant_us: int = 0     # début du dessin
	var t_apres_us: int = 0     # fin du dessin
	var arbre_ms: float = 0.0
	var dessin_ms: float = 0.0
	var hors_ms: float = 0.0
	var t_image_us: int = 0     # début de l'image (premier pas de physique, sinon les scripts)
	var image_ms: float = 0.0   # d'un début d'image au suivant : la cadence réelle

	func _ready() -> void:
		process_priority = -PRIORITE_CHRONO
		process_physics_priority = -PRIORITE_CHRONO
		RenderingServer.frame_pre_draw.connect(_avant_dessin)
		RenderingServer.frame_post_draw.connect(_apres_dessin)

	func _avant_dessin() -> void:
		t_avant_us = Time.get_ticks_usec()

	func _apres_dessin() -> void:
		t_apres_us = Time.get_ticks_usec()

	func _physics_process(_delta: float) -> void:
		if t_phys_us == 0:
			t_phys_us = Time.get_ticks_usec()

	func _process(_delta: float) -> void:
		t_us = Time.get_ticks_usec()
		# physique de CETTE image : du premier pas au début des scripts. Le moniteur
		# du moteur donne le maximum de la dernière seconde : un seul pas lent de
		# 30 ms comptait pour 60 images (relevé 4K, 03/11/2026)
		phys_ms = float(t_us - t_phys_us) / 1000.0 if t_phys_us != 0 else 0.0
		var debut: int = t_phys_us if t_phys_us != 0 else t_us
		apres_ms = float(debut - t_fin_us) / 1000.0 if t_fin_us != 0 else 0.0
		# (image non dessinée — sans écran, fenêtre réduite — : tout « après » est hors de l'image)
		var dessinee: bool = t_fin_us != 0 and t_avant_us >= t_fin_us and t_apres_us >= t_avant_us
		arbre_ms = float(t_avant_us - t_fin_us) / 1000.0 if dessinee else 0.0
		dessin_ms = float(t_apres_us - t_avant_us) / 1000.0 if dessinee else 0.0
		hors_ms = float(debut - t_apres_us) / 1000.0 if dessinee else apres_ms
		image_ms = float(debut - t_image_us) / 1000.0 if t_image_us != 0 else 0.0
		t_image_us = debut
		t_phys_us = 0


## Travail réel du fil principal sur cette image : scripts + physique.
## TIME_PROCESS englobe aussi le dessin et l'attente de l'écran : à 60 Hz, il
## vaut au moins 16 ms quoi qu'il arrive. Le régulateur y voyait un fil saturé :
## une RTX 5070 Ti restait au détail 2 (relevé F10 du 01/11/2026 : « principal »
## 17,4 ms pour une image de 16,67 ms), le retour exigeant moins de 8,3 ms.
func _travail_ms() -> float:
	if _debut_image == null or _debut_image.t_us == 0:
		return float(Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS)) * 1000.0
	return float(Time.get_ticks_usec() - _debut_image.t_us) / 1000.0 + _debut_image.phys_ms


func _process(delta: float) -> void:
	if Prof.actif:
		var t0_prof: int = Time.get_ticks_usec()
		_process_corps(delta)
		Prof.ajouter("perf_manager", t0_prof)
	else:
		_process_corps(delta)


var _pip_prec: Array = []
var _t_etat_web: float = 0.0
var _portees_reduites: bool = false


## État lu par la page pour le rapport de perte du contexte WebGL : on ne peut
## plus rien demander au moteur une fois le contexte perdu.
func _publier_etat_web() -> void:
	var p := Performance
	var etat: String = "cran %d secours %d skieur %s video %.0f tex %.0f tampons %.0f Mo noeuds %d objets %d appels %d" % [
		cran, secours_web, str(main.get("mode_skieur")),
		p.get_monitor(p.RENDER_VIDEO_MEM_USED) / 1048576.0,
		p.get_monitor(p.RENDER_TEXTURE_MEM_USED) / 1048576.0,
		p.get_monitor(p.RENDER_BUFFER_MEM_USED) / 1048576.0,
		p.get_monitor(p.OBJECT_NODE_COUNT),
		p.get_monitor(p.RENDER_TOTAL_OBJECTS_IN_FRAME),
		p.get_monitor(p.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)]
	JavaScriptBridge.eval("window.__pn_etat='%s'" % etat, true)


func _process_corps(delta: float) -> void:
	if main == null:
		return
	if _web:
		_t_etat_web -= delta
		if _t_etat_web <= 0.0:
			_t_etat_web = 2.0
			_publier_etat_web()
	var t_us: int = Time.get_ticks_usec()
	if _debut_image != null:
		_debut_image.t_fin_us = t_us
	if _t_prec_us == 0:
		_t_prec_us = t_us
		return
	# (de début d'image à début d'image : mesurée d'une fin de scripts à la suivante, une cadence parfaitement régulière
	# à 30 i/s se lisait 26 ms puis 40 ms dès que les scripts duraient 4 puis 11 ms — relevé du 26/12/2026)
	var dt: float = float(t_us - _t_prec_us) / 1.0e6
	if _debut_image != null and _debut_image.image_ms > 0.0:
		dt = _debut_image.image_ms / 1000.0
	_t_prec_us = t_us
	# image de plus d'une seconde : la 3D a calé. Embarquée sous Windows, sa
	# fenêtre est l'enfant de celle du simulateur, qui peut caler avec elle →
	# on l'écrit, heure comprise, pour la croiser avec les rapports de gel
	# pipelines de rendu compilés depuis l'image précédente (premier affichage
	# d'un matériau ou d'un format de maillage) : de quoi dire si un gel vient
	# du rendu ou du jeu
	var pip: Array = []
	for m in [Performance.PIPELINE_COMPILATIONS_MESH, Performance.PIPELINE_COMPILATIONS_SURFACE,
			Performance.PIPELINE_COMPILATIONS_DRAW, Performance.PIPELINE_COMPILATIONS_SPECIALIZATION]:
		pip.append(int(Performance.get_monitor(m)))
	if dt > 1.0:
		# (découpage de cette image-là. TIME_PROCESS, écrit ici jusqu'au 28/12/2026, est le maximum publié une fois par
		# seconde : au moment d'écrire, il ne contenait pas encore l'image longue — 80 ms annoncées pour 8,6 s)
		var m_i: Array = [_debut_image.arbre_ms, _debut_image.dessin_ms, _debut_image.hors_ms] if _debut_image != null else [0.0, 0.0, 0.0]
		var dp: Array = []
		for k in range(pip.size()):
			dp.append(pip[k] - (int(_pip_prec[k]) if k < _pip_prec.size() else 0))
		_log("[Gel3D] image de %.1f s, finie à %s — pipelines compilés : maillage %d, surface %d, dessin %d, spécialisation %d ; physique et scripts %.0f ms, fin de l'arbre %.0f ms, dessin %.0f ms, hors de l'image %.0f ms" % [
			dt, Time.get_time_string_from_system(), dp[0], dp[1], dp[2], dp[3],
			dt * 1000.0 - m_i[0] - m_i[1] - m_i[2], m_i[0], m_i[1], m_i[2]])
	_pip_prec = pip
	_horloge += dt
	_t_retrait += dt
	if _t_retrait >= 1.0:
		_t_retrait = 0.0
		_verifier_retrait()
	if _retrait != 0:
		return
	if _t_chauffe > 0.0:
		_t_chauffe -= dt
		return
	_durees.append(dt)
	_t_princ.append(_travail_ms())
	# (une image sur quatre : avec un fil de rendu séparé, chaque lecture le
	# synchronise — relevés du PC du 26/10/2026)
	if _mesure_gpu and Engine.get_process_frames() % 4 == 0:
		_t_rendu.append(RenderingServer.viewport_get_measured_render_time_cpu(_vp_rid) + RenderingServer.get_frame_setup_time_cpu())
		_t_gpu.append(RenderingServer.viewport_get_measured_render_time_gpu(_vp_rid))
	if _debut_image != null:
		_t_arbre.append(_debut_image.arbre_ms)
	_releve_image(dt)
	_t_fen += dt
	if _t_fen < FENETRE_S:
		return
	_evaluer()
	_durees.clear()
	_t_princ.clear()
	_t_rendu.clear()
	_t_gpu.clear()
	_t_arbre.clear()
	_t_fen = 0.0


## Au-delà de cette part du temps d'une image, un poste (carte graphique ou processeur) peut être la cause d'images
## en retard. En deçà, il finit à l'heure : les à-coups viennent d'ailleurs (chargement, construction, disque).
const PART_LIMITE: float = 0.8


## Le coupable d'une fenêtre lente. `princ` : scripts, physique et fin de l'arbre ; `rendu` : préparation du dessin sur
## le même fil ; `gpu` : la carte (0 : pas mesurée) ; `budget` : durée visée d'une image. Tous en ms.
##   "gpu" : la carte ne finit pas à temps ; "principal" / "rendu" : le processeur (le plus lourd des deux postes) ;
##   "attente" : ni l'un ni l'autre n'est chargé — baisser la qualité n'y changerait rien.
## (Avant le 27/12/2026 : sans mesure de la carte, toujours « gpu », même pour 60 ms de scripts ; et avec, le plus grand
## des trois dès la moitié du budget — une carte à 11 ms sur 16,7 payait pour les à-coups d'une construction.)
static func coupable(princ: float, rendu: float, gpu: float, budget: float, dessine: bool = true) -> String:
	var cpu: float = princ + rendu
	var limite: float = PART_LIMITE * budget
	var cpu_dit: String = "rendu" if rendu > princ else "principal"
	if gpu <= 0.0:
		if cpu >= limite:
			return cpu_dit
		# (carte sans mesure, processeur à l'aise : c'est elle ; rien n'est dessiné : ce n'est pas elle)
		return "gpu" if dessine else "attente"
	if gpu >= limite and gpu >= cpu:
		return "gpu"
	if cpu >= limite:
		return cpu_dit
	return "attente"


func _evaluer() -> void:
	var n: int = _durees.size()
	if n < 10:
		return
	var cible_ips: float = 30.0 if _ips_30(cran) else minf(60.0, machine.get("hz", 60.0))
	var budget: float = 1.0 / cible_ips
	var tri: PackedFloat32Array = _durees.duplicate()
	tri.sort()
	var ips: float = float(n) / _t_fen
	var p99: float = tri[mini(n - 1, int(n * 0.99))]
	var acoups: int = 0
	for d in _durees:
		if d >= 1.9 * budget:
			acoups += 1
	var taux: float = float(acoups) / float(n)
	# les trois chronomètres, au 90e centile de la fenêtre (les pointes comptent)
	var princ_ms: float = _p90(_t_princ) + _p90(_t_arbre)
	var rendu_ms: float = _p90(_t_rendu)
	var gpu_ms: float = _p90(_t_gpu)
	var b_ms: float = budget * 1000.0
	dernier_bilan = "%.0f i/s, à-coups %.1f %%, 1 %% pires %.0f ms — principal %.1f / rendu %.1f / GPU %.1f ms" % [
		ips, taux * 100.0, p99 * 1000.0, princ_ms, rendu_ms, gpu_ms]
	if _fige:
		return
	# mémoire vidéo presque pleine (budget du système, Windows) : on allège avant le débordement,
	# qui ne se voit pas en saccades mais en images de plusieurs secondes (24/10/2026, Vega 8)
	if _memoire_saturee():
		var fin_m: ReliefFin = main.get("relief").fin if main != null and main.get("relief") != null else null
		if fin_m != null and fin_m.hd and fin_m.baisser_repli():
			_log("[Perf] mémoire vidéo à %.1f / %.1f Go : décor HD allégé" % [_vram[1], _vram[0]])
		elif cran < _cran_max():
			_appliquer(cran + 1, "mémoire vidéo %.1f / %.1f Go" % [_vram[1], _vram[0]])
		return
	var mauvais: bool = ips < 0.83 * cible_ips or taux > 0.03 or p99 > 3.0 * budget
	var rm: Node = main.get("remontees") if main != null else null
	if mauvais:
		_bonnes = 0
		cause = coupable(princ_ms, rendu_ms, gpu_ms, b_ms, DisplayServer.get_name() != "headless")
		dernier_bilan += " → " + cause
		match cause:
			"gpu":
				# les effets d'abord. La forêt et le détail du pack en dernier : mesurés sur vues fixes,
				# 0 à 7 % du temps de la carte, contre 36 à 48 % pour le seul cran 1, et les trois
				# étapes retardaient de 16 s le premier gain
				var fin_hd: ReliefFin = main.get("relief").fin if main != null and main.get("relief") != null else null
				# le cran verrouillé à 30 i/s seulement en vraie lenteur : 45-49 i/s réguliers y
				# faisaient tomber (audit du 14/11/2026) — sinon on allège le décor HD
				var vers_30: bool = _ips_30(cran + 1)
				var vraie_lenteur: bool = ips < 40.0 or taux > 0.05
				if vers_30 and not vraie_lenteur:
					if fin_hd != null and fin_hd.hd and fin_hd.baisser_repli():
						_t_chauffe = maxf(_t_chauffe, APRES_CHANGEMENT_S)
				elif cran < _cran_max():
					if _cran_avant_montee >= 0 and _horloge - _derniere_montee_t < 20.0:
						_echecs[cran] = _horloge + ECHEC_INTERDIT_S
						_cran_avant_montee = -1
					_appliquer(cran + 1, "saccades, carte graphique")
				elif fin_hd != null and fin_hd.hd and fin_hd.baisser_repli():
					_t_chauffe = maxf(_t_chauffe, APRES_CHANGEMENT_S)
			"rendu", "principal":
				# moins d'objets à trier et à simuler ; le détail au minimum, les
				# effets (jamais le plafond à 30 i/s ni la résolution : sans effet ici)
				# (jamais les effets : la carte graphique n'y est pour rien — relevés
				# du PC du 26/10/2026 : cran 4 « sans halo » pour un GPU à 0,6 ms)
				if rm != null and int(rm.get("niveau_detail")) < 2:
					rm.call("set_niveau_detail", int(rm.get("niveau_detail")) + 1)
					_log("[Perf] remontées : détail %d/2 (saccades, fil %s)" % [int(rm.get("niveau_detail")), cause])
					_t_chauffe = maxf(_t_chauffe, APRES_CHANGEMENT_S)
		return
	var bon: bool = ips >= 0.95 * cible_ips and taux < 0.005
	if not bon:
		_bonnes = 0
		return
	_bonnes += 1
	if _bonnes < MONTEE_BONNES_FENETRES:
		return
	# marge durable : d'abord rendre le détail des remontées (si les deux fils
	# du processeur ont de la marge), ensuite seulement remettre un effet
	if rm != null and int(rm.get("niveau_detail")) > 0 and gpu_ms > 0.0 \
			and princ_ms < 0.5 * b_ms and rendu_ms < 0.5 * b_ms:
		rm.call("set_niveau_detail", int(rm.get("niveau_detail")) - 1)
		_log("[Perf] remontées : détail %d/2 (marge)" % int(rm.get("niveau_detail")))
		_bonnes = 0
		_t_chauffe = maxf(_t_chauffe, APRES_CHANGEMENT_S)
		return
	if cran <= cran_min and not _repli_a_rendre():
		return
	# marge réelle : sans temps GPU, on exige deux fois plus de patience
	if gpu_ms > 0.0:
		if gpu_ms > 0.55 * budget * 1000.0:
			return
	elif _bonnes < 2 * MONTEE_BONNES_FENETRES:
		return
	if _repli_a_rendre():
		(main.get("relief").fin as ReliefFin).monter_repli()
		_bonnes = 0
		_t_chauffe = maxf(_t_chauffe, APRES_CHANGEMENT_S)
		return
	var vise: int = cran - 1
	if _echecs.get(vise, -1.0) > _horloge:
		return
	# mode choisi au menu : on revient jusqu'à lui, jamais au-delà
	if mode != "auto" and vise < _cran_de_depart():
		return
	_cran_avant_montee = cran
	_derniere_montee_t = _horloge
	_appliquer(vise, "marge")


var _vram: PackedFloat32Array = PackedFloat32Array([0.0, 0.0])
var _t_vram: float = -100.0


## Toutes les 10 s : usage au-delà de 92 % du budget accordé par le système.
func _memoire_saturee() -> bool:
	if _web or not ClassDB.class_has_method("ReliefHD", "budget_video"):
		return false
	if _horloge - _t_vram >= 10.0:
		_t_vram = _horloge
		_vram = ClassDB.instantiate("ReliefHD").call("budget_video")
	return _vram.size() == 2 and _vram[0] > 0.5 and _vram[1] > 0.92 * _vram[0]


func _repli_a_rendre() -> bool:
	var r: Object = main.get("relief") if main != null else null
	if r == null or r.get("fin") == null:
		return false
	return int((r.get("fin") as ReliefFin).repli) > 0


func _p90(a: PackedFloat32Array) -> float:
	if a.is_empty():
		return 0.0
	var t: PackedFloat32Array = a.duplicate()
	t.sort()
	return t[mini(t.size() - 1, int(t.size() * 0.9))]


# --- relevé en jeu --------------------------------------------------------------
## Touche F10 : une minute d'enregistrement, image par image (les quatre temps,
## appels de dessin, objets, primitives, cran, détail, position du skieur),
## en CSV dans le dossier utilisateur + un résumé dans le journal — pour
## dimensionner les optimisations sur des chiffres réels (26/10/2026).
const RELEVE_S: float = 60.0
var _rel: PackedStringArray = PackedStringArray()
var _rel_t: float = -1.0


## Relevé en cours ? (le bouton MESURE l'affiche)
func releve_en_cours() -> bool:
	return _rel_t >= 0.0


## Relevé automatique, sans rien afficher, pour les machines où personne ne pensera à appuyer sur F10 :
## une minute après un délai tiré au sort, pour tomber sur des moments différents. Le pupitre le demande
## (au plus 5 par version, un par situation et par séance), et seulement si l'utilisateur a accepté
## l'envoi des rapports. Appelé une fois par seconde.
var _auto_situation: String = ""
var _auto_vue: String = ""
var _auto_delai_ms: int = 0
var _auto_ecoule_ms: int = 0
var _auto_t_prec: int = 0
const RELEVE_AUTO_MIN_MS: int = 30000
const RELEVE_AUTO_MAX_MS: int = 240000


func essai_releve_auto(voulues: Array) -> void:
	if _rel_t >= 0.0 or _retrait != 0 or main == null:
		return
	var r: Object = main.get("relief")
	if r == null or not bool(r.get("pret")):
		return
	var vue: String = "skieur" if bool(main.get("mode_skieur")) else "rame"
	var now: int = Time.get_ticks_msec()
	if not voulues.has(vue) or vue != _auto_vue:
		_auto_vue = vue if voulues.has(vue) else ""
		_auto_ecoule_ms = 0
		_auto_t_prec = now
		_auto_delai_ms = randi_range(RELEVE_AUTO_MIN_MS, RELEVE_AUTO_MAX_MS)
		return
	# (vue cachée, pause : plus d'appels, le délai attend ; il ne reprend pas d'un coup au retour)
	if now - _auto_t_prec < 3000:
		_auto_ecoule_ms += now - _auto_t_prec
	_auto_t_prec = now
	if _auto_ecoule_ms >= _auto_delai_ms:
		_auto_situation = vue
		_auto_vue = ""
		releve()


## Vue cachée, pause, fenêtre réduite, ou plus rien à relever : un relevé automatique en cours ne
## mesurerait rien d'utile. Annulé sans rien envoyer, il repartira plus tard.
func releve_auto_suspendu() -> void:
	if _rel_t >= 0.0 and _auto_situation != "":
		_annuler_releve_auto()


func _annuler_releve_auto() -> void:
	_rel_t = -1.0
	_auto_situation = ""
	_auto_vue = ""
	Prof.actif = false
	_rel = PackedStringArray()


func releve() -> void:
	if _rel_t >= 0.0:
		if _auto_situation == "":
			_finir_releve()
			return
		# F10 pendant un relevé automatique : celui-ci est abandonné en silence, le vrai démarre
		_annuler_releve_auto()
	_rel_t = 0.0
	Prof.t.clear()
	Prof.actif = true
	_regul = MesureRegularite.new()
	_regul.hz = maxf(float(machine.get("hz", 60.0)), 30.0)
	_regul.synchro = not _web and DisplayServer.window_get_vsync_mode() != DisplayServer.VSYNC_DISABLED
	# moteur : physique, objets physiques, sons qui jouent (relevés de l'iPad du
	# 27/10/2026 : nos scripts 5 ms sur 37, le reste dans le moteur)
	_moteur = {"phys": 0.0, "n": 0, "actifs": 0, "paires": 0, "sons": 0.0, "n_sons": 0, "noeuds": 0}
	# (recherche étalée sur les images : d'un coup, sur 60 000 nœuds, elle faussait le début du relevé)
	_lecteurs = []
	_a_parcourir = [get_tree().root]
	_rel = PackedStringArray(["t_s;image_ms;principal_ms;rendu_ms;gpu_ms;appels;objets;primitives;cran;detail;x;y;z;construit;physique_ms;apres_ms;arbre_ms;dessin_ms;hors_image_ms"])
	_log("[Relevé] enregistrement %d s…" % int(RELEVE_S))
	if _auto_situation == "" and main != null and main.has_method("_flash"):
		main.call("_flash", "Relevé de fluidité : %d s — skiez, prenez une remontée…" % int(RELEVE_S))


## Régularité du défilement sous les skis pendant le relevé.
const MesureRegularite = preload("res://scripts/regularite.gd")
var _regul: MesureRegularite = null


func _noter_regularite(sk: Node3D, dt: float) -> void:
	var cam: Camera3D = get_viewport().get_camera_3d()
	if sk == null or not sk.get("actif") or cam == null or not (sk.get("_v_ski") is Vector3):
		_regul.couper()
		return
	_regul.noter(cam.global_transform, cam.fov, float(get_viewport().get_visible_rect().size.y), sk.global_position,
		sk.get("_v_ski"), dt, Time.get_ticks_usec())


var _moteur: Dictionary = {}
var _lecteurs: Array = []


## Image lente pendant un relevé : ce qui l'a occupée, pour chercher sans deviner.
func _noter_pic(dt: float) -> void:
	var pr: float = float(_t_princ[_t_princ.size() - 1]) if not _t_princ.is_empty() else 0.0
	var ph: float = _debut_image.phys_ms if _debut_image != null else 0.0
	var ap: float = _debut_image.apres_ms if _debut_image != null else 0.0
	if _rel_t > 0.2 and (dt > 0.025 or pr - ph > 12.0 or ph > 12.0 or ap > 25.0):
		var cles: Array = Prof.image.keys()
		cles.sort_custom(func(a: Variant, b: Variant) -> bool: return int(Prof.image[a]) > int(Prof.image[b]))
		var haut: PackedStringArray = PackedStringArray()
		for k in cles.slice(0, 4):
			haut.append("%s %.1f" % [k, float(Prof.image[k]) / 1000.0])
		_log("[Pic] t=%.2f image %.1f ; scripts %.1f, physique %.1f, après %.1f (arbre %.1f, dessin et attente de la carte %.1f, plafond et reste %.1f) ; %s ; étape %s ; physique : %d actifs, %d paires" % [
			_rel_t, dt * 1000.0, pr - ph, ph, ap, _debut_image.arbre_ms if _debut_image != null else 0.0,
			_debut_image.dessin_ms if _debut_image != null else 0.0, _debut_image.hors_ms if _debut_image != null else 0.0, ", ".join(haut), LigneRemontee.derniere_etape(),
			PhysicsServer3D.get_process_info(PhysicsServer3D.INFO_ACTIVE_OBJECTS), PhysicsServer3D.get_process_info(PhysicsServer3D.INFO_COLLISION_PAIRS)])
	Prof.image.clear()


var _a_parcourir: Array = []


func _parcourir_lecteurs() -> void:
	var t0: int = Time.get_ticks_usec()
	while not _a_parcourir.is_empty() and Time.get_ticks_usec() - t0 < 300:
		var n: Node = _a_parcourir.pop_back()
		if not is_instance_valid(n):
			continue
		if n is AudioStreamPlayer or n is AudioStreamPlayer3D:
			_lecteurs.append(n)
		_a_parcourir.append_array(n.get_children())


func _releve_image(dt: float) -> void:
	if _rel_t < 0.0:
		return
	_parcourir_lecteurs()
	_noter_pic(dt)
	_rel_t += dt
	_moteur["phys"] = float(_moteur["phys"]) + (_debut_image.phys_ms if _debut_image != null else 0.0)
	_moteur["n"] = int(_moteur["n"]) + 1
	_moteur["actifs"] = maxi(int(_moteur["actifs"]), int(Performance.get_monitor(Performance.PHYSICS_3D_ACTIVE_OBJECTS)))
	_moteur["paires"] = maxi(int(_moteur["paires"]), int(Performance.get_monitor(Performance.PHYSICS_3D_COLLISION_PAIRS)))
	_moteur["noeuds"] = maxi(int(_moteur["noeuds"]), int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT)))
	if int(_moteur["n"]) % 15 == 0:
		var nj: int = 0
		for l in _lecteurs:
			if is_instance_valid(l) and bool(l.get("playing")):
				nj += 1
		_moteur["sons"] = float(_moteur["sons"]) + nj
		_moteur["n_sons"] = int(_moteur["n_sons"]) + 1
	var sk: Node3D = main.get("skieur") as Node3D if main != null else null
	_noter_regularite(sk, dt)
	var p: Vector3 = sk.global_position if sk != null and sk.get("actif") else Vector3.ZERO
	var rm: Node = main.get("remontees") if main != null else null
	var ec: Node = rm.get("_en_cours") if rm != null else null
	_rel.append("%.3f;%.2f;%.2f;%.2f;%.2f;%d;%d;%d;%d;%d;%.0f;%.0f;%.0f;%s;%.2f;%.2f;%.2f;%.2f;%.2f" % [
		_rel_t, dt * 1000.0, _t_princ[_t_princ.size() - 1] if not _t_princ.is_empty() else 0.0,
		_t_rendu[_t_rendu.size() - 1] if not _t_rendu.is_empty() else 0.0,
		_t_gpu[_t_gpu.size() - 1] if not _t_gpu.is_empty() else 0.0,
		Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME),
		Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME),
		Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME),
		cran, int(rm.get("niveau_detail")) if rm != null else 0, p.x, p.y, p.z,
		str(ec.name) if ec != null else "", _debut_image.phys_ms if _debut_image != null else 0.0, _debut_image.apres_ms if _debut_image != null else 0.0,
		_debut_image.arbre_ms if _debut_image != null else 0.0, _debut_image.dessin_ms if _debut_image != null else 0.0,
		_debut_image.hors_ms if _debut_image != null else 0.0])
	if _rel_t >= RELEVE_S:
		_finir_releve()


func _finir_releve() -> void:
	var n: int = _rel.size() - 1
	var duree_rel: float = minf(_rel_t, RELEVE_S)
	_rel_t = -1.0
	Prof.actif = false
	if n < 10:
		_auto_situation = ""
		return
	var cols: Dictionary = {"image": [], "principal": [], "rendu": [], "gpu": [], "appels": [], "objets": [], "arbre": [], "dessin": [], "hors image": []}
	for k in range(1, _rel.size()):
		var c: PackedStringArray = _rel[k].split(";")
		cols["image"].append(float(c[1]))
		cols["principal"].append(float(c[2]))
		cols["rendu"].append(float(c[3]))
		cols["gpu"].append(float(c[4]))
		cols["appels"].append(float(c[5]))
		cols["objets"].append(float(c[6]))
		cols["arbre"].append(float(c[16]))
		cols["dessin"].append(float(c[17]))
		cols["hors image"].append(float(c[18]))
	var horo: String = Time.get_datetime_string_from_system().replace(":", "").replace("-", "").replace("T", "_")
	var base: String = "user://releve_perf_%s" % horo
	var f: FileAccess = FileAccess.open(base + ".csv", FileAccess.WRITE)
	if f != null:
		f.store_string("\n".join(_rel))
	var r: PackedStringArray = PackedStringArray()
	# durée réelle : un relevé arrêté par F10 au bout de 2 s se disait « en 60 s »
	r.append("Relevé de fluidité — %s — %d images en %.1f s" % [_resume_machine(), n, duree_rel])
	r.append("cran %d/%d — %s" % [cran, _cran_max(), libelle(cran)])
	r.append(etat_decor())
	r.append("noyau C++ des remontées : %s" % ("oui" if ClassDB.class_exists("NoyauRemontee") else "non (GDScript)"))
	for nom in ["image", "principal", "rendu", "gpu", "arbre", "dessin", "hors image"]:
		var a: Array = cols[nom]
		a.sort()
		var moy: float = 0.0
		for x in a:
			moy += x
		r.append("  %-10s moy %6.2f · médiane %6.2f · p95 %6.2f · p99 %6.2f · max %6.1f ms" % [
			nom, moy / a.size(), a[a.size() / 2], a[int(a.size() * 0.95)], a[int(a.size() * 0.99)], a[a.size() - 1]])
	if Engine.max_fps > 0:
		r.append("  cadence plafonnée à %d i/s : « hors image » est surtout de l'attente" % Engine.max_fps)
	var ap: Array = cols["appels"]
	ap.sort()
	var ob: Array = cols["objets"]
	ob.sort()
	r.append("  appels de dessin : médiane %d · max %d ; objets : médiane %d · max %d" % [
		ap[ap.size() / 2], ap[ap.size() - 1], ob[ob.size() / 2], ob[ob.size() - 1]])
	var nm: int = maxi(1, int(_moteur.get("n", 1)))
	r.append("  moteur : physique %.2f ms par image · objets physiques actifs %d, paires %d · sons qui jouent %.1f (sur %d) · nœuds %d" % [
		float(_moteur.get("phys", 0.0)) / nm, int(_moteur.get("actifs", 0)), int(_moteur.get("paires", 0)),
		float(_moteur.get("sons", 0.0)) / maxi(1, int(_moteur.get("n_sons", 1))), _lecteurs.size(), int(_moteur.get("noeuds", 0))])
	# temps par système (enveloppes des _process : voir Prof), ms par image
	var sys: Array = Prof.t.keys()
	sys.sort_custom(func(a, b): return Prof.t[a] > Prof.t[b])
	var somme: float = 0.0
	r.append("  par système (ms par image, fil principal) :")
	for k in sys:
		var ms: float = float(Prof.t[k]) / 1000.0 / n
		somme += ms
		if ms >= 0.05:
			r.append("    %-26s %6.2f" % [k, ms])
	var img: Array = cols["image"]
	var moy_img: float = 0.0
	for x in img:
		moy_img += x
	moy_img /= maxf(1.0, img.size())
	r.append("    %-26s %6.2f   (physique, rendu, moteur : image moyenne − scripts)" % ["(reste)", moy_img - somme])
	r.append(_regul.texte())
	var fr: FileAccess = FileAccess.open(base + ".txt", FileAccess.WRITE)
	if fr != null:
		fr.store_string("\n".join(r))
	for l in r:
		_log("[Relevé] " + l)
	_log("[Relevé] fichiers : %s" % ProjectSettings.globalize_path(base + ".csv"))
	_envoyer_releve(r)


## Un banc (moteur lancé avec un script, -s) garde le sien : au point de collecte, ses descentes rejouées passaient pour des
## parties. `--envoyer-releve` : l'envoyer quand même.
static func envoi_permis() -> bool:
	return Engine.get_main_loop().get_script() == null or "--envoyer-releve" in OS.get_cmdline_user_args()


## Le relevé part au point de collecte des rapports (celui des erreurs de la
## PWA : plafonné, rangé hors du site, une alerte au NAS) — sur l'iPad on ne
## peut pas récupérer un fichier du dossier utilisateur (demande d'un
## utilisateur, 26/10/2026 : « ajoute le bouton »). Le résumé, et les images
## lentes (> 25 ms) image par image : tout tient sous 256 Kio.
## L'adresse vient du fichier de réglages des serveurs (Serveurs) ; sans elle le relevé reste sur la machine.
func _envoyer_releve(r: PackedStringArray) -> void:
	if not envoi_permis():
		_log("[Relevé] banc : pas d'envoi au point de collecte (--envoyer-releve pour l'envoyer)")
		return
	var lentes: PackedStringArray = PackedStringArray([_rel[0]])
	for k in range(1, _rel.size()):
		if float(_rel[k].split(";")[1]) > 25.0 and lentes.size() < 1500:
			lentes.append(_rel[k])
	var ua: String = ""
	if _web:
		ua = str(JavaScriptBridge.eval("navigator.userAgent", true))
	var rapport: Dictionary = {
		"genre": "releve_perf",
		"version": PNConstants.VERSION_APP,
		"poste": ("PWA " if _web else "PC ") + str(machine.get("gpu", "?")),
		"os": OS.get_name() + ((" — " + ua) if ua != "" else ""),
		"resume": "\n".join(r.slice(2, 11)),
		"releve": "\n".join(r),
		"images_lentes": "\n".join(lentes),
	}
	var auto: String = _auto_situation
	_auto_situation = ""
	if auto != "":
		rapport["releve_auto"] = auto
	var corps: String = JSON.stringify(rapport)
	if corps.length() > 250000:
		rapport["images_lentes"] = "\n".join(lentes.slice(0, 400))
		corps = JSON.stringify(rapport)
	if auto != "":
		_poster_releve(corps, func(code: int) -> void:
			if _envoye(code) and main != null and main.get("state_receiver") != null:
				main.state_receiver.envoyer({"releve_auto_fait": auto}))
		return
	# (demandé par l'utilisateur : gardé sur la machine tant qu'il n'est pas parti)
	var garde: String = A_ENVOYER + "%d.json" % int(Time.get_unix_time_from_system())
	var f: FileAccess = FileAccess.open(garde, FileAccess.WRITE)
	if f != null:
		f.store_string(corps)
		f.close()
	_poster_releve(corps, func(code: int) -> void: _apres_envoi(code, garde, true))


const A_ENVOYER: String = "user://releve_a_envoyer_"
const RELEVES_GARDES: int = 5              # au plus, les plus récents
const ESSAI_SUIVANT_S: float = 180.0
const ESSAIS_MAX: int = 5                  # par lancement du jeu
var _essais: int = 0
var _essai_prevu: bool = false


static func _envoye(code: int) -> bool:
	return code >= 200 and code < 300


## `fin` reçoit le code de la réponse : 0, pas de réponse ; −1, aucune adresse réglée.
func _poster_releve(corps: String, fin: Callable) -> void:
	var collecte: String = Serveurs.adresse("collecte")
	if collecte == "":
		fin.call(-1)
		return
	var req: HTTPRequest = HTTPRequest.new()
	add_child(req)
	req.timeout = 20.0
	req.body_size_limit = 65536          # (seul le code de la réponse sert : son corps n'est pas gardé au-delà)
	req.request_completed.connect(func(_res: int, code: int, _h: PackedStringArray, _b: PackedByteArray) -> void:
		req.queue_free()
		_log("[Relevé] envoi au point de collecte : %s (%d)" % ["fait" if _envoye(code) else "échec", code])
		fin.call(code))
	var en_tetes: PackedStringArray = PackedStringArray([
		"Content-Type: application/json",
		"X-App: %s/%s" % ["funiculaire-pwa" if _web else "funiculaire-pc", PNConstants.VERSION_APP]])
	if req.request(collecte, en_tetes, HTTPClient.METHOD_POST, corps) != OK:
		req.queue_free()
		fin.call(0)


## Relevé parti : effacé de la file. Sinon il y reste, un nouvel essai est prévu, et le message le dit.
func _apres_envoi(code: int, garde: String, dire: bool) -> void:
	var msg: String = "Relevé de fluidité envoyé — merci !"
	if _envoye(code):
		DirAccess.remove_absolute(garde)
	elif code == -1:
		msg = "Relevé PAS envoyé : cette version n'a pas d'adresse d'envoi. Il est gardé sur cette machine"
	elif _essais >= ESSAIS_MAX:
		msg = "Relevé PAS envoyé : gardé, nouvel essai au prochain lancement"
	else:
		msg = "Relevé PAS envoyé (%s) : gardé, nouvel essai dans %d min" % ["pas de réponse" if code == 0 else "erreur %d" % code, int(ESSAI_SUIVANT_S / 60.0)]
		_prevoir_essai(ESSAI_SUIVANT_S)
	_log("[Relevé] " + msg)
	if dire and main != null and main.has_method("_flash"):
		main.call("_flash", msg)


## Relevés en attente, du plus ancien au plus récent.
func _releves_gardes() -> PackedStringArray:
	var l: PackedStringArray = PackedStringArray()
	for f in DirAccess.get_files_at("user://"):
		if ("user://" + f).begins_with(A_ENVOYER) and f.ends_with(".json"):
			l.append("user://" + f)
	l.sort()
	while l.size() > RELEVES_GARDES:
		DirAccess.remove_absolute(l[0])
		l.remove_at(0)
	return l


func _prevoir_essai(dans_s: float) -> void:
	if not envoi_permis() or _essai_prevu or _essais >= ESSAIS_MAX or main == null or not main.is_inside_tree():
		return
	_essai_prevu = true
	main.get_tree().create_timer(dans_s).timeout.connect(_renvoyer_gardes)


## Un relevé gardé à la fois ; le suivant dès que celui-ci est parti.
func _renvoyer_gardes() -> void:
	_essai_prevu = false
	var l: PackedStringArray = _releves_gardes()
	if l.is_empty() or Serveurs.adresse("collecte") == "":
		return
	if _rel_t >= 0.0:
		_prevoir_essai(ESSAI_SUIVANT_S)          # (relevé en cours : rien ne doit le fausser)
		return
	_essais += 1
	var garde: String = l[0]
	_poster_releve(FileAccess.get_file_as_string(garde), func(code: int) -> void:
		_apres_envoi(code, garde, _envoye(code))
		if _envoye(code) and l.size() > 1:
			_essais = 0
			_prevoir_essai(5.0))


func _resume_machine() -> String:
	# le navigateur ne donne ni le nom du processeur ni la mémoire
	var cpu: String = str(machine.get("cpu", ""))
	var ram: float = float(machine.get("ram_go", 0.0))
	return "%s, %d cœurs, %s — %s (%s) — %s — écran %dx%d @ %.0f Hz → mode %s" % [
		cpu if cpu != "" else "processeur ?", machine.get("coeurs", 0),
		("%.1f Go" % ram) if ram > 0.0 else "mémoire ?",
		machine.get("gpu", "?"), machine.get("type", "?"), machine.get("rendu", "?"),
		machine.get("ecran", Vector2i.ZERO).x, machine.get("ecran", Vector2i.ZERO).y,
		machine.get("hz", 60.0), mode]


func resume() -> String:
	return "%s ; cran %d/%d ; %s" % [_resume_machine(), cran, _cran_max(), dernier_bilan]


# stderr : c'est le seul canal que le sim PC recueille (journal du viewer)
func _log(msg: String) -> void:
	printerr(msg)
