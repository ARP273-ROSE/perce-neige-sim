## Dameuse pilotée par le joueur (16/12/2026). Près d'une dameuse (en marche ou arrêtée), AGIR (E, bouton DAMEUSE)
## fait monter au poste de conduite ; de nouveau, on en descend et elle reste arrêtée là.
##   Conduite sur chenilles, braquage par différentiel : mode simplifié (Z/S avancer-reculer, Q/D braquer ; joystick
##   tactile) ou à deux leviers (B : Z/S = chenille gauche, flèches haut/bas = chenille droite). Vitesse vraie (le long
##   de la pente, descente comprise) plafonnée : V_JOUEUR_AV, Dameuses.V_TREUIL treuillée, V_JOUEUR_AR en arrière.
##   La nuit, la dameuse au travail la plus proche s'arrête pour le joueur à pied (Dameuses._retenir) ; on monte
##   quand elle est arrêtée. Piques (DAMEUSE_*, PiquesNuit) : heurts, montée refusée, pente, outils, phares.
##   Pentes (ESTIMÉ) : 33° sans treuil, 45° treuillée ; au-delà, les chenilles patinent. Le châssis suit le relief :
##   plan des six points de contact des chenilles, relevé pour qu'aucun ne s'enfonce.
##   L lame, F fraise (levées ou baissées, en marche ou à l'arrêt), T treuil (ancrage le plus proche : celui d'une
##   autre dameuse, sinon en amont sur la piste, sinon en amont dans la plus grande pente), G gyrophare, H phares,
##   V / CAMÉRA : poste de conduite ou vue en orbite (glisser, molette, pincement).
##   Fraise baissée en marche : trace damée (velours) derrière elle.
## Le corps du modèle 3D est découpé ici, à la volée, en caisse, lame et fraise (rien n'est changé au modèle) ; avec le
## modèle articulé (DameuseArticulee, hors dépôt public), toutes ses pièces mobiles bougent : lame posée sur le relief,
## ailes, fraise, volets, arbre, vérins, roues et crampons à la vitesse vraie de chaque chenille, tambour, portes.
## Pas de synchronisation réseau : chez les autres joueurs, seul le personnage se déplace.
class_name DameusePilote
extends Node

const ACC: float = 2.5                     # m/s² par chenille : 0 → 40 km/h en 4,4 s (ESTIMÉ, choix de jeu)
## Plafonds du joueur : CHOIX DE JEU (retour d'essai du 19/12/2026 : « 21 km/h c'est trop lent ») — 40 km/h en avant,
## 15 en arrière ; treuillée, Dameuses.V_TREUIL (câble). Les dameuses de l'IA restent à la valeur réelle (Dameuses.V_AV).
const V_JOUEUR_AV: float = 40.0 / 3.6
const V_JOUEUR_AR: float = 15.0 / 3.6
const VOIE: float = 2.56                   # entraxe des chenilles (2 × Dameuses.CH_X)
const W_MAX: float = 0.75                  # rad/s
const PENTE_LIBRE: float = 33.0            # ° ESTIMÉ, sans treuil
const PENTE_TREUIL: float = 45.0           # ° ESTIMÉ, treuillée
const RAMPE: float = 4.0                   # ° : les chenilles perdent l'adhérence sur les derniers degrés
const DIST_MONTER: float = 6.0             # m de la caisse (bouton DAMEUSE visible et montée possible)
const OEIL := Vector3(0.0, 2.47, -1.70)    # poste de conduite (repère de la dameuse) ESTIMÉ
const LUMIERE_CABINE := Vector3(0.0, 2.85, -1.55)
const DESCENTE := Vector3(-3.3, 0.0, -1.2) # on descend côté gauche
const CONTACTS: Array = [-1.9, 0.0, 1.9]   # z des points de contact (chenilles à x = ±CH_X)
const Z_LAME: float = -2.95
const Z_FRAISE: float = 2.75
const PIVOT_LAME := Vector3(0.0, 0.85, -2.7)
const PIVOT_FRAISE := Vector3(0.0, 0.95, 2.6)
const TRACE_MAX: int = 700
const TRACE_PAS: float = 1.5
## Dameuses garées le jour (ESTIMÉ) : en bas des pistes, une aire par zone (au moins ZONE m entre deux), deux engins
## côte à côte, à l'écart de la piste ; dessinées à moins de Dameuses.RETRAIT de la caméra.
const ZONE: float = 2500.0
const ZONES_MAX: int = 12
const ECART_PISTE: float = 16.0
const ENTRE_GAREES: float = 7.5
## Boîte de heurt du décor (bâtiments, gares, pylônes : CollisionsJeu.COUCHE_DECOR), de 0,8 m au-dessus des chenilles
## (le relief et les bosses n'arrêtent pas) jusqu'au haut de l'engin, flèche du treuil comprise (3,56 m mesurés), et une
## garde de 0,44 m (ESTIMÉ) : sous le carénage d'une gare (3,9 m au Bollin) passent les sièges et le bâti de poulie,
## la dameuse n'y entre pas (elle le traversait quand la boîte s'arrêtait à 3,0 m).
const BOITE := Vector3(5.0, 3.2, 8.4)
const H_CHOC: float = 0.8                   # bas de la boîte au-dessus des chenilles

var main: Node = null
var a_bord: bool = false
var e: Dictionary = {}                     # l'engin de Dameuses piloté (ou le dernier)
var leviers: bool = false
var lame_levee: bool = true
var fraise_levee: bool = true
var gyro: bool = true
var phares: bool = true
var vg: float = 0.0                        # vitesses des chenilles (m/s)
var vd: float = 0.0
var vitesse: float = 0.0                   # m/s, horizontale, signée
var vitesse_vraie: float = 0.0             # m/s, le long de la pente (plafonnée)
var derniere_pique: String = ""            # (banc) clé de la dernière pique dite
var piques_voulues: Array = []             # (banc) clés des piques déclenchées (dites ou non)
var _piques_t: Dictionary = {}             # clé → ms de la dernière
const PIQUE_REPOS_MS: int = 45000          # une même pique de dameuse pas avant 45 s
var _t_patine: float = 0.0
var _t_fraise_ar: float = 0.0
var _t_phares: float = 0.0
var pente_long: float = 0.0                # ° nez en haut > 0
var devers: float = 0.0
var patine: bool = false
var penetration_max: float = 0.0           # (banc) m : point de contact le plus enfoncé, dernière image
var ecart_min: float = 0.0                 # (banc) m : point de contact le plus proche du sol
var _yaw: float = 0.0
var _pos: Vector3 = Vector3.ZERO
var _lame_h: float = 1.0
var _fraise_h: float = 1.0
var _av_g: float = 0.0
var _av_d: float = 0.0
var _cam: Camera3D = null
var _pp_avant: bool = false
var _pp_prec: bool = true
var _yaw0: float = 0.0
var _dist0: float = 5.0
var _t_cable: float = 0.0
var _b_monter: Button = null
var _b_outils: Array = []
var _caches: Array = []
var _t_ui: float = 0.0
var _trace: MeshInstance3D = null
var _quads: Array = []
var _bord_prec: Array = []
var _d_trace: float = 0.0
var _mat_trace: ShaderMaterial = null
var bloque: bool = false                   # heurté un obstacle du décor à la dernière image
var _places: Array = []                    # [Vector2, cap] des dameuses garées
var _places_faites: bool = false
var _t_garees: float = 0.0
var _distantes: Dictionary = {}            # id du joueur → engin dessiné (dameuse pilotée par un autre)
var _forme: BoxShape3D = null
var _lum: OmniLight3D = null
var _lev: Array = [0.0, 0.0]               # curseurs tactiles des deux leviers (−1..1)
var _doigts_lev: Array = [-1, -1]
var _curseurs: Array = []
var _b_leviers: Button = null

static var _corps_seul: ArrayMesh = null
static var _m_lame: ArrayMesh = null
static var _m_fraise: ArrayMesh = null
static var _mat_noir: StandardMaterial3D = null
static var _mat_dos_phare: StandardMaterial3D = null
const OEIL_DESSINE := Vector3(0.0, 2.45, -0.80)   # poste de la dameuse dessinée (sans le modèle 3D)


static func oeil() -> Vector3:
	return OEIL_DESSINE if Dameuses.procedurale else OEIL
static var _mat_vitre_int: StandardMaterial3D = null


func preparer(m: Node) -> void:
	main = m
	name = "DameusePilote"
	_cam = Camera3D.new()
	_cam.name = "CameraDameuse"
	_cam.near = 0.05
	_cam.far = 60000.0
	add_child(_cam)


func _dm() -> Dameuses:
	return main.get("dameuses") if main != null else null


func _skieur() -> SkieurJoueur:
	return main.get("skieur") if main != null else null


# --- maillages : caisse, lame et fraise séparées ------------------------------------------------------------------

static func _decouper() -> void:
	if _corps_seul != null:
		return
	var src: ArrayMesh = Dameuses.modele()
	var sts: Array = [SurfaceTool.new(), SurfaceTool.new(), SurfaceTool.new()]
	var meshes: Array = [ArrayMesh.new(), ArrayMesh.new(), ArrayMesh.new()]
	for k in range(src.get_surface_count()):
		var arr: Array = src.surface_get_arrays(k)
		var mat: Material = src.surface_get_material(k)
		var vs: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		var ns: PackedVector3Array = arr[Mesh.ARRAY_NORMAL] if arr[Mesh.ARRAY_NORMAL] != null else PackedVector3Array()
		var uv: PackedVector2Array = arr[Mesh.ARRAY_TEX_UV] if arr[Mesh.ARRAY_TEX_UV] != null else PackedVector2Array()
		var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX] if arr[Mesh.ARRAY_INDEX] != null else PackedInt32Array()
		if idx.is_empty():
			idx.resize(vs.size())
			for q in range(vs.size()):
				idx[q] = q
		# (tableaux compacts : copiés à la lecture dans un Array, d'où trois variables)
		var t0 := PackedInt32Array()
		var t1 := PackedInt32Array()
		var t2 := PackedInt32Array()
		for t in range(0, idx.size(), 3):
			var c: Vector3 = (vs[idx[t]] + vs[idx[t + 1]] + vs[idx[t + 2]]) / 3.0
			var tri := PackedInt32Array([idx[t], idx[t + 1], idx[t + 2]])
			if c.y < (1.5 if Dameuses.procedurale else 1.3) and c.z < (-2.6 if Dameuses.procedurale else Z_LAME):
				t1.append_array(tri)
			elif c.y < (1.0 if Dameuses.procedurale else 1.3) and c.z > (2.15 if Dameuses.procedurale else Z_FRAISE):
				t2.append_array(tri)
			else:
				t0.append_array(tri)
		var parts: Array = [t0, t1, t2]
		for p2 in range(3):
			var ip: PackedInt32Array = parts[p2]
			if ip.is_empty():
				continue
			# sommets réindexés (seulement ceux de la pièce)
			var remap: Dictionary = {}
			var v2 := PackedVector3Array()
			var n2 := PackedVector3Array()
			var u2 := PackedVector2Array()
			var i2 := PackedInt32Array()
			var off: Vector3 = [Vector3.ZERO, PIVOT_LAME, PIVOT_FRAISE][p2]
			for j in ip:
				if not remap.has(j):
					remap[j] = v2.size()
					v2.append(vs[j] - off)
					if not ns.is_empty():
						n2.append(ns[j])
					if not uv.is_empty():
						u2.append(uv[j])
				i2.append(remap[j])
			var a2: Array = []
			a2.resize(Mesh.ARRAY_MAX)
			a2[Mesh.ARRAY_VERTEX] = v2
			if not n2.is_empty():
				a2[Mesh.ARRAY_NORMAL] = n2
			if not u2.is_empty():
				a2[Mesh.ARRAY_TEX_UV] = u2
			a2[Mesh.ARRAY_INDEX] = i2
			var am: ArrayMesh = meshes[p2]
			am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a2)
			am.surface_set_material(am.get_surface_count() - 1, mat)
	_corps_seul = meshes[0]
	_m_lame = meshes[1]
	_m_fraise = meshes[2]
	_mat_noir = StandardMaterial3D.new()
	_mat_noir.albedo_color = Color(0.12, 0.10, 0.08)
	_mat_noir.roughness = 0.4
	_mat_dos_phare = StandardMaterial3D.new()
	_mat_dos_phare.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_mat_dos_phare.albedo_color = Color(0.025, 0.025, 0.03)
	# vitres vues du poste : teintées, transparentes
	_mat_vitre_int = StandardMaterial3D.new()
	_mat_vitre_int.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_mat_vitre_int.albedo_color = Color(0.55, 0.62, 0.68, 0.12)
	_mat_vitre_int.roughness = 0.05
	_mat_vitre_int.metallic = 0.3
	_mat_vitre_int.cull_mode = BaseMaterial3D.CULL_DISABLED


static func _genre(m: Material) -> String:
	if m is ShaderMaterial:
		return "gyro"
	if m is StandardMaterial3D:
		var s: StandardMaterial3D = m
		if s.shading_mode == BaseMaterial3D.SHADING_MODE_UNSHADED:
			return "phare"
		if s.emission_enabled and s.roughness < 0.1:
			return "vitre"
	return ""


## Chenilles et galets du piloté : défilent selon la vitesse de CHAQUE chenille (et non à vitesse fixe).
static var _sh_chenille: Shader = null
static var _sh_roue: Shader = null


func _equiper_train(tr: MeshInstance3D) -> void:
	if _sh_chenille == null:
		_sh_chenille = Shader.new()
		_sh_chenille.code = """shader_type spatial;
render_mode cull_disabled;
uniform float avance_g = 0.0;
uniform float avance_d = 0.0;
uniform float flou = 0.0;
varying float av;
void vertex() {
	av = VERTEX.x < 0.0 ? avance_g : avance_d;
}
void fragment() {
	float k = fract((UV.x - av) / 0.30);
	float barre = smoothstep(0.0, 0.03, k) * (1.0 - smoothstep(0.42, 0.45, k));
	barre = mix(barre, 0.42, flou) * step(0.08, UV.y) * step(UV.y, 0.92);
	ALBEDO = mix(vec3(0.035, 0.035, 0.04), vec3(0.42, 0.43, 0.45), barre);
	ROUGHNESS = mix(0.92, 0.45, barre);
	METALLIC = 0.7 * barre;
}
"""
		_sh_roue = Shader.new()
		_sh_roue.code = """shader_type spatial;
uniform float avance_g = 0.0;
uniform float avance_d = 0.0;
uniform vec3 couleur : source_color = vec3(0.1);
uniform float metal = 0.0;
void vertex() {
	float th = -(VERTEX.x < 0.0 ? avance_g : avance_d) / max(UV.x, 0.05);
	float c = cos(th);
	float s = sin(th);
	vec2 p = vec2(VERTEX.z - UV2.x, VERTEX.y - UV2.y);
	VERTEX.y = UV2.y + p.y * c - p.x * s;
	VERTEX.z = UV2.x + p.y * s + p.x * c;
	vec2 n = vec2(NORMAL.z, NORMAL.y);
	NORMAL.y = n.y * c - n.x * s;
	NORMAL.z = n.y * s + n.x * c;
}
void fragment() {
	ALBEDO = couleur;
	ROUGHNESS = 0.5;
	METALLIC = metal;
}
"""
	var m: Mesh = tr.mesh
	for k in range(m.get_surface_count()):
		var sm: ShaderMaterial = m.surface_get_material(k) as ShaderMaterial
		if sm == null:
			continue
		var n := ShaderMaterial.new()
		if sm.shader.code.contains("crampons"):
			n.shader = _sh_chenille
		else:
			n.shader = _sh_roue
			n.set_shader_parameter("couleur", sm.get_shader_parameter("couleur"))
			n.set_shader_parameter("metal", sm.get_shader_parameter("metal"))
		tr.set_surface_override_material(k, n)


## L'engin piloté reçoit sa caisse découpée, sa lame et sa fraise mobiles (une fois).
func _equiper(en: Dictionary) -> void:
	if en.has("lame"):
		return
	_decouper()
	var racine: Node3D = en["noeud"]
	var mi: MeshInstance3D = en["corps"]
	if DameuseArticulee.disponible():
		var art: Dictionary = DameuseArticulee.construire(racine, mi)
		en["art"] = art
		en["art_etat"] = {}
		en["lame"] = art["n"]["lame_bati"]
		en["fraise"] = art["n"]["fraise_bati"]
		var tr0: MeshInstance3D = racine.get_node_or_null("Train")
		if tr0 != null:
			tr0.visible = false                 # chenilles et roues du modèle
		en["pilote"] = true
		_poser_outils(en, float(en.get("lame_h", 1.0)), float(en.get("fraise_h", 1.0)))
		return
	mi.mesh = _corps_seul
	for nom in ["lame", "fraise"]:
		var piv := Node3D.new()
		piv.name = nom.capitalize()
		piv.position = PIVOT_LAME if nom == "lame" else PIVOT_FRAISE
		racine.add_child(piv)
		var mo := MeshInstance3D.new()
		mo.mesh = _m_lame if nom == "lame" else _m_fraise
		mo.layers = mi.layers
		mo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		piv.add_child(mo)
		en[nom] = piv
	var tr: MeshInstance3D = racine.get_node_or_null("Train")
	if tr != null:
		_equiper_train(tr)
		en["train"] = tr
	en["pilote"] = true
	_poser_outils(en, float(en.get("lame_h", 1.0)), float(en.get("fraise_h", 1.0)))


static func _poser_outils(en: Dictionary, lh: float, fh: float) -> void:
	if en.has("art"):
		var et: Dictionary = en["art_etat"]
		et["lame_h"] = lh
		et["fraise_h"] = fh
		DameuseArticulee.animer(en["art"], et)
		et["dt"] = 0.0
		return
	(en["lame"] as Node3D).transform = Transform3D(Basis(Vector3.RIGHT, deg_to_rad(-8.0) * lh),
		PIVOT_LAME + Vector3(0.0, 0.45 * lh, 0.0))
	(en["fraise"] as Node3D).transform = Transform3D(Basis(Vector3.RIGHT, deg_to_rad(-13.0) * fh), PIVOT_FRAISE)


# --- monter, descendre --------------------------------------------------------------------------------------------

## Dameuse à portée du joueur à pied (ou {}).
func dameuse_proche() -> Dictionary:
	var dm: Dameuses = _dm()
	var sk: SkieurJoueur = _skieur()
	if dm == null or sk == null or a_bord or sk.embarque or sk.sur_echelle():
		return {}
	var best: Dictionary = {}
	var dmin: float = DIST_MONTER
	for en in dm.engins + dm.garees:
		var racine: Node3D = en["noeud"]
		if not is_instance_valid(racine) or bool(en.get("prise", false)):
			continue
		var l: Vector3 = racine.global_transform.affine_inverse() * sk.global_position
		var dx: float = maxf(absf(l.x) - Dameuses.DEMI_LARG, 0.0)
		var dz: float = maxf(absf(l.z) - Dameuses.DEMI_LONG, 0.0)
		var d: float = Vector2(dx, dz).length()
		if d < dmin and absf(l.y - 1.0) < 3.5:
			dmin = d
			best = en
	return best


func peut_monter() -> bool:
	return not dameuse_proche().is_empty()


func monter(en: Dictionary = {}) -> bool:
	if en.is_empty():
		en = dameuse_proche()
	var sk: SkieurJoueur = _skieur()
	if en.is_empty() or sk == null:
		return false
	var dm0: Dameuses = _dm()
	if dm0 != null and en in dm0.engins and not bool(en.get("pilote", false)) and not Dameuses.arretee(en):
		if bool(en.get("treuil", false)):
			_msg("Treuil tendu : attendez qu'elle s'arrête", 2.5)
			_pique("DAMEUSE_TREUIL_TENDU")
		else:
			_msg("Dameuse en manœuvre : attendez qu'elle s'arrête", 2.5)
			_pique("DAMEUSE_EN_MANOEUVRE")
		return false
	var autre: String = pilote_distant_pres((en["noeud"] as Node3D).global_position)
	if autre != "":
		_msg("Déjà pilotée par " + autre, 3.0)
		return false
	if sk.chausse and main.has_method("basculer_ski"):
		main.basculer_ski()                    # déchausser (les skis vont dans la cabine)
	if not e.is_empty():
		e["lame_h"] = _lame_h
		e["fraise_h"] = _fraise_h
	e = en
	_equiper(e)
	e["t_porte"] = 0.0
	_lame_h = float(e.get("lame_h", 1.0))
	_fraise_h = float(e.get("fraise_h", 1.0))
	gyro = true
	phares = true
	var son: AudioStreamPlayer3D = e["son"]
	if not son.playing:
		son.play()
	a_bord = true
	e["a_bord"] = true
	var racine: Node3D = e["noeud"]
	_pos = racine.global_position
	var bz: Vector3 = racine.global_basis.z
	_yaw = atan2(bz.x, bz.z)
	# leviers au neutre : elle s'arrête, en marche ou non
	vg = 0.0
	vd = 0.0
	lame_levee = _lame_h > 0.5
	fraise_levee = _fraise_h > 0.5
	sk.lever()
	sk.embarque = true
	sk.velocity = Vector3.ZERO
	sk.visible = false
	_pp_avant = sk.premiere_personne
	sk.premiere_personne = true
	_pp_prec = true
	_yaw0 = sk.cam_yaw
	sk.cam_pitch = -0.12
	_dist0 = sk.cam_dist
	_cam.make_current()
	_regler_vitres()
	_msg("Aux commandes de la dameuse — Z/S Q/D, L lame, F fraise, T treuil, G gyrophare, H phares, E descendre", 5.0)
	return true


func descendre() -> void:
	if not a_bord:
		return
	a_bord = false
	if not e.is_empty():
		e["a_bord"] = false
		e["t_porte"] = 0.0
	if _lum != null:
		_lum.visible = false
	vg = 0.0
	vd = 0.0
	vitesse = 0.0
	var sk: SkieurJoueur = _skieur()
	var racine: Node3D = e["noeud"] if not e.is_empty() else null
	if sk != null:
		var p: Vector3 = sk.global_position
		if racine != null and is_instance_valid(racine):
			p = racine.global_transform * DESCENTE
			var r: ReliefBuilder = main.get("relief")
			if r != null:
				p.y = r.hauteur_sol(p.x, p.z) + 0.05
		sk.embarque = false
		sk.velocity = Vector3.ZERO
		sk._poser_sans_balayage(p)
		sk.dernier_sol = p
		sk.visible = true
		sk.premiere_personne = _pp_avant
		sk.cam_yaw = _yaw
		sk.cam_dist = _dist0
		sk.entree = Vector2.ZERO
		sk.camera.make_current()
	if racine != null and is_instance_valid(racine):
		(e["son"] as AudioStreamPlayer3D).pitch_scale = 0.75      # au ralenti
	_regler_vitres()
	for b in _caches:
		if is_instance_valid(b):
			(b as Control).visible = true
	_caches.clear()
	var cs: CommandesSkieur = main.get("commandes_skieur")
	if cs != null:
		cs.set_info("")
	_msg("Descendu de la dameuse", 2.0)


# --- commandes ----------------------------------------------------------------------------------------------------

## Touche pendant la conduite : rend vrai si elle est prise.
func touche(kc: int) -> bool:
	if not a_bord:
		return false
	match kc:
		KEY_L:
			commande("lame")
		KEY_F:
			commande("fraise")
		KEY_T:
			commande("treuil")
		KEY_G:
			commande("gyro")
		KEY_H:
			commande("phares")
		KEY_B:
			commande("leviers")
		KEY_V:
			# (V passe déjà par le funiculaire quand la station en a un : CommandesSkieur.basculer_vue)
			if bool(main.get("avec_funiculaire")) and is_instance_valid(main.get("funi")):
				return false
			var cs: CommandesSkieur = main.get("commandes_skieur")
			if cs != null:
				cs.basculer_vue()
		_:
			return false
	return true


func commande(nom: String) -> String:
	var t: String = ""
	match nom:
		"lame":
			lame_levee = not lame_levee
			if not lame_levee and absf(vitesse_vraie) > 3.5:
				_pique("DAMEUSE_OUTILS")       # lame baissée lancée à pleine vitesse
			t = "Lame levée" if lame_levee else "Lame baissée"
		"fraise":
			fraise_levee = not fraise_levee
			if not fraise_levee and vitesse < -0.3:
				_pique("DAMEUSE_OUTILS")       # fraise baissée en marche arrière
			t = "Fraise levée" if fraise_levee else "Fraise baissée"
		"treuil":
			t = basculer_treuil()
		"gyro":
			gyro = not gyro
			t = "Gyrophare allumé" if gyro else "Gyrophare éteint"
		"phares":
			phares = not phares
			t = "Phares allumés" if phares else "Phares éteints"
		"leviers":
			leviers = not leviers
			t = "Deux leviers : Z/S chenille gauche, flèches haut/bas chenille droite" if leviers \
				else "Conduite simplifiée : Z/S avancer, reculer ; Q/D braquer"
	_appliquer_feux()
	_msg(t, 2.5)
	return t


## Pique de dameuse (PNQuips, clé DAMEUSE_*) : pas deux fois la même avant PIQUE_REPOS_MS, et l'écart commun des piques.
func _pique(cle: String) -> void:
	var now: int = Time.get_ticks_msec()
	if now - int(_piques_t.get(cle, -10000000)) < PIQUE_REPOS_MS:
		return
	piques_voulues.append(cle)
	var cs: CommandesSkieur = main.get("commandes_skieur") if main != null else null
	if cs == null:
		return
	var ch: Variant = main.get("challenge")
	var lang: String = String(ch.lang) if ch != null else "fr"
	if cs.pique(PNQuips.pique(cle, lang), 6.0):
		_piques_t[cle] = now
		derniere_pique = cle


func _msg(t: String, d: float) -> void:
	var cs: CommandesSkieur = main.get("commandes_skieur") if main != null else null
	if cs != null and t != "":
		cs.message(t, d)


func _appliquer_feux() -> void:
	if e.is_empty() or not is_instance_valid(e["noeud"]):
		return
	_feux(e, gyro, phares)
	# vus du poste, les deux phares du capot (x ±1,0, y 2,0, z −2,8 du modèle) montraient leur verre blanc, sans
	# ombrage, comme deux carrés blancs en bas du pare-brise : de dedans, on n'en voit que le dos, sombre — et sans
	# ombrage lui aussi (un dos ombré, collé contre le projecteur du phare, en recevait toute la lumière : blanc encore)
	var sk: SkieurJoueur = _skieur()
	if a_bord and sk != null and sk.premiere_personne:
		for mi in _mis(e):
			for k in range(mi.mesh.get_surface_count()):
				if _genre(mi.mesh.surface_get_material(k)) == "phare":
					mi.set_surface_override_material(k, _mat_dos_phare)


static func _feux(en: Dictionary, gyro: bool, phares: bool) -> void:
	en["phares_off"] = not phares
	en["gyro"] = gyro
	for mi in _mis(en):
		var m: Mesh = mi.mesh
		for k in range(m.get_surface_count()):
			var g: String = _genre(m.surface_get_material(k))
			if g == "gyro":
				mi.set_surface_override_material(k, null if gyro else _mat_noir)
			elif g == "phare":
				mi.set_surface_override_material(k, null if phares else _mat_noir)


## Maillages de l'engin qui portent ses matières (caisse, et pièces du modèle articulé : portes vitrées…).
static func _mis(en: Dictionary) -> Array:
	var l: Array = [en["corps"]]
	if en.has("art"):
		l.append_array(en["art"]["mis"])
	return l


## Vitres transparentes vues du poste ; éclairées (d'origine) de dehors.
func _regler_vitres() -> void:
	if e.is_empty() or not is_instance_valid(e["noeud"]):
		return
	var sk: SkieurJoueur = _skieur()
	var dedans: bool = a_bord and sk != null and sk.premiere_personne
	for mi in _mis(e):
		var m: Mesh = mi.mesh
		for k in range(m.get_surface_count()):
			if _genre(m.surface_get_material(k)) == "vitre":
				mi.set_surface_override_material(k, _mat_vitre_int if dedans else null)
	_appliquer_feux()


# --- treuil -------------------------------------------------------------------------------------------------------

func basculer_treuil() -> String:
	var dm: Dameuses = _dm()
	if dm == null or e.is_empty():
		return ""
	if bool(e["treuil"]):
		dm._lacher(e)
		return "Treuil décroché"
	var a: Vector3 = ancrage_proche()
	if a == Vector3.INF:
		return "Pas d'ancrage en amont à portée du câble"
	e["ancre"] = a + Vector3(0.0, 1.25, 0.0)
	e["treuil"] = true
	e["lache"] = 0.0
	e["t_cable"] = 0.0
	var am: MeshInstance3D = e["ancre_mi"]
	am.global_transform = Transform3D(Basis.IDENTITY, a)
	am.visible = true
	return "Treuil accroché (%.0f m)" % a.distance_to(_pos)


## Ancrage (au sol) le plus proche, en amont, à moins de CABLE_MAX : celui d'une autre dameuse treuillée, sinon en
## haut de la piste la plus proche, sinon en remontant la plus grande pente. Vector3.INF s'il n'y en a pas.
func ancrage_proche() -> Vector3:
	var dm: Dameuses = _dm()
	var cands: Array = []
	for o in dm.engins:
		if o != e and bool(o["treuil"]):
			cands.append((o["ancre"] as Vector3) - Vector3(0.0, 1.25, 0.0))
	var c: Vector2 = Vector2(_pos.x, _pos.z)
	var ech: Array = dm._echantillons(c, 0.0, 90.0)
	var best_e: Array = []
	var dmin: float = INF
	for x in ech:
		var d: float = (x[2] as Vector2).distance_to(c)
		if d < dmin:
			dmin = d
			best_e = x
	if not best_e.is_empty():
		var i: int = best_e[0]
		var s0: float = best_e[1]
		var sgn: float = 1.0 if dm.pente(i, s0) > 0.0 else -1.0
		var sa: float = s0
		var h_prec: float = dm._h(dm._point(i, s0))
		var dd: float = 0.0
		while dd < Dameuses.CABLE_MAX - 60.0:
			var s2: float = clampf(sa + sgn * 20.0, 0.0, dm._long(i))
			if is_equal_approx(s2, sa):
				break
			var h2: float = dm._h(dm._point(i, s2))
			if h2 < h_prec - 0.5:
				break
			sa = s2
			h_prec = h2
			dd += 20.0
		var qa: Vector2 = dm._point(i, sa)
		cands.append(Vector3(qa.x, dm._h(qa), qa.y))
	# plus grande pente
	var q: Vector2 = c
	var h: float = dm._h(q)
	for k in range(15):
		var gx: float = dm._h(q + Vector2(4, 0)) - dm._h(q - Vector2(4, 0))
		var gz: float = dm._h(q + Vector2(0, 4)) - dm._h(q - Vector2(0, 4))
		var g: Vector2 = Vector2(gx, gz)
		if g.length() < 0.05:
			break
		var q2: Vector2 = q + g.normalized() * 20.0
		var h2b: float = dm._h(q2)
		if h2b < h:
			break
		q = q2
		h = h2b
	cands.append(Vector3(q.x, h, q.y))
	var best: Vector3 = Vector3.INF
	var dbest: float = INF
	for a in cands:
		var av: Vector3 = a
		var dh: float = Vector2(av.x, av.z).distance_to(c)
		if dh < 40.0 or dh > Dameuses.CABLE_MAX or av.y < _pos.y + 5.0:
			continue
		if dh < dbest:
			dbest = dh
			best = av
	return best


# --- conduite -----------------------------------------------------------------------------------------------------

func _process(delta: float) -> void:
	_maj_boutons(delta)
	_maj_pieton()
	_maj_garees(delta)
	_maj_distantes(delta)
	if e.is_empty() or not is_instance_valid(e.get("noeud")):
		if a_bord:
			a_bord = false
			var sk0: SkieurJoueur = _skieur()
			if sk0 != null:
				sk0.embarque = false
				sk0.visible = true
				sk0.camera.make_current()
		e = {}
		return
	var dt: float = minf(delta, 0.25)
	var n_pas: int = ceili(dt / 0.05)          # sous-pas de 0,05 s au plus (à 10 images/s, elle roulait deux fois moins vite)
	var dts: float = dt / float(n_pas)
	_lame_h = move_toward(_lame_h, 1.0 if lame_levee else 0.0, dt / 1.5)
	_fraise_h = move_toward(_fraise_h, 1.0 if fraise_levee else 0.0, dt / 1.8)
	if not e.has("art"):
		_poser_outils(e, _lame_h, _fraise_h)
	e["lame_h"] = _lame_h
	e["fraise_h"] = _fraise_h
	_lumiere_cabine()
	if a_bord:
		if not bool(main.get("mode_skieur")):
			descendre()
			return
		for k in range(n_pas):
			_conduire(dts)
			_av_g += vg * dts
			_av_d += vd * dts
	else:
		for k in range(n_pas):
			vg = move_toward(vg, 0.0, ACC * 2.0 * dts)
			vd = move_toward(vd, 0.0, ACC * 2.0 * dts)
			if absf(vg) + absf(vd) > 0.01:
				_avancer(dts)
			_av_g += vg * dts
			_av_d += vd * dts
	var tr: MeshInstance3D = e.get("train")
	if tr != null:
		for k in range(tr.mesh.get_surface_count()):
			var m: ShaderMaterial = tr.get_surface_override_material(k) as ShaderMaterial
			if m != null:
				m.set_shader_parameter("avance_g", _av_g)
				m.set_shader_parameter("avance_d", _av_d)
				m.set_shader_parameter("flou", Dameuses.flou_crampons(maxf(absf(vg), absf(vd)), delta, 0.30))
	_maj_treuil(dt)
	if e.has("art"):
		_animer_art(e, dt)
	_maj_trace(dt)
	if a_bord:
		_camera()


## Modèle articulé : état de l'image (avance de chaque chenille, relief sous la lame et la fraise, virage, porte,
## câble filé), puis pose des pièces.
var ecart_lame: float = 0.0                # (banc) m : bas de la lame baissée au-dessus du relief (< 0 : dedans)
var ecart_fraise: float = 0.0
var _yaw_prec: float = INF


func _animer_art(en: Dictionary, dt: float) -> void:
	var et: Dictionary = en["art_etat"]
	var racine: Node3D = en["noeud"]
	var xf: Transform3D = racine.global_transform
	var dm: Dameuses = _dm()
	# relief sous les outils, au-dessus du plan des chenilles (repère de la dameuse) : centre et extrémités
	var sol: Callable = func(q: Vector3) -> float:
		var w: Vector3 = xf * q
		return (dm._h(Vector2(w.x, w.z)) - w.y) / maxf(xf.basis.y.normalized().y, 0.3)
	var lg: float = sol.call(Vector3(-1.3, 0.0, -3.75))
	var ld: float = sol.call(Vector3(1.3, 0.0, -3.75))
	var fg: float = sol.call(Vector3(-2.0, 0.0, 3.9))
	var fd: float = sol.call(Vector3(2.0, 0.0, 3.9))
	et["lame_sol"] = maxf(sol.call(Vector3(0.0, 0.0, -3.75)), maxf(lg, ld))
	et["fraise_sol"] = maxf(sol.call(Vector3(0.0, 0.0, 3.9)), maxf(fg, fd))
	et["lame_devers"] = atan((ld - lg) / 2.6)
	et["fraise_devers"] = atan((fd - fg) / 4.0)
	et["lacet"] = 0.0 if _yaw_prec == INF or dt <= 0.0 else wrapf(_yaw - _yaw_prec, -PI, PI) / dt
	_yaw_prec = _yaw
	et["en_marche"] = absf(vitesse) > 0.2
	et["av_g"] = _av_g
	et["av_d"] = _av_d
	en["t_porte"] = float(en.get("t_porte", 9.0)) + dt
	var tp: float = float(en["t_porte"])
	et["porte"] = clampf(minf(tp / 0.6, (2.4 - tp) / 0.6), 0.0, 1.0)
	if bool(en.get("treuil", false)) and en.has("ancre"):
		et["cable"] = (en["fleche"] as Node3D).global_position.distance_to(en["ancre"])
	et["dt"] = dt
	_poser_outils(en, _lame_h, _fraise_h)
	# (banc) bas des outils au-dessus du relief
	var b: Array = DameuseArticulee.bas_outils(en["art"])
	for i in range(2):
		var w2: Vector3 = xf * (b[i] as Vector3)
		var ec: float = w2.y - dm._h(Vector2(w2.x, w2.z))
		if i == 0:
			ecart_lame = ec
		else:
			ecart_fraise = ec


func _commandes() -> Vector2:
	var sk: SkieurJoueur = _skieur()
	if leviers:
		var g: float = float(Input.is_physical_key_pressed(KEY_W)) - float(Input.is_physical_key_pressed(KEY_S))
		var d: float = float(Input.is_physical_key_pressed(KEY_UP)) - float(Input.is_physical_key_pressed(KEY_DOWN))
		return Vector2(clampf(g + float(_lev[0]), -1.0, 1.0), clampf(d + float(_lev[1]), -1.0, 1.0))
	var c: Vector2 = sk._clavier() if sk != null else Vector2.ZERO
	if c.length() == 0.0 and sk != null:
		c = sk.entree
	if commande_banc != Vector2.INF:
		c = commande_banc
	var k: float = 0.45 if absf(c.y) > 0.1 else 0.6
	return Vector2(clampf(c.y + c.x * k, -1.0, 1.0), clampf(c.y - c.x * k, -1.0, 1.0))


## (bancs) commande simplifiée imposée [braquage, avance] ; INF : clavier et joystick.
var commande_banc: Vector2 = Vector2.INF


func _conduire(dt: float) -> void:
	var lv: Vector2 = _commandes()
	vg = move_toward(vg, lv.x * (V_JOUEUR_AV if lv.x >= 0.0 else V_JOUEUR_AR), ACC * dt)
	vd = move_toward(vd, lv.y * (V_JOUEUR_AV if lv.y >= 0.0 else V_JOUEUR_AR), ACC * dt)
	_avancer(dt)
	_piques_conduite(dt)
	var sk: SkieurJoueur = _skieur()
	if sk != null:
		var racine: Node3D = e["noeud"]
		sk.global_position = racine.global_transform * (oeil() - Vector3(0.0, 1.6, 0.0))
		sk.velocity = Vector3.ZERO
	var cs: CommandesSkieur = main.get("commandes_skieur")
	if cs != null:
		cs.set_info("DAMEUSE  %d km/h · %d m · pente %d° · lame %s · fraise %s%s%s" % [roundi(absf(vitesse_vraie) * 3.6), roundi((e["noeud"] as Node3D).global_position.y),
			roundi(absf(pente_long)), "↑" if lame_levee else "↓", "↑" if fraise_levee else "↓",
			" · TREUIL" if bool(e["treuil"]) else "", " · PATINE" if patine else ""])


## Avance d'un pas : chenilles → vitesse et lacet, limite de pente, câble, puis pose sur le relief.
func _avancer(dt: float) -> void:
	var v: float = (vg + vd) * 0.5
	var w: float = clampf(-(vg - vd) / VOIE, -W_MAX, W_MAX)
	# pente dans le sens de la marche : au-delà de la limite, les chenilles patinent
	var lim: float = PENTE_TREUIL if bool(e["treuil"]) else PENTE_LIBRE
	var montee: float = pente_long * signf(v)
	var f: float = clampf((lim - montee) / RAMPE, 0.0, 1.0)
	patine = f < 0.999 and absf(v) > 0.05
	v *= f
	# plafond de vitesse vraie (le long de la pente) : en descente, la transmission hydrostatique retient
	var cosp: float = cos(deg_to_rad(minf(absf(pente_long), 80.0)))
	var vcap: float = ((Dameuses.V_TREUIL if bool(e["treuil"]) else V_JOUEUR_AV) if v >= 0.0 else V_JOUEUR_AR) * cosp
	if absf(v) > vcap:
		var kf: float = vcap / absf(v)
		v *= kf
		vg *= kf
		vd *= kf
	var fwd: Vector3 = Vector3(-sin(_yaw), 0.0, -cos(_yaw))
	var p2: Vector3 = _pos + fwd * v * dt
	if bool(e["treuil"]):
		var anc: Vector3 = e["ancre"]
		var d2: float = Vector2(p2.x - anc.x, p2.z - anc.z).length()
		if d2 > Dameuses.CABLE_MAX and d2 > Vector2(_pos.x - anc.x, _pos.z - anc.z).length():
			p2 = _pos                       # câble au bout
			v = 0.0
	var yaw2: float = wrapf(_yaw + w * dt, -PI, PI)
	bloque = false
	heurt_quoi = ""
	# obstacle du décor : arrêt net, on ne traverse pas (on peut reculer ou braquer pour s'en dégager). Déjà au contact
	# (la caisse, posée sur le relief, a pu basculer contre l'obstacle) : on ne s'en dégage qu'en sens inverse du heurt.
	var bute: bool = false
	if (p2 != _pos or yaw2 != _yaw) and _heurte(p2, yaw2):
		if not _heurte(_pos, _yaw):
			bute = true
			_sens_heurt = signf(v)
		elif v != 0.0 and signf(v) == _sens_heurt:
			bute = true
	if bute:
		p2 = _pos
		yaw2 = _yaw
		v = 0.0
		vg = 0.0
		vd = 0.0
		bloque = true
	vitesse = v
	vitesse_vraie = v / maxf(cos(deg_to_rad(minf(absf(pente_long), 80.0))), 0.2)
	_pos = p2
	_yaw = yaw2
	_poser(dt)
	if bloque and a_bord:
		_msg("Obstacle !", 1.0)
		_pique(String({"arbre": "DAMEUSE_HEURT_ARBRE", "bati": "DAMEUSE_HEURT_BATI",
			"dameuse": "DAMEUSE_HEURT_DAMEUSE"}.get(heurt_quoi, "DAMEUSE_HEURT_OBJET")))
	(e["son"] as AudioStreamPlayer3D).pitch_scale = clampf(0.85 + 0.45 * absf(vitesse) / V_JOUEUR_AV + (0.15 if patine else 0.0), 0.8, 1.4)


## Pose sur le relief : plan des 6 points de contact (moindres carrés), relevé du plus grand enfoncement.
func _poser(_dt: float) -> void:
	var r: Array = _pose(e, _pos, _yaw)
	_pos.y = float(r[0])
	pente_long = float(r[1])
	devers = float(r[2])
	penetration_max = float(r[3])
	ecart_min = float(r[4])


## Pose un engin (x, z, cap) : [y, pente en long °, dévers °, enfoncement max, écart min au sol].
func _pose(en: Dictionary, pos: Vector3, yaw: float) -> Array:
	var dm: Dameuses = _dm()
	var droite_h: Vector3 = Vector3(cos(yaw), 0.0, -sin(yaw))
	var arriere_h: Vector3 = Vector3(sin(yaw), 0.0, cos(yaw))
	var hs: Array = []
	var sh: float = 0.0
	var sxh: float = 0.0
	var szh: float = 0.0
	var sxx: float = 0.0
	var szz: float = 0.0
	for x in [-Dameuses.CH_X, Dameuses.CH_X]:
		for z in CONTACTS:
			var q: Vector3 = pos + droite_h * float(x) + arriere_h * float(z)
			var h: float = dm._h(Vector2(q.x, q.z))
			hs.append([float(x), float(z), h])
			sh += h
			sxh += float(x) * h
			szh += float(z) * h
			sxx += float(x) * float(x)
			szz += float(z) * float(z)
	var a: float = sh / 6.0
	var b: float = sxh / sxx                 # dh/dx (vers la droite)
	var c: float = szh / szz                 # dh/dz (vers l'arrière)
	var relev: float = 0.0
	for r in hs:
		relev = maxf(relev, float(r[2]) - (a + b * float(r[0]) + c * float(r[1])))
	a += relev
	var ax: Vector3 = (droite_h + Vector3.UP * b).normalized()
	var az: Vector3 = (arriere_h + Vector3.UP * c).normalized()
	var ay: Vector3 = az.cross(ax).normalized()
	az = ax.cross(ay).normalized()
	pos.y = a
	var racine: Node3D = en["noeud"]
	racine.global_transform = Transform3D(Basis(ax, ay, az), pos)
	# (banc) tenue au sol, mesurée sur la pose réelle
	var pen: float = -INF
	var ecart: float = INF
	for r2 in hs:
		var pw: Vector3 = racine.global_transform * Vector3(float(r2[0]), 0.0, float(r2[1]))
		var hg: float = dm._h(Vector2(pw.x, pw.z))
		pen = maxf(pen, hg - pw.y)
		ecart = minf(ecart, pw.y - hg)
	return [a, rad_to_deg(atan(-c)), rad_to_deg(atan(b)), pen, ecart]


func _maj_treuil(dt: float) -> void:
	if not bool(e["treuil"]):
		return
	var dm: Dameuses = _dm()
	var anc: Vector3 = e["ancre"]
	if Vector2(anc.x - _pos.x, anc.z - _pos.z).length() < 12.0:
		dm._lacher(e)
		_msg("Arrivé à l'ancrage : treuil décroché", 2.5)
		return
	var piv: Node3D = e["fleche"]
	if piv.global_position.distance_to(anc) > 0.5:
		piv.look_at(anc, Vector3.UP)
	_t_cable -= dt
	if _t_cable <= 0.0:
		_t_cable = 0.08
		dm._tendre(e)


# --- caméra -------------------------------------------------------------------------------------------------------

func _camera() -> void:
	var sk: SkieurJoueur = _skieur()
	if sk == null:
		return
	if get_viewport().get_camera_3d() != _cam:
		_cam.make_current()
	var racine: Node3D = e["noeud"]
	if sk.premiere_personne != _pp_prec:
		_pp_prec = sk.premiere_personne
		if sk.premiere_personne:
			_yaw0 = sk.cam_yaw
			sk.cam_pitch = -0.12
		else:
			sk.cam_yaw = _yaw
			sk.cam_pitch = -0.35
		_regler_vitres()
	if sk.premiere_personne:
		var bl: Basis = Basis.from_euler(Vector3(clampf(sk.cam_pitch, -1.2, 1.0), sk.cam_yaw - _yaw0, 0.0))
		_cam.global_transform = Transform3D(racine.global_basis.orthonormalized() * bl, racine.global_transform * oeil())
		_cam.fov = 70.0
	else:
		var dist: float = clampf(sk.cam_dist * 3.0, 8.0, 45.0)
		var bo: Basis = Basis.from_euler(Vector3(clampf(sk.cam_pitch, -1.3, 0.2), sk.cam_yaw, 0.0))
		var cible: Vector3 = racine.global_position + Vector3(0.0, 2.0, 0.0)
		var p: Vector3 = cible + bo * Vector3(0.0, 0.0, dist)
		var dm: Dameuses = _dm()
		p.y = maxf(p.y, dm._h(Vector2(p.x, p.z)) + 1.5)
		_cam.global_position = p
		if p.distance_to(cible) > 0.5:
			_cam.look_at(cible, Vector3.UP)
		_cam.fov = 60.0


# --- trace damée --------------------------------------------------------------------------------------------------

func _maj_trace(dt: float) -> void:
	var travail: bool = _fraise_h < 0.15 and absf(vitesse) > 0.2
	if not travail:
		_bord_prec = []
		return
	_d_trace += absf(vitesse) * dt
	var racine: Node3D = e["noeud"]
	var dm: Dameuses = _dm()
	var bord: Array = []
	for x in [-2.1, 2.1]:
		var p: Vector3 = racine.global_transform * Vector3(x, 0.0, 4.0)
		p.y = dm._h(Vector2(p.x, p.z)) + 0.05
		bord.append(p)
	if _bord_prec.is_empty():
		_bord_prec = bord
		_d_trace = 0.0
		return
	if _d_trace < TRACE_PAS:
		return
	_quads.append([_bord_prec[0], _bord_prec[1], bord[0], bord[1]])
	if _quads.size() > TRACE_MAX:
		_quads.pop_front()
	_bord_prec = bord
	_d_trace = 0.0
	_reconstruire_trace()


func _reconstruire_trace() -> void:
	if _trace == null:
		_trace = MeshInstance3D.new()
		_trace.name = "TraceDamee"
		_trace.top_level = true
		_trace.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_trace.layers = 1 | Cabin.LAYER_VOIE
		add_child(_trace)
		_mat_trace = ShaderMaterial.new()
		var sh := Shader.new()
		sh.code = """shader_type spatial;
render_mode cull_disabled, depth_draw_never;
void fragment() {
	// velours de la fraise : sillons fins dans le sens de la marche (UV.x : travers, 0..1 sur 4,2 m), voile posé sur la
	// neige du relief (opaque, il était bien plus sombre qu'elle la nuit : capture du 16/12/2026)
	float r = 0.5 + 0.5 * sin(UV.x * 4.2 / 0.11 * 6.2832);
	float bord = smoothstep(0.0, 0.03, UV.x) * smoothstep(1.0, 0.97, UV.x);
	ALBEDO = vec3(0.78, 0.82, 0.88) * mix(0.55, 1.0, r);
	ROUGHNESS = 0.9;
	ALPHA = (0.12 + 0.28 * (1.0 - r)) * bord;
}
"""
		_mat_trace.shader = sh
	var o: Vector3 = (_quads[_quads.size() - 1][0] as Vector3)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for qd in _quads:
		var a0: Vector3 = qd[0]
		var b0: Vector3 = qd[1]
		var a1: Vector3 = qd[2]
		var b1: Vector3 = qd[3]
		var n: Vector3 = (a1 - a0).cross(b0 - a0).normalized()
		if n.y < 0.0:
			n = -n
		var tg: Vector3 = (b0 - a0).normalized()
		st.set_normal(n)
		st.set_tangent(Plane(tg, 1.0))
		for pv in [[a0, Vector2(0, 0)], [b0, Vector2(1, 0)], [a1, Vector2(0, 1)], [b0, Vector2(1, 0)], [b1, Vector2(1, 1)], [a1, Vector2(0, 1)]]:
			st.set_uv(pv[1])
			st.add_vertex((pv[0] as Vector3) - o)
	var m: ArrayMesh = st.commit()
	m.surface_set_material(0, _mat_trace)
	_trace.mesh = m
	_trace.global_transform = Transform3D(Basis.IDENTITY, o)


func n_trace() -> int:
	return _quads.size()


# --- boutons tactiles (colonne de CommandesSkieur) ---------------------------------------------------------------

func _maj_boutons(delta: float) -> void:
	_t_ui -= delta
	if _t_ui > 0.0:
		return
	_t_ui = 0.25
	var cs: CommandesSkieur = main.get("commandes_skieur") if main != null else null
	if cs == null or cs._col == null:
		return
	if _b_monter == null:
		_b_monter = cs._bouton("DAMEUSE", "Monter dans la dameuse toute proche, ou en descendre (touche E)", "E")
		_b_monter.visible = false
		_b_monter.pressed.connect(func() -> void:
			if a_bord:
				descendre()
			else:
				monter())
		cs._col.add_child(_b_monter)
		for d in [["LAME", "Monter ou baisser la lame avant (touche L)", "L", "lame"],
				["FRAISE", "Monter ou baisser la fraise arrière (touche F)", "F", "fraise"],
				["TREUIL", "Accrocher le treuil à l'ancrage le plus proche en amont, ou le décrocher (touche T)", "T", "treuil"],
				["GYROPHARE", "Gyrophare (touche G)", "G", "gyro"],
				["PHARES", "Phares (touche H)", "H", "phares"]]:
			var b: Button = cs._bouton(d[0], d[1], d[2])
			b.visible = false
			var nom: String = d[3]
			b.pressed.connect(func() -> void: commande(nom))
			cs._col.add_child(b)
			_b_outils.append(b)
		_b_leviers = cs._bouton("2 LEVIERS", "Conduite à deux leviers : un curseur par chenille (touche B)", "B")
		_b_leviers.toggle_mode = true
		_b_leviers.visible = false
		_b_leviers.toggled.connect(func(on: bool) -> void:
			if on != leviers:
				commande("leviers"))
		cs._col.add_child(_b_leviers)
		_b_outils.append(_b_leviers)
		_creer_curseurs(cs)
	var proche: bool = a_bord or peut_monter()
	if _b_monter.visible != proche:
		_b_monter.visible = proche
	cs.libeller(_b_monter, "DESCENDRE" if a_bord else "DAMEUSE")
	for b2 in _b_outils:
		if (b2 as Button).visible != a_bord:
			(b2 as Button).visible = a_bord
	if _b_leviers.button_pressed != leviers:
		_b_leviers.set_pressed_no_signal(leviers)
	var cur: bool = a_bord and leviers and DisplayServer.is_touchscreen_available()
	for c in _curseurs:
		if (c as Control).visible != cur:
			(c as Control).visible = cur
	if not (a_bord and leviers):
		_lev = [0.0, 0.0]
	if a_bord:
		for b3 in [cs._b_ski, cs._b_courir]:
			if b3 != null and (b3 as Button).visible:
				(b3 as Button).visible = false
				if not b3 in _caches:
					_caches.append(b3)


# --- heurts avec le décor -----------------------------------------------------------------------------------------

func _heurte(pos: Vector3, yaw: float) -> bool:
	var racine: Node3D = e["noeud"]
	if not racine.is_inside_tree():
		return false
	if _forme == null:
		_forme = BoxShape3D.new()
		_forme.size = BOITE
	var b0: Basis = racine.global_basis.orthonormalized()
	var b: Basis = Basis(Vector3.UP, yaw - _yaw) * b0
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = _forme
	q.transform = Transform3D(b, pos + b.y * (H_CHOC + BOITE.y * 0.5))
	q.collision_mask = CollisionsJeu.COUCHE_DECOR
	# (le relief est aussi dans le corps du décor, CollisionsJeu._forme_relief : une rupture de pente n'est pas un mur
	# — retour d'essai du 19/12/2026, « Obstacle ! » au passage du plat à la pente ; la pente, c'est _avancer)
	for h in racine.get_world_3d().direct_space_state.intersect_shape(q, 32):
		var co: Object = h.get("collider")
		if co is CollisionObject3D:
			var ow: Object = (co as CollisionObject3D).shape_owner_get_owner((co as CollisionObject3D).shape_find_owner(int(h.get("shape", 0))))
			if ow is Node and (ow as Node).has_meta("relief"):
				continue
		heurt_quoi = "decor"
		return true
	return _heurte_arbre(pos, yaw) or _heurte_bati(pos, yaw) or _heurte_dameuse(pos, yaw)


## Autres dameuses (au travail, garées, dessinées pour un autre joueur) : leurs caisses, sans collision physique.
func _heurte_dameuse(pos: Vector3, yaw: float) -> bool:
	var dm: Dameuses = _dm()
	if dm == null:
		return false
	var b: Basis = Basis(Vector3.UP, yaw)
	var xf: Transform3D = Transform3D(b, pos)
	var moi: PackedVector2Array = PackedVector2Array()
	for k in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
		var w: Vector3 = xf * Vector3(k.x * Dameuses.DEMI_LARG, 0.0, k.y * Dameuses.DEMI_LONG)
		moi.append(Vector2(w.x, w.z))
	for o in dm.engins + dm.garees + _distantes.values():
		if o == e or not is_instance_valid(o.get("noeud")):
			continue
		var on: Node3D = o["noeud"]
		var op: Vector3 = on.global_position
		if Vector2(op.x - pos.x, op.z - pos.z).length() > 2.0 * (Dameuses.DEMI_LONG + Dameuses.DEMI_LARG) or absf(op.y - pos.y) > 4.0:
			continue
		var lui: PackedVector2Array = PackedVector2Array()
		for k in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
			var w2: Vector3 = on.global_transform * Vector3(k.x * Dameuses.DEMI_LARG, 0.0, k.y * Dameuses.DEMI_LONG)
			lui.append(Vector2(w2.x, w2.z))
		if not Geometry2D.intersect_polygons(moi, lui).is_empty():
			heurt_quoi = "dameuse"
			return true
	return false


## Le joueur à pied, pour la dameuse au travail qui s'arrête devant lui (Dameuses._retenir).
func _maj_pieton() -> void:
	var dm: Dameuses = _dm()
	var sk: SkieurJoueur = _skieur()
	if dm == null:
		return
	dm.pieton = Vector3.INF if sk == null or a_bord or sk.embarque or sk.sur_echelle() else sk.global_position


## Piques pendant la conduite : skieur percuté, pente impossible, fraise en marche arrière, phares éteints la nuit.
func _piques_conduite(dt: float) -> void:
	_t_patine = _t_patine + dt if patine else 0.0
	if _t_patine > 1.5:
		_pique("DAMEUSE_PENTE")
	_t_fraise_ar = _t_fraise_ar + dt if (_fraise_h < 0.3 and vitesse < -0.5) else 0.0
	if _t_fraise_ar > 2.0:
		_pique("DAMEUSE_OUTILS")
	var dm: Dameuses = _dm()
	_t_phares = _t_phares + dt if (not phares and dm != null and dm.actives and absf(vitesse) > 0.5) else 0.0
	if _t_phares > 3.0:
		_pique("DAMEUSE_PHARES")
	if absf(vitesse) > 0.5:
		var racine: Node3D = e["noeud"]
		var inv: Transform3D = racine.global_transform.affine_inverse()
		var listes: Array = []
		var dom: Node = main.get("domaine")
		if dom != null and dom.get("skieurs") != null:
			listes.append(dom.skieurs.positions)
		var rc: Node = main.get("reseau")
		if rc != null and rc.get("dessin") != null and is_instance_valid(rc.dessin):
			listes.append(rc.dessin.positions)
		for l in listes:
			for p in l:
				var q: Vector3 = inv * (p as Vector3)
				if absf(q.x) < Dameuses.DEMI_LARG + 0.3 and absf(q.z) < Dameuses.DEMI_LONG + 0.3 and q.y > -1.0 and q.y < 3.5:
					_pique("DAMEUSE_HEURT_SKIEUR")
					return


const R_TRONC: float = 0.25                 # m, rayon d'un tronc (ESTIMÉ)
## (banc) dernier obstacle heurté : "decor" (corps physiques), "arbre", "bati" ou ""
var heurt_quoi: String = ""
var _sens_heurt: float = 0.0               # sens de marche au dernier heurt (+1 avant, −1 arrière)


## Troncs de la forêt du pack HD (MultiMesh, sans collision) : recherche dans la grille de ReliefForet, autour de la
## seule dameuse pilotée.
func _heurte_arbre(pos: Vector3, yaw: float) -> bool:
	var rel: ReliefBuilder = main.get("relief")
	if rel == null or rel.fin == null or rel.fin.foret == null:
		return false
	var hx: float = BOITE.x * 0.5 + R_TRONC
	var hz: float = BOITE.z * 0.5 + R_TRONC
	var t: PackedFloat32Array = rel.fin.foret.troncs_pres(Vector2(pos.x, pos.z), Vector2(hx, hz).length())
	var c: float = cos(yaw)
	var s: float = sin(yaw)
	for i in range(0, t.size() - 1, 2):
		var dx: float = t[i] - pos.x
		var dz: float = t[i + 1] - pos.z
		if absf(dx * c - dz * s) < hx and absf(dx * s + dz * c) < hz:
			heurt_quoi = "arbre"
			return true
	return false


## Bâtiments du décor du PC (DecorPC, sans collision) : leurs contours, lus dans ses cases de détail.
func _heurte_bati(pos: Vector3, yaw: float) -> bool:
	var dc: Node = main.get("decor")
	if dc == null:
		return false
	var cases: Dictionary = dc.get("_cases_det")
	if cases.is_empty():
		return false
	var cd: float = DecorPC.CASE_DET
	var b: Basis = Basis(Vector3.UP, yaw)
	var rect: PackedVector2Array = PackedVector2Array()
	for k in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
		var w: Vector3 = pos + b * Vector3(k.x * BOITE.x * 0.5, 0.0, k.y * BOITE.z * 0.5)
		rect.append(Vector2(w.x, w.z))
	var boite_r: Rect2 = Rect2(rect[0], Vector2.ZERO).expand(rect[1]).expand(rect[2]).expand(rect[3])
	var k0: Vector2i = Vector2i(floori(pos.x / cd), floori(pos.z / cd))
	for dx in range(-1, 2):
		for dz in range(-1, 2):
			for bt in cases.get(k0 + Vector2i(dx, dz), []):
				# [contour, style, hauteur des murs, du toit, sol bas, sol haut]
				if pos.y + H_CHOC > float(bt[5]) + float(bt[2]) + float(bt[3]) or pos.y + H_CHOC + BOITE.y < float(bt[4]):
					continue
				var pts: PackedVector2Array = bt[0]
				var r: Rect2 = Rect2(pts[0], Vector2.ZERO)
				for p in pts:
					r = r.expand(p)
				if not r.intersects(boite_r):
					continue
				if not Geometry2D.intersect_polygons(rect, pts).is_empty():
					heurt_quoi = "bati"
					return true
	return false


# --- éclairage de la cabine ---------------------------------------------------------------------------------------

## Plafonnier doux, la nuit, au poste (PC seulement : la PWA n'a pas de vraies lumières, voir Frontale).
func _lumiere_cabine() -> void:
	var dm: Dameuses = _dm()
	var voulu: bool = a_bord and dm != null and dm.niveau_feux > 0.1 and Frontale.lumiere_reelle()
	if not voulu:
		if _lum != null:
			_lum.visible = false
		return
	if _lum == null:
		_lum = OmniLight3D.new()
		_lum.name = "PlafonnierCabine"
		_lum.light_color = Color(1.0, 0.84, 0.62)
		_lum.omni_range = 2.4
		_lum.omni_attenuation = 1.4
		_lum.shadow_enabled = false
		_lum.light_specular = 0.1
	var racine: Node3D = e["noeud"]
	if _lum.get_parent() != racine:
		if _lum.get_parent() != null:
			_lum.get_parent().remove_child(_lum)
		racine.add_child(_lum)
		_lum.position = LUMIERE_CABINE
	_lum.light_energy = 0.35 * clampf(dm.niveau_feux, 0.0, 1.0)
	_lum.visible = true


# --- dameuses garées (le jour) ------------------------------------------------------------------------------------

func _calculer_places() -> void:
	var dm: Dameuses = _dm()
	var bouts: Array = []
	for i in range(dm._axes.size()):
		var L: float = dm._long(i)
		if L < 250.0:
			continue
		var q0: Vector2 = dm._point(i, 8.0)
		var q1: Vector2 = dm._point(i, L - 8.0)
		var h0: float = dm._h(q0)
		var h1: float = dm._h(q1)
		if not is_finite(h0) or not is_finite(h1):
			return                                  # relief pas prêt : plus tard
		var bas_debut: bool = h0 < h1
		var qb: Vector2 = q0 if bas_debut else q1
		var qn: Vector2 = dm._point(i, 30.0 if bas_debut else L - 30.0)
		var tg: Vector2 = (qn - qb).normalized()      # vers l'amont
		bouts.append([minf(h0, h1), qb, tg])
	bouts.sort_custom(func(a: Array, b: Array) -> bool: return float(a[0]) < float(b[0]))
	var zones: Array = []
	for bt in bouts:
		var q: Vector2 = bt[1]
		var loin: bool = true
		for z in zones:
			if (z as Vector2).distance_to(q) < ZONE:
				loin = false
				break
		if not loin:
			continue
		zones.append(q)
		var tg2: Vector2 = bt[2]
		var nrm: Vector2 = Vector2(-tg2.y, tg2.x)
		var yaw: float = atan2(-tg2.x, -tg2.y)        # nez vers l'amont
		# (deux places à côté de la piste, hors des troncs de la forêt : retour d'essai du 17/12/2026, vallée de
		# Chamonix, dameuse garée au milieu des arbres, qui butait dès le départ)
		var n_pl: int = 0
		for o in [0, 1, 2, 3, 4, 5, -1, -2, -3, -4, -5]:
			var dk: float = signf(float(o) + 0.5) * (ECART_PISTE + ENTRE_GAREES * (absi(o) if o >= 0 else absi(o) - 1))
			var pq: Vector2 = q + nrm * dk
			if _place_dans_arbres(pq):
				continue
			_places.append([pq, yaw])
			n_pl += 1
			if n_pl >= 2:
				break
		if zones.size() >= ZONES_MAX:
			break
	_places_faites = true


## Un tronc de la forêt à moins de la demi-diagonale de la caisse (plus 0,5 m) de la place q ?
func _place_dans_arbres(q: Vector2) -> bool:
	var fo: ReliefForet = _dm().foret()
	if fo == null:
		return false
	var r: float = Vector2(BOITE.x, BOITE.z).length() * 0.5 + 0.5
	return _tronc_pres(fo.troncs_pres(q, r), q, r)


static func _tronc_pres(t: PackedFloat32Array, q: Vector2, r: float) -> bool:
	for k in range(0, t.size() - 1, 2):
		if Vector2(t[k], t[k + 1]).distance_to(q) < r:
			return true
	return false


func n_places() -> int:
	return _places.size()


func place(k: int) -> Vector3:
	var q: Vector2 = _places[k][0]
	var dm: Dameuses = _dm()
	return Vector3(q.x, dm._h(q), q.y)


## Un engin de Dameuses hors de sa liste (garé ou distant), équipé (lame, fraise, chenilles), arrêté.
func _engin_libre() -> Dictionary:
	var dm: Dameuses = _dm()
	var en: Dictionary = dm._creer(0, 5.0, 1.0)
	dm.engins.remove_at(dm.engins.size() - 1)
	_equiper(en)
	return en


func _maj_garees(delta: float) -> void:
	var dm: Dameuses = _dm()
	if dm == null or not dm._prete:
		return
	_t_garees -= delta
	if _t_garees > 0.0:
		return
	_t_garees = 1.0
	if not _places_faites:
		_calculer_places()
		if not _places_faites:
			return
	var cam: Camera3D = get_viewport().get_camera_3d()
	if cam == null:
		return
	var pc: Vector2 = Vector2(cam.global_position.x, cam.global_position.z)
	var presentes: Dictionary = {}
	for k in range(dm.garees.size() - 1, -1, -1):
		var g: Dictionary = dm.garees[k]
		var gn: Node3D = g["noeud"]
		var garder: bool = bool(g.get("a_bord", false)) or (not dm.actives and is_instance_valid(gn)
			and Vector2(gn.global_position.x, gn.global_position.z).distance_to(pc) < Dameuses.RETRAIT + 300.0)
		if not garder:
			if is_instance_valid(gn):
				gn.queue_free()
			dm.garees.remove_at(k)
		else:
			presentes[int(g["garee"])] = true
	if dm.actives:
		return                                          # la nuit, rien ne change : les dameuses travaillent
	for k2 in range(_places.size()):
		if presentes.has(k2):
			continue
		var q: Vector2 = _places[k2][0]
		if q.distance_to(pc) > Dameuses.RETRAIT:
			continue
		var en: Dictionary = _engin_libre()
		en["garee"] = k2
		dm.garees.append(en)
		(en["son"] as AudioStreamPlayer3D).stop()
		_feux(en, false, false)
		_pose(en, Vector3(q.x, 0.0, q.y), float(_places[k2][1]))


# --- multijoueur --------------------------------------------------------------------------------------------------

## État envoyé avec celui du joueur (ReseauClient) : [x, y, z, cap, lame, fraise, gyrophare, place garée, phares].
func etat_reseau() -> Array:
	return [snappedf(_pos.x, 0.01), snappedf(_pos.y, 0.01), snappedf(_pos.z, 0.01), snappedf(_yaw, 0.001),
		snappedf(_lame_h, 0.01), snappedf(_fraise_h, 0.01), 1 if gyro else 0, int(e.get("garee", -1)), 1 if phares else 0]


static func _dam_ok(x: Variant) -> bool:
	if not (x is Array) or (x as Array).size() < 9:
		return false
	for v in x:
		if not ((v is float or v is int) and is_finite(float(v))):
			return false
	return absf(float(x[0])) < 40000.0 and absf(float(x[2])) < 40000.0


## Dernier état « dameuse » de chaque autre joueur : {id: [nom, état]}.
func _pilotes_distants() -> Dictionary:
	var out: Dictionary = {}
	var rc: Node = main.get("reseau") if main != null else null
	if rc == null:
		return out
	var pairs: Dictionary = rc.get("pairs")
	for id in pairs:
		var sn: Array = pairs[id].get("snaps", [])
		if sn.is_empty():
			continue
		var d: Dictionary = sn[sn.size() - 1]
		if _dam_ok(d.get("dam")):
			out[id] = [String(pairs[id].get("nom", "?")), d["dam"]]
	return out


## Nom d'un autre joueur qui pilote une dameuse à moins de 8 m de p ("" sinon) : un seul pilote à la fois.
func pilote_distant_pres(p: Vector3) -> String:
	var pd: Dictionary = _pilotes_distants()
	for id in pd:
		var d: Array = pd[id][1]
		if Vector2(float(d[0]) - p.x, float(d[2]) - p.z).length() < 8.0:
			return pd[id][0]
	return ""


## Dameuses pilotées par les autres : dessinées, lissées ; leur place garée cachée chez nous.
func _maj_distantes(delta: float) -> void:
	var dm: Dameuses = _dm()
	if dm == null or not dm._prete:
		return
	var pd: Dictionary = _pilotes_distants()
	for id in _distantes.keys():
		if not pd.has(id):
			var n0: Node3D = (_distantes[id] as Dictionary)["noeud"]
			if is_instance_valid(n0):
				n0.queue_free()
			_distantes.erase(id)
	var prises: Dictionary = {}
	for id2 in pd:
		var d: Array = pd[id2][1]
		prises[int(d[7])] = true
		var en: Dictionary = _distantes.get(id2, {})
		var neuf: bool = en.is_empty()
		if neuf:
			en = _engin_libre()
			en["distant"] = id2
			en["pos"] = Vector3(float(d[0]), float(d[1]), float(d[2]))
			en["yaw"] = float(d[3])
			_distantes[id2] = en
		var k: float = 1.0 if neuf else clampf(delta * 8.0, 0.0, 1.0)
		var cible: Vector3 = Vector3(float(d[0]), float(d[1]), float(d[2]))
		var p_prec: Vector3 = en["pos"]
		var p: Vector3 = p_prec.lerp(cible, k)
		var y: float = lerp_angle(float(en["yaw"]), float(d[3]), k)
		en["pos"] = p
		en["yaw"] = y
		_pose(en, p, y)
		if en.has("art") and not neuf:
			# chenilles et roues de la dameuse d'un autre : avance d'après son déplacement
			var dl: float = (p - p_prec).dot(Vector3(-sin(y), 0.0, -cos(y)))
			var et: Dictionary = en["art_etat"]
			et["av_g"] = float(et.get("av_g", 0.0)) + dl
			et["av_d"] = float(et.get("av_d", 0.0)) + dl
			et["en_marche"] = absf(dl) > 0.2 * delta
			et["dt"] = delta
		_poser_outils(en, clampf(float(d[4]), 0.0, 1.0), clampf(float(d[5]), 0.0, 1.0))
		if bool(en.get("gyro", true)) != (int(d[6]) != 0) or bool(en.get("phares_off", false)) != (int(d[8]) == 0):
			_feux(en, int(d[6]) != 0, int(d[8]) != 0)
	for g in dm.garees:
		var prise: bool = prises.has(int(g["garee"])) and not bool(g.get("a_bord", false))
		g["prise"] = prise
		(g["noeud"] as Node3D).visible = not prise


func n_distantes() -> int:
	return _distantes.size()


# --- deux leviers au doigt ---------------------------------------------------------------------------------------

const CURSEUR := Vector2(96.0, 300.0)


func _creer_curseurs(cs: CommandesSkieur) -> void:
	for k in range(2):
		var b := Button.new()
		b.flat = true
		b.focus_mode = Control.FOCUS_NONE
		b.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
		b.position = Vector2(36.0 + k * (CURSEUR.x + 40.0), -36.0 - CURSEUR.y)
		b.size = CURSEUR
		b.visible = false
		var kk: int = k
		b.draw.connect(func() -> void:
			var c: Vector2 = CURSEUR * 0.5
			b.draw_rect(Rect2(Vector2(c.x - 10.0, 10.0), Vector2(20.0, CURSEUR.y - 20.0)), Color(0.10, 0.13, 0.20, 0.55))
			b.draw_line(Vector2(8.0, c.y), Vector2(CURSEUR.x - 8.0, c.y), Color(0.55, 0.75, 1.0, 0.7), 2.0)
			var y: float = c.y - float(_lev[kk]) * (CURSEUR.y * 0.5 - 24.0)
			b.draw_rect(Rect2(Vector2(8.0, y - 18.0), Vector2(CURSEUR.x - 16.0, 36.0)), Color(0.55, 0.75, 1.0, 0.75))
			b.draw_string(ThemeDB.fallback_font, Vector2(c.x - 6.0, CURSEUR.y + 22.0), "G" if kk == 0 else "D",
				HORIZONTAL_ALIGNMENT_LEFT, -1, 20))
		cs._racine.add_child(b)
		cs._boutons.append(b)                        # (CommandesSkieur : ni joystick ni vue sous ce doigt)
		_curseurs.append(b)


func _input(event: InputEvent) -> void:
	if not a_bord or not leviers or _curseurs.is_empty() or not (_curseurs[0] as Control).visible:
		return
	if event is InputEventScreenTouch:
		var t: InputEventScreenTouch = event
		if t.pressed:
			for k in range(2):
				if (_curseurs[k] as Control).get_global_rect().has_point(t.position):
					_doigts_lev[k] = t.index
					_regler_levier(k, t.position)
		else:
			for k2 in range(2):
				if _doigts_lev[k2] == t.index:
					_doigts_lev[k2] = -1
					_lev[k2] = 0.0                   # levier lâché : retour au neutre (homme mort)
					(_curseurs[k2] as Control).queue_redraw()
	elif event is InputEventScreenDrag:
		var d: InputEventScreenDrag = event
		for k3 in range(2):
			if _doigts_lev[k3] == d.index:
				_regler_levier(k3, d.position)


func _regler_levier(k: int, p: Vector2) -> void:
	var r: Rect2 = (_curseurs[k] as Control).get_global_rect()
	_lev[k] = clampf(-(p.y - r.get_center().y) / (r.size.y * 0.5 - 24.0), -1.0, 1.0)
	if absf(float(_lev[k])) < 0.08:
		_lev[k] = 0.0
	(_curseurs[k] as Control).queue_redraw()
