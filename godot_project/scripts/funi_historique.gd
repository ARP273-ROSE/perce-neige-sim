class_name FuniHistorique
extends FuniAirLibre
## Funiculaire ancien à l'air libre (réglage « historique » d'une ligne « air_libre ») : voie métrique unique à
## évitement central sans aiguille, deux voitures de bois à compartiments en gradins (VoitureFuniGradins), halles des
## quais à charpente de bois et couverture d'ardoise dont le faîtage suit la pente, hall d'accueil à l'aval, bâtiment
## de pierre à l'amont avec sa salle des machines apparente : poulie motrice à deux gorges, contre-poulie, poulie de
## guidage, deux étages d'engrenages, tambour, courroie plate, moteur — chaque organe tourne à la vitesse vraie du
## câble (rapports ci-dessous), indicateur de position à vis.
## La marche, le câble, l'exploitation, les pannes et les sons sont ceux du FuniAirLibre.
##
## Sources (reportage d'un site de remontées mécaniques sur le funiculaire du Capucin, lu le 26/12/2026 ; photos
## regardées pour les formes et les couleurs, rien n'en est copié) : 1898, 488,5 m le long de la pente, 174,85 m de
## dénivelé, 54,5 % au plus (39,4 % à l'évitement, 24,4 % en haut), voie de 1 m sans crémaillère, rails sur traverses
## métalliques tous les 0,90 m sur plate-forme maçonnée, câble de 33 mm sur galets de fonte, évitement de 38 m,
## 1 m/s, 8 min 45 de trajet, voitures de 9 × 2,4 m et 5 035 kg, 38 places ; poulie motrice de 4 m à deux gorges,
## contre-poulie inclinée, poulie de guidage, moteur de 66 kW à 490 tr/min (un second en secours), courroie plate,
## tambour dont l'arbre porte le volant du frein de service, premier étage à denture droite (dents de bois), second
## étage à chevrons engrenant sur la poulie motrice, frein d'urgence à bande sur la poulie, indicateur de position à
## vis entraîné par l'arbre de la poulie ; gares : halle des quais (toit suivant la pente, pignon bardé de bois
## vert-de-gris, ardoise), deux volées d'escaliers de pierre de part et d'autre de la voie, gare basse à murs enduits
## sur soubassement de pierre sombre, grandes baies au nord, perron ; gare haute en moellons de basalte, petites
## ouvertures, poste de conduite vitré au bout de la voie ; passerelle d'un chemin à 145 m du départ (culées de
## pierre, tablier plat, garde-corps de fer).
## ESTIMÉ : toutes les cotes des bâtiments et des organes hors celles citées, la répartition du rapport total
## (490 tr/min pour 1 m/s sur une poulie de 4 m : 102,6) entre courroie (2,05), premier étage (5) et second étage
## (10), les diamètres de la contre-poulie (2,6 m) et de la poulie de guidage (3 m), les teintes, les textes des
## écriteaux, la tension et la raideur du câble, la longueur des raccords de l'évitement, l'entraxe.

const VFG: GDScript = preload("res://scripts/voiture_funi_gradins.gd")
const L_QUAI: float = 1.6               # largeur des escaliers des quais — ESTIMÉ
const L_PALIER_H: float = 0.62          # palier devant un portillon (largeur du portillon) — ESTIMÉ
const HX: float = VoitureFuniGradins.DEMI_LARGEUR + JEU_QUAI + L_QUAI      # demi-largeur intérieure des halles
const EP_MUR: float = 0.30
const L_ACCUEIL: float = 6.5            # hall d'accueil, le long de l'axe — ESTIMÉ
const L_PORCHE: float = 2.5             # ESTIMÉ
const L_MACH: float = 11.8              # bâtiment des machines, le long de l'axe — ESTIMÉ
const X_MACH: float = -5.5              # son mur de gauche (extension du second moteur) — ESTIMÉ
const H_MACH: float = 2.4               # sol des machines sous les rails du bout de la voie — ESTIMÉ
# organes (m) : rayon de la poulie motrice sourcé, le reste ESTIMÉ
const R_MOTRICE: float = 2.0
const R_CONTRE: float = 1.3
const R_GUIDE: float = 1.5
const R_COURONNE: float = 1.90          # denture à chevrons de la poulie motrice
const K_ETAGE2: float = 10.0
const K_ETAGE1: float = 5.0
const R_ROUE1: float = 0.75             # roue à dents de bois
const TOURS_MOTEUR: float = 490.0       # tr/min à la vitesse de la fiche (source)
const V_FICHE_MACH: float = 1.0         # m/s (source)
const R_TAMBOUR: float = 0.80           # poulie de courroie du tambour

var _murs: Array = []                   # collisions des bâtiments : [taille, transformée]
var _y_h: Dictionary = {}               # genre de gare → niveau du sol fini (repère de la ligne)
var _aiguille: Node3D = null            # flèche de l'indicateur de position
var _aig_a: Vector3 = Vector3.ZERO
var _aig_b: Vector3 = Vector3.ZERO
var _agrafe: Node3D = null              # agrafe de la courroie
var _courroie: Array = []               # [centre tambour, centre moteur, r tambour, r moteur, base]
var _lampes: Array = []
var _mat_cable_salle: ShaderMaterial = null     # torons des câbles de la salle des machines
var _pas_torons: float = 0.45


func _lire_reglages() -> void:
	super._lire_reglages()
	if not reglage("ecartement", null) is float:
		ecart_voie = 1.0
	if not reglage("entraxe", null) is float:
		entraxe = 2.9                          # ESTIMÉ : caisse de 2,4 m + 0,5 m
	if not reglage("raccord", null) is float:
		l_raccord = 12.0                       # ESTIMÉ
	if not reglage("garde_sol", null) is float:
		garde_sol = 0.35                       # rails sur plate-forme maçonnée, au ras du sol — ESTIMÉ
	if not reglage("pente_max", null) is float:
		pente_max = 0.545
	r_nb_voitures = 1
	r_l_voiture = VoitureFuniGradins.L_VOITURE
	r_demi_l = VoitureFuniGradins.DEMI_L
	r_demi_largeur = VoitureFuniGradins.DEMI_LARGEUR
	r_n_comp = VoitureFuniGradins.N_COMP
	r_l_comp = VoitureFuniGradins.L_COMP
	r_h_plancher = VoitureFuniGradins.H_PLANCHER
	r_h_toit = VoitureFuniGradins.H_TOIT
	r_y_fond = VoitureFuniGradins.Y_FOND
	r_z_bogie = VoitureFuniGradins.Z_BOGIE


func _nouvelle_rame() -> VehiculeRemontee:
	return VoitureFuniGradins.new()


func _ds_voiture(_j: int) -> float:
	return 0.0


## Voiture posée sur son rail-guide (évitement sans aiguille) : les deux roues à double boudin suivent le rail
## extérieur, les roues à tambour roulent où elles tombent. La caisse est dans le plan de la voie : dans un raccord en
## pente, un essieu « à l'horizontale » en travers de la corde soulevait une roue de 3,6 cm et enfonçait l'autre
## d'autant.
func xf_voiture(s: float, i: int, j: int) -> Transform3D:
	if voie_pn == null:
		return super.xf_voiture(s, i, j)
	var sc: float = s + _ds_voiture(j)
	var g: float = -1.0 if i == 0 else 1.0
	var hg: float = ecart_voie * 0.5
	var ta: Transform3D = xf_rail(sc - r_z_bogie, i)
	var tb: Transform3D = xf_rail(sc + r_z_bogie, i)
	var a: Vector3 = ta.origin + ta.basis.x * (g * hg * voie_pn.k_ecartement(sc - r_z_bogie, g))
	var b: Vector3 = tb.origin + tb.basis.x * (g * hg * voie_pn.k_ecartement(sc + r_z_bogie, g))
	var av: Vector3 = (b - a).normalized()
	var dr: Vector3 = av.cross((ta.basis.y + tb.basis.y).normalized()).normalized()
	return Transform3D(Basis(dr, dr.cross(av), -av), (a + b) * 0.5 - dr * (g * hg))


func _z_comp(k: int) -> float:
	return VoitureFuniGradins.z_comp(k)


func _y_plancher(z: float) -> float:
	return VoitureFuniGradins.y_plancher(z)


func compartiment(z: float) -> int:
	return VoitureFuniGradins.compartiment(z)


func _formes_voiture() -> Array:
	return VoitureFuniGradins.formes_voiture()


func masse_vehicule() -> float:
	return float(reglage("masse_rame", 5035.0))


func places_cabine() -> int:
	return int(reglage("places", 38))


func tension_h() -> float:
	return float(reglage("tension_h", 40000.0))         # ESTIMÉ : une voiture en charge (7,9 t) sur 54,5 %


func ea_tracteur() -> float:
	return float(reglage("ea_tracteur", 4.7e7))         # câble de 33 mm (ESTIMÉ : 55 % d'acier, 100 GPa)


## Cadence (réglage « cadence », s ; 0 : arrêt ordinaire) : un départ toutes les `cadence` secondes, comme l'horaire
## du lieu (source : un départ toutes les 20 min, trajet de 8 min 45). L'arrêt aux gares de bout dure le reste ; les
## portes restent ouvertes, les voyageurs du trajet fini sortent d'abord, ceux du suivant montent au fil de l'attente.
func _duree_arret_bout() -> float:
	var cad: float = float(reglage("cadence", 0.0))
	if cad <= 0.0 or OccupationRemontees.etat_public(self) != OccupationRemontees.OUVERTE:
		return T_QUAI                         # (fermée : plus personne à attendre, le dernier voyage n'attend pas l'horaire)
	return maxf(T_QUAI, cad - float(reglage("duree_trajet", 525.0)))


func _arrivee_au_but(but: float) -> void:
	super._arrivee_au_but(but)
	if _arret.is_empty() and _phase == "quai":
		_t_arret = _duree_arret_bout()
		_t_quai = _t_arret


func ouverture_portes() -> float:
	if _phase == "quai" and _t_quai > _t_arret:
		_t_arret = _t_quai               # (état reçu du réseau : l'arrêt long n'y est connu que par son reste)
	return super.ouverture_portes()


func passagers_vus(i: int) -> int:
	if _phase != "quai" or portes_manu or _t_arret <= T_QUAI + 0.5:
		return super.passagers_vus(i)
	var te: float = _t_arret - _t_quai
	if te < T_QUAI * 0.45:
		return int(round(float(int(_pax_prec[i])) * (1.0 - clampf((te - 2.0) / (T_QUAI * 0.36), 0.0, 1.0))))
	return int(round(float(passagers_cabine(i)) * clampf((te - T_QUAI * 0.48) / maxf(_t_arret - T_QUAI * 0.48 - T_FERMETURE - 10.0, 1.0), 0.0, 1.0)))


func _largeur_quai(_g: Dictionary) -> float:
	return L_QUAI


func _demi_plateforme(s: float) -> float:
	return 1.15 + entraxe * 0.5 * _t_evit_u(u_de_s(s))


## Plate-forme maçonnée et murs de soutènement de la voie : moellons assisés (motif calculé, celui des édifices), posés
## d'aplomb quel que soit le sens du mur — la face unie faisait un grand aplat sombre vue de près.
var _mat_maconnerie: StandardMaterial3D = null


func _matiere_ouvrages() -> Material:
	if _mat_maconnerie == null:
		_mat_maconnerie = (RemonteeKit.mat("andesite") as StandardMaterial3D).duplicate()
		_mat_maconnerie.albedo_color = Color(0.60, 0.59, 0.58)          # teinte du joint ; la pierre en garde 55 à 80 %
		if ResourceLoader.exists("res://cimes/edifices_domaine.gd"):
			_mat_maconnerie.albedo_texture = load("res://cimes/edifices_domaine.gd")._texture_moellons()
			_mat_maconnerie.uv1_triplanar = true
			_mat_maconnerie.uv1_world_triplanar = true
			_mat_maconnerie.uv1_triplanar_sharpness = 8.0
			_mat_maconnerie.uv1_scale = Vector3.ONE / (0.35 * 4.0)      # assises de 0,35 m — ESTIMÉ
			_mat_maconnerie.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	return _mat_maconnerie


## Pas de câble inférieur : les deux voitures pendent au même câble, par-dessus la poulie motrice.
func _cables_inferieurs() -> void:
	_cable_bas.clear()


func _regler_voie(vp: TrackBuilder) -> void:
	vp.cable_radius = float(reglage("diametre_cable", 33.0)) * 0.0005
	vp.sleeper_spacing = 0.90              # source
	vp.block_width = 0.80                  # deux demi-traverses jointives : une traverse métallique de 1,6 m — ESTIMÉ
	vp.sleeper_width = 0.20
	vp.sleeper_height = 0.09
	vp.rail_height = 0.125                 # rail léger de 1896 — ESTIMÉ
	vp.rail_head_width = 0.055
	vp.rail_foot_width = 0.10
	# le dessus des rails au niveau où les voitures sont posées (xf_rail : RAIL_SUR_CENTRE sous l'axe du tracé). La
	# traverse et le rail sont plus bas que ceux de la voie d'origine du constructeur : sans cela le champignon
	# restait 15,7 cm sous les roues
	vp.floor_y_local = -RAIL_SUR_CENTRE - (vp.slab_thickness + vp.sleeper_height - 0.01 + vp.rail_height)
	vp.ecartement_normal = true
	vp.slab_width = 2.3


# --- repères des gares ---------------------------------------------------------------------------------------------

## Repère de niveau au bout de la voie : origine sur les rails, X à droite en montant, Y vertical, −Z vers l'amont.
func _repere_bout(amont: bool) -> Transform3D:
	var xf: Transform3D = xf_rail(s_de_d(longueur_h()) if amont else 0.0)
	var u: Vector3 = Vector3(-xf.basis.z.x, 0.0, -xf.basis.z.z).normalized()
	return Transform3D(Basis(u.cross(Vector3.UP), Vector3.UP, -u), xf.origin)


## Point (x à droite, y au-dessus des rails du bout, t vers l'extérieur de la ligne) d'un repère de bout.
static func _p(F: Transform3D, amont: bool, x: float, y: float, t: float) -> Vector3:
	return F * Vector3(x, y, -t if amont else t)


func _bx(n: Node3D, taille: Vector3, F: Transform3D, c: Vector3, m: String, dur: bool = false) -> MeshInstance3D:
	var x: Transform3D = Transform3D(F.basis, c)
	if dur:
		_murs.append([taille, x])
	return RemonteeKit.boite(n, taille, x, m)


## Boîte donnée par ses bornes (x0..x1, y0..y1, t0..t1) dans un repère de bout.
func _bloc(n: Node3D, F: Transform3D, amont: bool, x0: float, x1: float, y0: float, y1: float, t0: float, t1: float, m: String, dur: bool = false) -> MeshInstance3D:
	return _bx(n, Vector3(absf(x1 - x0), absf(y1 - y0), absf(t1 - t0)), F, _p(F, amont, (x0 + x1) * 0.5, (y0 + y1) * 0.5, (t0 + t1) * 0.5), m, dur)


func _lampe(n: Node3D, p: Vector3, portee: float, energie: float) -> void:
	var g: MeshInstance3D = RemonteeKit.cylindre(n, 0.10, 0.07, 0.14, Transform3D(Basis.IDENTITY, p), "blanc_plaque", 10)
	g.material_override = VoitureFuniGradins.mat_lampe()
	g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	g.set_meta(MeshMerge.SANS_FUSION, true)
	RemonteeKit.boite(n, Vector3(0.012, 0.5, 0.012), Transform3D(Basis.IDENTITY, p + Vector3(0, 0.32, 0)), "acier_noir")
	RemonteeKit.cylindre(n, 0.02, 0.16, 0.06, Transform3D(Basis.IDENTITY, p + Vector3(0, 0.09, 0)), "vert_wagon_fonce", 10)
	if portee > 0.0:
		var l: OmniLight3D = OmniLight3D.new()
		l.position = p + Vector3(0, -0.15, 0)
		l.light_color = Color(1.0, 0.86, 0.62)
		l.light_energy = energie
		l.omni_range = portee
		l.shadow_enabled = false
		l.distance_fade_enabled = true
		l.distance_fade_begin = 90.0
		l.distance_fade_length = 30.0
		n.add_child(l)
		_lampes.append(l)


func _ecriteau(n: Node3D, x: Transform3D, texte: String, l: float, h: float, fond: String = "vert_wagon_fonce", encre: Color = Color(0.95, 0.94, 0.88), taille: int = 48) -> void:
	RemonteeKit.boite(n, Vector3(l, h, 0.03), x, fond)
	RemonteeKit.boite(n, Vector3(l + 0.06, h + 0.06, 0.02), Transform3D(x.basis, x.origin - x.basis.z * 0.006), "bois_verni")
	var t: MeshInstance3D = RemonteeKit.texte_fige(n, texte, taille, h * 0.55 / float(taille), encre, HORIZONTAL_ALIGNMENT_CENTER, true)
	if t != null:
		t.transform = Transform3D(x.basis, x.origin + x.basis.z * 0.018)
		t.set_meta(MeshMerge.SANS_FUSION, true)


## Fenêtre posée sur un mur (pas de trou) : cadre, petits bois, vitre sombre ; `x` : centre, Z vers l'extérieur du mur.
func _fenetre(n: Node3D, x: Transform3D, l: float, h: float, ep: float, cadre: String, carreaux: int = 2) -> void:
	RemonteeKit.boite(n, Vector3(l + 0.14, h + 0.14, ep), x, cadre)
	var v: MeshInstance3D = RemonteeKit.boite(n, Vector3(l, h, ep + 0.02), x, "vitrage_sombre")
	v.set_meta(MeshMerge.SANS_FUSION, true)
	v.material_override = VehiculeFunival.vitre_funi()
	RemonteeKit.boite(n, Vector3(l, h, ep - 0.06), x, "vitrage_sombre")
	for k in range(1, carreaux):
		RemonteeKit.boite(n, Vector3(0.035, h, ep + 0.03), Transform3D(x.basis, x * Vector3(-l * 0.5 + l * float(k) / float(carreaux), 0, 0)), cadre)
	RemonteeKit.boite(n, Vector3(l, 0.035, ep + 0.03), Transform3D(x.basis, x * Vector3(0, h * 0.15, 0)), cadre)


# --- gares : quais ---------------------------------------------------------------------------------------------------

## Escalier pas à pas depuis p dans la direction dirn : chaque pas de 0,28 m va vers `cible.call(q)` (hauteur voulue),
## de MARCHE_QUAI au plus ; s'arrête quand `fin.call(q)` est vrai et la hauteur atteinte.
func _escalier(p: Vector3, dirn: Vector3, cible: Callable, fin: Callable, pas_max: int = 140) -> Array:
	var pts: Array = []
	for _k in range(pas_max):
		var q: Vector3 = p + dirn * 0.28
		var c: float = float(cible.call(q)) + 0.02
		q.y = move_toward(p.y, c, MARCHE_QUAI - 0.01)
		pts.append(q)
		p = q
		if absf(q.y - c) < 0.01 and bool(fin.call(q)):
			break
	return pts


func _calculer_gare(g: Dictionary) -> void:
	super._calculer_gare(g)
	var amont: bool = String(g["genre"]) == "amont"
	var F: Transform3D = _repere_bout(amont)
	var inv: Transform3D = F.affine_inverse()
	var sorties: Dictionary = {}
	if not amont:
		# gare basse : on descend au sol du hall (au niveau du bout des rails), on le traverse, perron jusqu'au terrain
		var yh: float = F.origin.y + 0.15
		_y_h["aval"] = yh
		var t_fin: float = 0.3 + L_ACCUEIL + L_PORCHE
		for c in g["cotes"]:
			var e: Dictionary = g["paliers"][c][0]
			var dirn: Vector3 = (e["b"] as Basis).z
			var p: Vector3 = (e["p"] as Vector3) + dirn * (L_PALIER_QUAI * 0.5)
			var pts: Array = [p]
			pts.append_array(_escalier(p, dirn,
				func(q: Vector3) -> float: return yh - 0.02 if (inv * q).z < t_fin else _sol_l(q),
				func(q: Vector3) -> bool: return (inv * q).z > t_fin + 0.6))
			sorties[c] = pts
	else:
		# gare haute : palier du haut de plain-pied ; à droite la galerie longe la salle des machines jusqu'à la porte
		# du mur latéral, placée là où le terrain est au niveau de la galerie ; à gauche le palier s'arrête à la baie
		var l1: Array = g["paliers"][1]
		var yh2: float = (l1[l1.size() - 1]["p"] as Vector3).y
		_y_h["amont"] = yh2
		var xs: float = HX + EP_MUR + 0.4
		var t_porte: float = 6.0
		var ecart: float = INF
		var t: float = 2.0
		while t <= L_MACH - 1.5:
			var d: float = absf(_sol_l(_p(F, true, xs, 0.0, t)) - yh2)
			if d < ecart:
				ecart = d
				t_porte = t
			t += 0.5
		g["t_porte"] = t_porte
		for c2 in g["cotes"]:
			var l: Array = g["paliers"][c2]
			var e2: Dictionary = l[l.size() - 1]
			var dir2: Vector3 = -(e2["b"] as Basis).z
			var p2: Vector3 = (e2["p"] as Vector3) + dir2 * (L_PALIER_QUAI * 0.5)
			var pts2: Array = [p2]
			if int(c2) < 0:
				pts2.append(_p(F, true, -(HX - L_QUAI * 0.5), yh2 - F.origin.y, 0.45))
			else:
				var xq: float = HX - L_QUAI * 0.5
				pts2.append(_p(F, true, xq, yh2 - F.origin.y, t_porte))
				var p3: Vector3 = _p(F, true, HX - 0.2, yh2 - F.origin.y, t_porte)
				pts2.append(p3)
				pts2.append_array(_escalier(p3, F.basis.x,
					func(q: Vector3) -> float: return yh2 - 0.02 if (inv * q).x < HX + EP_MUR + 0.2 else _sol_l(q),
					func(q: Vector3) -> bool: return (inv * q).x > HX + EP_MUR + 0.8))
			sorties[c2] = pts2
	g["sortie"] = sorties


## Collisions du quai : une rampe continue d'un palier au suivant, à la pente de la voie (elle passe au niveau du
## plancher devant chaque portillon), demi-palier de niveau aux deux bouts, garde-corps du bord extérieur, escaliers de
## sortie. Les paliers de 1,5 m du funiculaire moderne se chevauchaient ici (compartiments tous les 1,43 m à 54,5 %) :
## des marches de 0,78 m, infranchissables à pied — on ne pouvait monter que dans le compartiment du bas.
func _formes_gare(g: Dictionary) -> Array:
	var r: Array = []
	var w: float = _largeur_quai(g)
	for c in g["cotes"]:
		var l: Array = g["paliers"][c]
		for k in range(l.size()):
			var e: Dictionary = l[k]
			var b: Basis = e["b"]
			var p: Vector3 = e["p"]
			if k == 0 or k == l.size() - 1:
				var sg: float = 1.0 if k == 0 else -1.0
				var pm: Vector3 = p + b.z * (sg * L_PALIER_QUAI * 0.25)
				r.append([Vector3(w, 0.5, L_PALIER_QUAI * 0.5 + 0.1), Transform3D(b, pm + Vector3(0, -0.25, 0))])
				r.append([Vector3(0.08, 1.1, L_PALIER_QUAI * 0.5), Transform3D(b, pm + b.x * (float(c) * (w * 0.5 - 0.04)) + Vector3(0, 0.55, 0))])
			if k + 1 < l.size():
				var p2: Vector3 = l[k + 1]["p"]
				var xr: Transform3D = _repere(p, p2)
				var lg: float = p.distance_to(p2)
				r.append([Vector3(w, 0.5, lg + 0.1), Transform3D(xr.basis, xr.origin - xr.basis.y * 0.25)])
				r.append([Vector3(0.08, 1.1, lg), Transform3D(xr.basis, xr.origin + xr.basis.x * (float(c) * (w * 0.5 - 0.04)) + xr.basis.y * 0.55)])
		var pts: Array = g["sortie"][c]
		for k2 in range(1, pts.size()):
			var xs: Transform3D = _repere(pts[k2 - 1], pts[k2])
			r.append([Vector3(w, 0.4, (pts[k2 - 1] as Vector3).distance_to(pts[k2]) + 0.06), Transform3D(xs.basis, xs.origin - xs.basis.y * 0.2)])
	return r


func _dessiner_gare(g: Dictionary) -> void:
	var n: Node3D = Node3D.new()
	n.name = "Gare_%s" % String(g["genre"])
	n.set_meta("portee_loin", true)
	_enfant(n)
	var amont: bool = String(g["genre"]) == "amont"
	var w: float = L_QUAI
	var Fb: Transform3D = _repere_bout(amont)
	var t_lim: float = 0.6 if amont else 0.3
	for c in g["cotes"]:
		var l: Array = g["paliers"][c]
		var fc: float = float(c)
		for k in range(l.size()):
			var e: Dictionary = l[k]
			var b: Basis = e["b"]
			var p: Vector3 = e["p"]
			# palier de pierre devant le portillon (court : les compartiments se suivent à 1,43 m dans la pente du
			# bas, des paliers de 1,5 m se chevauchaient en marches de 0,78 m), nez clair, massif maçonné jusqu'au sol ;
			# aux deux bouts du quai, le palier garde sa demi-longueur vers la sortie
			var l_bas: float = L_PALIER_QUAI * 0.5 if k == 0 else L_PALIER_H * 0.5
			var l_haut: float = L_PALIER_QUAI * 0.5 if k == l.size() - 1 else L_PALIER_H * 0.5
			var pc: Vector3 = p + b.z * ((l_bas - l_haut) * 0.5)
			RemonteeKit.boite(n, Vector3(w, 0.20, l_bas + l_haut), Transform3D(b, pc + Vector3(0, -0.10, 0)), "pierre")
			RemonteeKit.boite(n, Vector3(0.10, 0.05, l_bas + l_haut), Transform3D(b, pc - b.x * (fc * (w * 0.5 - 0.05)) + Vector3(0, -0.02, 0)), "joint_clair")
			var bas: float = minf(_sol_l(p - b.x * (w * 0.5)), _sol_l(p + b.x * (w * 0.5))) - 0.8
			var l_massif: float = l_bas + l_haut
			var c_massif: Vector3 = pc
			if k + 1 < l.size():
				var e2: Dictionary = l[k + 1]
				var a1: Vector3 = p - b.z * l_haut
				var a2: Vector3 = (e2["p"] as Vector3) + (e2["b"] as Basis).z * (L_PALIER_H * 0.5)
				_marches(n, a1, a2, w, b, "pierre")
				var run: float = Vector2(a2.x - a1.x, a2.z - a1.z).length()
				l_massif += run
				c_massif = pc - b.z * (run * 0.5)
			if p.y - 0.20 > bas:
				RemonteeKit.boite(n, Vector3(w, p.y - 0.20 - bas, l_massif + 0.02), Transform3D(b, Vector3(c_massif.x, (p.y - 0.20 + bas) * 0.5, c_massif.z)), "andesite")
		# main courante de fer le long du mur
		var m0: Vector3 = (l[0]["p"] as Vector3) + (l[0]["b"] as Basis).x * (fc * (w * 0.5 - 0.07)) + Vector3(0, 0.95, 0)
		var m1: Vector3 = (l[l.size() - 1]["p"] as Vector3) + (l[l.size() - 1]["b"] as Basis).x * (fc * (w * 0.5 - 0.07)) + Vector3(0, 0.95, 0)
		RemonteeKit.barre(n, m0, m1, 0.02, "vert_wagon_fonce", 6)
		var pts: Array = g["sortie"][c]
		var bs: Basis = (l[0]["b"] as Basis)
		for k2 in range(1, pts.size()):
			var q0: Vector3 = pts[k2 - 1]
			var q1: Vector3 = pts[k2]
			if absf(q1.y - q0.y) < 0.005:
				# de plain-pied : dalle de pierre jusqu'au mur du bâtiment (au-delà, c'est son sol)
				var ta: float = (Fb.affine_inverse() * q0).z * (-1.0 if amont else 1.0)
				var tb: float = (Fb.affine_inverse() * q1).z * (-1.0 if amont else 1.0)
				if ta < t_lim and absf(tb - ta) > 0.01:
					var q1c: Vector3 = q0.lerp(q1, clampf((t_lim - ta) / (tb - ta), 0.0, 1.0)) if tb > t_lim else q1
					var mc: Vector3 = (q0 + q1c) * 0.5
					var basc: float = minf(_sol_l(mc), q0.y - 0.3) - 0.5
					RemonteeKit.boite(n, Vector3(w, q0.y - basc, q0.distance_to(q1c)), Transform3D(bs, Vector3(mc.x, (q0.y + basc) * 0.5, mc.z)), "pierre")
				continue
			var mi: Vector3 = (q0 + q1) * 0.5
			var hm: float = maxf(q0.y, q1.y)
			var basm: float = minf(_sol_l(mi), hm - 0.3) - 0.4
			var d: Vector3 = Vector3(q1.x - q0.x, 0.0, q1.z - q0.z)
			var bm: Basis = bs if absf(d.normalized().dot(bs.z)) > 0.7 else Basis(bs.z, Vector3.UP, -bs.x)
			RemonteeKit.boite(n, Vector3(w, hm - basm, d.length() + 0.01), Transform3D(bm, Vector3(mi.x, (hm + basm) * 0.5, mi.z)), "pierre")
	_halle_des_quais(n, g, amont)
	var garder: Array = []
	for ch in n.get_children():
		if ch.has_meta(MeshMerge.SANS_FUSION) or ch is Light3D:
			garder.append(ch)
	MeshMerge.merge(n, garder, "Gare")


## Halle des quais, dans le repère de la voiture à l'arrêt (Y normal à la voie : les murs restent d'aplomb, leur
## arase et le faîtage suivent la pente). Ouverte du côté de la ligne ; pignon bardé de bois vert-de-gris.
func _halle_des_quais(n: Node3D, g: Dictionary, amont: bool) -> void:
	var X: Transform3D = xf_voiture(float(g["s"]), -1, 0)
	var sz: float = -1.0 if amont else 1.0             # vers le bout de la voie, le long de la pente
	var z_bout: float = sz * (r_demi_l + 2.0)
	var z_ligne: float = -sz * (r_demi_l + 3.2)
	var zc: float = (z_bout + z_ligne) * 0.5
	var lg: float = absf(z_bout - z_ligne)
	var xm: float = HX + EP_MUR * 0.5
	var y_bas: float = -1.6
	var y_arase: float = 5.0
	var y_faite: float = 6.5
	var niv: Basis = Basis(Vector3(X.basis.x.x, 0, X.basis.x.z).normalized(), Vector3.UP, Vector3(X.basis.z.x, 0, X.basis.z.z).normalized())
	for sx in [-1.0, 1.0]:
		var vitre: bool = not amont and sx > 0.0           # gare basse : grandes baies au nord (à droite en montant)
		if vitre:
			# allège, linteau, meneaux blancs d'aplomb, verre
			_bx(n, Vector3(EP_MUR, 3.0, lg), X, X * Vector3(sx * xm, y_bas + 1.5, zc), "crepi", true)
			_bx(n, Vector3(EP_MUR, 0.7, lg), X, X * Vector3(sx * xm, y_arase - 0.35, zc), "crepi")
			var v: MeshInstance3D = RemonteeKit.boite(n, Vector3(0.03, y_arase - 0.7 - (y_bas + 3.0), lg), Transform3D(X.basis, X * Vector3(sx * xm, (y_arase - 0.7 + y_bas + 3.0) * 0.5, zc)), "vitrage_sombre")
			v.material_override = VehiculeFunival.vitre_funi()
			v.set_meta(MeshMerge.SANS_FUSION, true)
			_murs.append([Vector3(0.1, 4.0, lg), Transform3D(X.basis, X * Vector3(sx * xm, 3.2, zc))])
			var nm: int = int(lg / 1.15)
			for im in range(nm + 1):
				var zm: float = z_ligne + (z_bout - z_ligne) * float(im) / float(nm)
				var pm: Vector3 = X * Vector3(sx * xm, (y_arase - 0.7 + y_bas + 3.0) * 0.5, zm)
				RemonteeKit.boite(n, Vector3(EP_MUR * 0.6, (y_arase - 0.7 - (y_bas + 3.0)) / niv.y.dot(X.basis.y) + 0.3, 0.09), Transform3D(niv, pm), "cabine_blanche")
			for ih in [0.33, 0.66]:
				RemonteeKit.boite(n, Vector3(EP_MUR * 0.5, 0.07, lg), Transform3D(X.basis, X * Vector3(sx * xm, lerpf(y_bas + 3.0, y_arase - 0.7, ih), zc)), "cabine_blanche")
		else:
			_bx(n, Vector3(EP_MUR, y_arase - y_bas, lg), X, X * Vector3(sx * xm, (y_arase + y_bas) * 0.5, zc), "crepi", true)
			# petites fenêtres d'aplomb, à cadre vert
			var nf: int = 4 if amont else 3
			for kf in range(nf):
				var zf: float = z_ligne + (z_bout - z_ligne) * (float(kf) + 0.6) / float(nf)
				var pf: Vector3 = X * Vector3(sx * xm, 3.1, zf)
				_fenetre(n, Transform3D(niv * Basis(Vector3.UP, PI * 0.5 * sx), pf), 1.3, 0.9, EP_MUR + 0.06, "vert_wagon_fonce", 3)
		# soubassement de pierre sombre, dehors
		RemonteeKit.boite(n, Vector3(0.06, 1.6, lg), Transform3D(X.basis, X * Vector3(sx * (xm + EP_MUR * 0.5 + 0.02), y_bas + 0.8, zc)), "andesite")
		# pan de toit : de l'arase au faîte, ardoise ; sablière et chevrons apparents dessous
		var e0: Vector3 = Vector3(sx * (xm + 0.45), y_arase - 0.18, zc)
		var f0: Vector3 = Vector3(0.0, y_faite, zc)
		var dx: Vector3 = (f0 - e0)
		var rot: Basis = Basis(Vector3.BACK, atan2(dx.y, dx.x))
		RemonteeKit.boite(n, Vector3(dx.length() + 0.1, 0.07, lg + 0.9), Transform3D(X.basis * rot, X * ((e0 + f0) * 0.5 + Vector3(0, 0.06, 0))), "ardoise")
		RemonteeKit.boite(n, Vector3(dx.length(), 0.03, lg + 0.7), Transform3D(X.basis * rot, X * ((e0 + f0) * 0.5)), "bois_fonce")
		RemonteeKit.boite(n, Vector3(0.14, 0.16, lg), Transform3D(X.basis, X * Vector3(sx * (xm - 0.05), y_arase + 0.02, zc)), "bois_fonce")
	# fermes de bois : entrait, poinçon, arbalétriers, contrefiches
	var nfe: int = int(lg / 3.2)
	for kf2 in range(nfe + 1):
		var zf2: float = z_ligne + (z_bout - z_ligne) * float(kf2) / float(nfe)
		RemonteeKit.boite(n, Vector3(2.0 * xm, 0.18, 0.14), Transform3D(X.basis, X * Vector3(0, y_arase + 0.02, zf2)), "bois_fonce")
		RemonteeKit.boite(n, Vector3(0.14, y_faite - y_arase - 0.1, 0.14), Transform3D(X.basis, X * Vector3(0, (y_faite + y_arase) * 0.5, zf2)), "bois_fonce")
		for sx2 in [-1.0, 1.0]:
			RemonteeKit.poutre(n, X * Vector3(sx2 * xm, y_arase + 0.05, zf2), X * Vector3(0, y_faite - 0.08, zf2), 0.12, 0.16, "bois_fonce", X.basis.y)
			RemonteeKit.poutre(n, X * Vector3(sx2 * xm * 0.5, y_arase + 0.1, zf2), X * Vector3(0, y_arase + 0.75, zf2), 0.08, 0.10, "bois_fonce", X.basis.y)
	RemonteeKit.boite(n, Vector3(0.14, 0.18, lg + 0.8), Transform3D(X.basis, X * Vector3(0, y_faite - 0.06, zc)), "bois_fonce")
	# pignon du côté de la ligne : bardage vertical vert-de-gris à rive festonnée, sous les rampants
	var np: int = 22
	for ip in range(np):
		var xp: float = (float(ip) + 0.5) / float(np) * 2.0 - 1.0
		var y_r: float = lerpf(y_faite, y_arase - 0.18, absf(xp)) - 0.05
		var y_b: float = y_arase - 0.55 + (0.07 if ip % 2 == 0 else 0.0)
		for zp in [z_ligne - sz * 0.35, z_bout + sz * 0.30]:
			RemonteeKit.boite(n, Vector3(2.0 * (xm + 0.4) / float(np) - 0.012, y_r - y_b, 0.035), Transform3D(X.basis, X * Vector3(xp * (xm + 0.4), (y_r + y_b) * 0.5, zp)), "vert_de_gris")
	for sx3 in [-1.0, 1.0]:
		RemonteeKit.poutre(n, X * Vector3(sx3 * (xm + 0.5), y_arase - 0.2, z_ligne - sz * 0.42), X * Vector3(0, y_faite + 0.06, z_ligne - sz * 0.42), 0.06, 0.20, "vert_de_gris", X.basis.y)
	# lampes suspendues aux entraits
	for kl in range(nfe):
		var zl: float = z_ligne + (z_bout - z_ligne) * (float(kl) + 0.5) / float(nfe)
		_lampe(n, X * Vector3(0.0, y_arase - 0.75, zl), 11.0 if kl % 2 == 0 else 0.0, 1.1)
	# écriteaux
	var xe: Transform3D = Transform3D(niv * Basis(Vector3.UP, PI * 0.5), X * Vector3(-(HX - 0.03), 2.9, zc))
	_ecriteau(n, xe, "DÉFENSE DE TRAVERSER LA VOIE", 2.6, 0.26)
	_ecriteau(n, Transform3D(xe.basis, X * Vector3(-(HX - 0.03), 2.9, zc + sz * 3.4)), "IL EST INTERDIT DE MONTER EN MARCHE", 2.9, 0.26)


# --- bâtiments -------------------------------------------------------------------------------------------------------

func _amenager_relief() -> void:
	if relief_trous == null or not is_instance_valid(relief_trous) or not is_inside_tree() or _volumes_halle.is_empty():
		return
	var l: Array = []
	for v in _volumes_halle:
		l.append(global_transform * (v as Transform3D))
	relief_trous.percer_volume("%s_halles" % name, l, true)


func _batiments() -> void:
	_volumes_halle.clear()
	var g: Node3D = Node3D.new()
	g.name = "Batiments"
	g.set_meta("portee_loin", true)
	_enfant(g)
	_gare_basse(g)
	await _pause("funiculaire ancien : gare basse")
	_gare_haute(g)
	await _pause("funiculaire ancien : gare haute")
	for d_pont in (reglage("ponts", []) as Array):
		_pont(g, s_de_u(float(d_pont)))
	var garder: Array = []
	for e in _roues_mach:
		garder.append(e[0])
	for ch in g.get_children():
		if ch.has_meta(MeshMerge.SANS_FUSION) or ch is Light3D:
			garder.append(ch)
	MeshMerge.merge(g, garder, "Batiments")


## Gare basse : butoir et balustrade de bois verni au bout de la voie, hall d'accueil (sol de mosaïque, caisse,
## banquettes), porche à poteaux blancs, pignon vert-de-gris, perron de pierre.
func _gare_basse(g: Node3D) -> void:
	var F: Transform3D = _repere_bout(false)
	var yh: float = float(_y_h.get("aval", F.origin.y + 0.15)) - F.origin.y
	var xo: float = HX + EP_MUR
	var t0: float = 0.3
	var t1: float = t0 + L_ACCUEIL
	var t2: float = t1 + L_PORCHE
	var h_mur: float = 3.5
	# sol le plus bas autour du bâtiment : le soubassement de pierre sombre y descend
	var bas: float = INF
	for q in [[-xo, t0], [xo, t0], [-xo, t2], [xo, t2], [0.0, t2]]:
		bas = minf(bas, _sol_l(_p(F, false, float(q[0]), 0.0, float(q[1]))) - F.origin.y)
	bas -= 0.6
	# butoir de bois, fosse sous le bout des rails
	_bloc(g, F, false, -0.8, 0.8, 0.0, 0.45, -0.15, 0.25, "bois_fonce", true)
	# dalle et mosaïque, soubassement
	_bloc(g, F, false, -xo, xo, yh - 0.25, yh, t0, t2, "mosaique", true)
	_bloc(g, F, false, -xo, xo, bas, yh - 0.25, t0 - 0.2, t2, "andesite")
	_bloc(g, F, false, -xo - 0.05, xo + 0.05, yh - 0.33, yh - 0.25, t0, t2 + 0.08, "pierre")
	# frise sombre de la mosaïque
	for sx in [-1.0, 1.0]:
		_bloc(g, F, false, sx * (HX - 0.35), sx * (HX - 0.25), yh, yh + 0.004, t0 + 0.3, t1 - 0.2, "andesite")
	_volumes_halle.append(Transform3D(Basis(F.basis.x * (xo - 0.12), Vector3(0.0, (h_mur + 0.2) * 0.5, 0.0), F.basis.z * ((t2 - t0) * 0.5 - 0.1)), _p(F, false, 0.0, yh + (h_mur + 0.2) * 0.5 - 0.1, (t0 + t2) * 0.5)))
	# murs latéraux du hall, enduits, à grandes fenêtres vert-de-gris
	for sx2 in [-1.0, 1.0]:
		_bloc(g, F, false, sx2 * HX, sx2 * xo, yh - 0.25, yh + h_mur, t0 - 0.3, t1, "crepi", true)
		for kf in range(2):
			var pf: Vector3 = _p(F, false, sx2 * (HX + EP_MUR * 0.5), yh + 1.85, t0 + 1.4 + 3.0 * float(kf))
			_fenetre(g, Transform3D(F.basis * Basis(Vector3.UP, PI * 0.5 * sx2), pf), 1.5, 1.9, EP_MUR + 0.06, "vert_de_gris", 3)
		# banquette de bois verni le long du mur
		_bloc(g, F, false, sx2 * (HX - 0.45), sx2 * (HX - 0.02), yh + 0.40, yh + 0.46, t0 + 0.6, t0 + 3.8, "bois_verni")
		_bloc(g, F, false, sx2 * (HX - 0.06), sx2 * (HX - 0.02), yh + 0.46, yh + 0.95, t0 + 0.6, t0 + 3.8, "bois_verni")
		for tp in [t0 + 0.7, t0 + 2.2, t0 + 3.7]:
			_bloc(g, F, false, sx2 * (HX - 0.42), sx2 * (HX - 0.36), yh, yh + 0.40, tp - 0.03, tp + 0.03, "fonte_noire")
		# affiche au mur
		_bloc(g, F, false, sx2 * (HX - 0.012), sx2 * (HX - 0.002), yh + 1.25, yh + 2.15, t1 - 1.3, t1 - 0.6, "creme_interieur")
	# balustrade de bois verni devant le bout de la voie (demi-cercle), balustres tournés
	var nb: int = 22
	var prec: Vector3 = Vector3.ZERO
	for ib in range(nb + 1):
		var a: float = PI * float(ib) / float(nb)
		var pb: Vector3 = _p(F, false, -1.15 * cos(a), yh, t0 + 0.25 + 1.0 * sin(a))
		RemonteeKit.cylindre(g, 0.022, 0.03, 0.86, Transform3D(Basis.IDENTITY, pb + Vector3(0, 0.45, 0)), "bois_verni", 8)
		if ib > 0:
			RemonteeKit.poutre(g, prec + Vector3(0, 0.92, 0), pb + Vector3(0, 0.92, 0), 0.09, 0.06, "bois_verni")
			RemonteeKit.poutre(g, prec + Vector3(0, 0.04, 0), pb + Vector3(0, 0.04, 0), 0.07, 0.05, "bois_verni")
		prec = pb
	_murs.append([Vector3(2.4, 1.0, 0.12), Transform3D(F.basis, _p(F, false, 0.0, yh + 0.5, t0 + 1.25))])
	for sx3 in [-1.0, 1.0]:
		_murs.append([Vector3(0.12, 1.0, 1.0), Transform3D(F.basis, _p(F, false, sx3 * 1.2, yh + 0.5, t0 + 0.75))])
		RemonteeKit.cylindre(g, 0.06, 0.07, 1.05, Transform3D(Basis.IDENTITY, _p(F, false, sx3 * 1.15, yh + 0.52, t0 + 0.25)), "bois_verni", 10)
	# caisse : guérite de bois verni vitrée au milieu du hall, écriteau
	_bloc(g, F, false, -0.9, 0.9, yh, yh + 1.05, t1 - 2.3, t1 - 0.9, "bois_verni", true)
	_bloc(g, F, false, -0.95, 0.95, yh + 1.05, yh + 1.10, t1 - 2.35, t1 - 0.85, "bois_fonce")
	for sx4 in [-1.0, 1.0]:
		for st in [t1 - 2.3, t1 - 0.9]:
			_bloc(g, F, false, sx4 * 0.9 - 0.035, sx4 * 0.9 + 0.035, yh + 1.10, yh + 2.25, st - 0.035, st + 0.035, "bois_verni")
	_bloc(g, F, false, -0.95, 0.95, yh + 2.25, yh + 2.40, t1 - 2.35, t1 - 0.85, "bois_verni")
	var vc: MeshInstance3D = _bloc(g, F, false, -0.88, 0.88, yh + 1.10, yh + 2.25, t1 - 2.28, t1 - 0.92, "vitrage_sombre")
	vc.material_override = VehiculeFunival.vitre_funi()
	vc.set_meta(MeshMerge.SANS_FUSION, true)
	_ecriteau(g, Transform3D(F.basis, _p(F, false, 0.0, yh + 2.33, t1 - 0.83)), "BILLETS", 0.9, 0.13, "creme_interieur", Color(0.10, 0.10, 0.10))
	# cloison de menuiserie vernie entre le hall et le porche : poteaux, imposte vitrée, passages des deux côtés
	for xpo in [-xo + 0.1, -(HX - L_QUAI) + 0.07, HX - L_QUAI - 0.07, xo - 0.1]:
		_bloc(g, F, false, xpo - 0.08, xpo + 0.08, yh, yh + h_mur, t1 - 0.08, t1 + 0.08, "bois_verni", true)
	_bloc(g, F, false, -xo, xo, yh + 2.3, yh + 2.42, t1 - 0.07, t1 + 0.07, "bois_verni")
	_bloc(g, F, false, -xo, xo, yh + h_mur - 0.12, yh + h_mur, t1 - 0.07, t1 + 0.07, "bois_verni")
	_bloc(g, F, false, -(HX - L_QUAI), HX - L_QUAI, yh, yh + 1.0, t1 - 0.04, t1 + 0.04, "bois_verni", true)
	var vi: MeshInstance3D = _bloc(g, F, false, -xo + 0.2, xo - 0.2, yh + 2.42, yh + h_mur - 0.12, t1 - 0.012, t1 + 0.012, "vitrage_sombre")
	vi.material_override = VehiculeFunival.vitre_funi()
	vi.set_meta(MeshMerge.SANS_FUSION, true)
	for km in range(1, 8):
		var xmn: float = -xo + 2.0 * xo * float(km) / 8.0
		_bloc(g, F, false, xmn - 0.025, xmn + 0.025, yh + 2.42, yh + h_mur - 0.12, t1 - 0.03, t1 + 0.03, "bois_verni")
	# porche : poteaux blancs, garde-corps vert-de-gris entre les passages, linteau
	for xpo2 in [-xo + 0.1, -(HX - L_QUAI) + 0.07, HX - L_QUAI - 0.07, xo - 0.1]:
		_bloc(g, F, false, xpo2 - 0.09, xpo2 + 0.09, yh, yh + h_mur, t2 - 0.22, t2 - 0.04, "cabine_blanche", true)
	_bloc(g, F, false, -xo, xo, yh + h_mur - 0.3, yh + h_mur, t2 - 0.22, t2 - 0.04, "cabine_blanche")
	_bloc(g, F, false, -(HX - L_QUAI), HX - L_QUAI, yh + 0.92, yh + 0.98, t2 - 0.17, t2 - 0.09, "vert_de_gris")
	_murs.append([Vector3(2.0 * (HX - L_QUAI), 1.0, 0.1), Transform3D(F.basis, _p(F, false, 0.0, yh + 0.5, t2 - 0.13))])
	for kb in range(13):
		var xb: float = -(HX - L_QUAI) + 0.1 + 2.0 * (HX - L_QUAI - 0.1) * float(kb) / 12.0
		_bloc(g, F, false, xb - 0.015, xb + 0.015, yh + 0.05, yh + 0.92, t2 - 0.145, t2 - 0.115, "vert_de_gris")
	for sx5 in [-1.0, 1.0]:
		_bloc(g, F, false, sx5 * xo - sx5 * 0.16, sx5 * xo - sx5 * 0.10, yh + 0.92, yh + 0.98, t1 + 0.1, t2 - 0.2, "vert_de_gris")
		_murs.append([Vector3(0.1, 1.0, L_PORCHE - 0.3), Transform3D(F.basis, _p(F, false, sx5 * (xo - 0.13), yh + 0.5, (t1 + t2) * 0.5))])
		for kb2 in range(8):
			var tb: float = t1 + 0.2 + (L_PORCHE - 0.5) * float(kb2) / 7.0
			_bloc(g, F, false, sx5 * xo - sx5 * 0.145, sx5 * xo - sx5 * 0.115, yh + 0.05, yh + 0.92, tb - 0.015, tb + 0.015, "vert_de_gris")
	# plafond de lambris, toit à deux pans d'ardoise (faîtage de niveau, dans l'axe), pignon de façade
	_bloc(g, F, false, -xo, xo, yh + h_mur, yh + h_mur + 0.05, t0 - 0.3, t2, "creme_interieur")
	var y_e: float = yh + h_mur + 0.05
	var y_f: float = y_e + 1.75
	var deb: float = 0.55
	for sx6 in [-1.0, 1.0]:
		var e0: Vector3 = Vector3(sx6 * (xo + deb), y_e - 0.2, 0.0)
		var dv: Vector3 = Vector3(0.0, y_f, 0.0) - e0
		var rot: Basis = Basis(Vector3.BACK, atan2(dv.y, dv.x))
		var cm: Vector3 = _p(F, false, e0.x * 0.5, (e0.y + y_f) * 0.5 + 0.05, (t0 - 0.3 + t2 + 0.5) * 0.5)
		RemonteeKit.boite(g, Vector3(dv.length() + 0.1, 0.08, t2 + 0.5 - (t0 - 0.3) + 0.3), Transform3D(F.basis * rot, cm), "ardoise")
		RemonteeKit.poutre(g, _p(F, false, sx6 * (xo + deb + 0.03), y_e - 0.2, t2 + 0.62), _p(F, false, 0.0, y_f + 0.07, t2 + 0.62), 0.07, 0.22, "vert_de_gris", Vector3.UP)
	var np: int = 24
	for ip in range(np):
		var xp: float = (float(ip) + 0.5) / float(np) * 2.0 - 1.0
		var y_r: float = lerpf(y_f, y_e - 0.2, absf(xp)) - 0.04
		var y_b: float = y_e - 0.05 + (0.08 if ip % 2 == 0 else 0.0)
		if y_r - y_b > 0.03:
			_bloc(g, F, false, (xp - 1.0 / float(np)) * (xo + deb) + 0.006, (xp + 1.0 / float(np)) * (xo + deb) - 0.006, y_b, y_r, t2 + 0.50, t2 + 0.54, "vert_de_gris")
	_ecriteau(g, Transform3D(F.basis, _p(F, false, 0.0, yh + h_mur - 0.75, t2 - 0.02)), "Funiculaire", 2.2, 0.46, "creme_interieur", Color(0.13, 0.42, 0.40), 72)        # (enseigne claire à lettres vert d'eau, d'après les photos)
	_ecriteau(g, Transform3D(F.basis, _p(F, false, 0.0, yh + 2.9, t0 + 0.2)), "ACCÈS AUX VOITURES", 1.9, 0.22)
	# lampes du hall et du porche
	_lampe(g, _p(F, false, 0.0, yh + h_mur - 0.75, t0 + 2.6), 10.0, 1.2)
	_lampe(g, _p(F, false, -1.9, yh + h_mur - 0.75, t1 - 1.2), 0.0, 0.0)
	_lampe(g, _p(F, false, 1.9, yh + h_mur - 0.75, t1 - 1.2), 0.0, 0.0)
	_lampe(g, _p(F, false, 0.0, yh + h_mur - 0.75, t1 + 1.2), 7.0, 0.9)
	# perron : marches de pierre sur toute la largeur, au droit des deux escaliers de sortie
	if not gares.is_empty() and (gares[0] as Dictionary).has("sortie"):
		var pts: Array = gares[0]["sortie"][1]
		var inv: Transform3D = F.affine_inverse()
		for k in range(1, pts.size()):
			var q0: Vector3 = inv * (pts[k - 1] as Vector3)
			var q1: Vector3 = inv * (pts[k] as Vector3)
			if q1.z > t2 and absf(q1.y - q0.y) > 0.005:
				var hm: float = maxf(q0.y, q1.y)
				_bloc(g, F, false, -(HX - L_QUAI) - 0.02, HX - L_QUAI + 0.02, hm - 0.6, hm, q0.z, q1.z + 0.01, "pierre", true)


## Gare haute : bâtiment de moellons de basalte au bout de la voie. Au milieu, en contrebas, la salle des machines ;
## à droite la galerie des voyageurs (au niveau du palier du haut) la longe jusqu'à la porte ; au-dessus du bout de
## la voie, la baie du poste de conduite.
func _gare_haute(g: Node3D) -> void:
	var F: Transform3D = _repere_bout(true)
	var gd: Dictionary = gares[gares.size() - 1]
	var yh: float = float(_y_h.get("amont", F.origin.y)) - F.origin.y
	var ym: float = -H_MACH
	var xo: float = HX + EP_MUR
	var ep: float = 0.45
	var t0: float = 0.6
	var t1: float = t0 + L_MACH
	var y_haut: float = maxf(yh + 3.4, 4.2)
	var t_porte: float = float(gd.get("t_porte", 6.0))
	var pierre: String = "andesite"
	# butoir
	_bloc(g, F, true, -0.8, 0.8, 0.0, 0.45, -0.15, 0.25, "bois_fonce", true)
	# le relief est ôté dans le bâtiment (creusé dans la pente)
	_volumes_halle.append(Transform3D(Basis(F.basis.x * ((xo - X_MACH) * 0.5 - 0.15), Vector3(0.0, (y_haut - ym) * 0.5 + 0.2, 0.0), F.basis.z * (L_MACH * 0.5 - 0.15)), _p(F, true, (xo + X_MACH) * 0.5, (y_haut + ym) * 0.5, (t0 + t1) * 0.5)))
	# sol des machines (dalle), fosses des poulies
	_bloc(g, F, true, X_MACH, xo, ym - 0.4, ym, t0, t1, "beton", true)
	_bloc(g, F, true, -0.5, 0.5, ym, ym + 0.006, t0 + 0.3, t1 - 0.5, "noir_mat")
	# mur du côté des quais (t0), percé : passage du câble, baie du poste de conduite, porte de la galerie à droite,
	# baie sur les machines à gauche
	_bloc(g, F, true, X_MACH, -HX, ym, y_haut, t0 - ep * 0.5, t0 + ep * 0.5, pierre, true)
	_bloc(g, F, true, -HX, -(HX - L_QUAI), ym, yh + 0.95, t0 - ep * 0.5, t0 + ep * 0.5, pierre, true)
	_bloc(g, F, true, -HX, -(HX - L_QUAI), yh + 2.15, y_haut, t0 - ep * 0.5, t0 + ep * 0.5, pierre)
	_bloc(g, F, true, -(HX - L_QUAI), -0.7, ym, y_haut, t0 - ep * 0.5, t0 + ep * 0.5, pierre, true)
	_bloc(g, F, true, -0.7, 0.7, ym, -0.9, t0 - ep * 0.5, t0 + ep * 0.5, pierre, true)
	_bloc(g, F, true, -0.7, 0.7, 1.0, 1.75, t0 - ep * 0.5, t0 + ep * 0.5, pierre)
	_bloc(g, F, true, -0.7, 0.7, 2.95, y_haut, t0 - ep * 0.5, t0 + ep * 0.5, pierre)
	_bloc(g, F, true, 0.7, HX - L_QUAI, ym, y_haut, t0 - ep * 0.5, t0 + ep * 0.5, pierre, true)
	_bloc(g, F, true, HX - L_QUAI, HX, ym, yh - 0.2, t0 - ep * 0.5, t0 + ep * 0.5, pierre)
	_bloc(g, F, true, HX - L_QUAI, HX, yh + 2.15, y_haut, t0 - ep * 0.5, t0 + ep * 0.5, pierre)
	_bloc(g, F, true, HX, xo, ym, y_haut, t0 - ep * 0.5, t0 + ep * 0.5, pierre, true)
	# baie du poste de conduite : châssis blanc, verre, lueur du pupitre
	var vp: MeshInstance3D = _bloc(g, F, true, -0.7, 0.7, 1.75, 2.95, t0 - 0.02, t0 + 0.02, "vitrage_sombre")
	vp.material_override = VehiculeFunival.vitre_funi()
	vp.set_meta(MeshMerge.SANS_FUSION, true)
	for xc in [-0.7, 0.0, 0.7]:
		_bloc(g, F, true, xc - 0.03, xc + 0.03, 1.75, 2.95, t0 - 0.05, t0 + 0.05, "cabine_blanche")
	_bloc(g, F, true, -0.7, 0.7, 1.72, 1.78, t0 - 0.05, t0 + 0.05, "cabine_blanche")
	_bloc(g, F, true, -0.6, 0.6, 1.35, 1.75, t0 + 0.5, t0 + 1.0, "bois_verni")           # pupitre
	_bloc(g, F, true, -1.3, 1.3, 1.25, 1.35, t0 + 0.2, t0 + 1.9, "bois_fonce")           # plancher du poste
	_ecriteau(g, Transform3D(F.basis, _p(F, true, 0.0, 3.25, t0 - ep * 0.5 - 0.02)), "1898", 0.8, 0.30, "andesite", Color(0.93, 0.92, 0.86))
	_ecriteau(g, Transform3D(F.basis, _p(F, true, -(HX - L_QUAI * 0.5), yh + 2.38, t0 - ep * 0.5 - 0.02)), "SALLE DES MACHINES", 1.5, 0.18)
	_ecriteau(g, Transform3D(F.basis, _p(F, true, HX - L_QUAI * 0.5, yh + 2.38, t0 - ep * 0.5 - 0.02)), "SORTIE", 0.9, 0.18)
	# mur du fond, mur de gauche, mur de droite (porte de la galerie), refend bas sous la galerie
	_bloc(g, F, true, X_MACH, xo, ym, y_haut, t1 - ep * 0.5, t1 + ep * 0.5, pierre, true)
	_bloc(g, F, true, X_MACH - ep * 0.5, X_MACH + ep * 0.5, ym, y_haut, t0, t1, pierre, true)
	_bloc(g, F, true, xo - ep * 0.5, xo + ep * 0.5, ym, y_haut, t0, t_porte - 0.65, pierre, true)
	_bloc(g, F, true, xo - ep * 0.5, xo + ep * 0.5, ym, y_haut, t_porte + 0.65, t1, pierre, true)
	_bloc(g, F, true, xo - ep * 0.5, xo + ep * 0.5, ym, yh - 0.2, t_porte - 0.65, t_porte + 0.65, pierre)
	_bloc(g, F, true, xo - ep * 0.5, xo + ep * 0.5, yh + 2.15, y_haut, t_porte - 0.65, t_porte + 0.65, pierre)
	_bloc(g, F, true, xo - 0.30, xo + 0.30, yh + 2.15, yh + 2.33, t_porte - 0.85, t_porte + 0.85, "pierre")        # linteau
	# galerie : plancher de bois sur consoles de fonte, garde-corps de fer côté machines
	var xg: float = HX - L_QUAI
	_bloc(g, F, true, xg, xo, yh - 0.2, yh, t0, t1 - ep * 0.5, "bois_fonce", true)
	var tc: float = t0 + 1.0
	while tc < t1 - 0.5:
		_bloc(g, F, true, xg + 0.02, xg + 0.14, ym, yh - 0.2, tc - 0.06, tc + 0.06, "fonte_noire")
		RemonteeKit.barre(g, _p(F, true, xg + 0.03, yh, tc), _p(F, true, xg + 0.03, yh + 1.05, tc), 0.016, "vert_wagon_fonce", 6)
		tc += 1.6
	for yr in [0.35, 0.70, 1.05]:
		RemonteeKit.barre(g, _p(F, true, xg + 0.03, yh + yr, t0 + ep * 0.5), _p(F, true, xg + 0.03, yh + yr, t1 - ep * 0.5), 0.018 if yr > 1.0 else 0.010, "vert_wagon_fonce", 6)
	_murs.append([Vector3(0.1, 1.1, L_MACH), Transform3D(F.basis, _p(F, true, xg + 0.03, yh + 0.55, (t0 + t1) * 0.5))])
	# intérieur : soubassement peint en jaune, haut blanc
	var xi: float = X_MACH + ep * 0.5
	_bloc(g, F, true, xi, xi + 0.01, ym, ym + 1.3, t0 + ep * 0.5, t1 - ep * 0.5, "jaune_mur")
	_bloc(g, F, true, xi, xi + 0.01, ym + 1.3, y_haut, t0 + ep * 0.5, t1 - ep * 0.5, "crepi")
	_bloc(g, F, true, xi, xg, ym, ym + 1.3, t1 - ep * 0.5 - 0.01, t1 - ep * 0.5, "jaune_mur")
	_bloc(g, F, true, xi, xo - ep * 0.5, ym + 1.3, y_haut, t1 - ep * 0.5 - 0.01, t1 - ep * 0.5, "crepi")
	_bloc(g, F, true, X_MACH + ep * 0.5, -0.7, ym, ym + 1.3, t0 + ep * 0.5, t0 + ep * 0.5 + 0.01, "jaune_mur")
	_bloc(g, F, true, X_MACH + ep * 0.5, -0.7, ym + 1.3, y_haut, t0 + ep * 0.5, t0 + ep * 0.5 + 0.01, "crepi")
	# fenêtres à volets verts (dehors) : mur de gauche et mur du fond
	for kf in range(3):
		var pf: Vector3 = _p(F, true, X_MACH, maxf(yh + 1.5, 1.6), t0 + 2.2 + 3.6 * float(kf))
		_fenetre(g, Transform3D(F.basis * Basis(Vector3.UP, -PI * 0.5), pf), 1.0, 1.5, ep + 0.06, "vert_wagon_fonce", 2)
		for sv in [-1.0, 1.0]:
			_bloc(g, F, true, X_MACH - ep * 0.5 - 0.05, X_MACH - ep * 0.5 - 0.01, maxf(yh + 1.5, 1.6) - 0.8, maxf(yh + 1.5, 1.6) + 0.8, t0 + 2.2 + 3.6 * float(kf) + sv * 0.82 - 0.25, t0 + 2.2 + 3.6 * float(kf) + sv * 0.82 + 0.25, "vert_wagon_fonce")
	for kf2 in range(2):
		var pf2: Vector3 = _p(F, true, -3.4 + 3.6 * float(kf2), maxf(yh + 1.5, 1.6), t1)
		_fenetre(g, Transform3D(F.basis * Basis(Vector3.UP, PI), pf2), 1.0, 1.5, ep + 0.06, "vert_wagon_fonce", 2)
	# plafond de planches, toit d'ardoise à deux pans (faîtage en travers de la ligne)
	_bloc(g, F, true, X_MACH, xo, y_haut, y_haut + 0.06, t0, t1, "bois_fonce")
	var y_f: float = y_haut + 2.3
	var tm: float = (t0 + t1) * 0.5
	for st in [-1.0, 1.0]:
		var dt: float = L_MACH * 0.5 + 0.7
		var rot: Basis = Basis(Vector3.RIGHT, -st * atan2(y_f - (y_haut - 0.2), dt))
		var lgp: float = sqrt(dt * dt + (y_f - y_haut + 0.2) * (y_f - y_haut + 0.2))
		RemonteeKit.boite(g, Vector3(xo - X_MACH + 1.3, 0.08, lgp + 0.1), Transform3D(F.basis * rot, _p(F, true, (xo + X_MACH) * 0.5, (y_f + y_haut - 0.2) * 0.5 + 0.05, tm + st * dt * 0.5)), "ardoise")
	for xp in [X_MACH, xo]:
		var np: int = 14
		for ip in range(np):
			var tp: float = (float(ip) + 0.5) / float(np) * 2.0 - 1.0
			var y_r: float = lerpf(y_f, y_haut, absf(tp))
			_bloc(g, F, true, xp - ep * 0.5, xp + ep * 0.5, y_haut, y_r, tm + (tp - 1.0 / float(np)) * L_MACH * 0.5, tm + (tp + 1.0 / float(np)) * L_MACH * 0.5, pierre)
	# lampes : salle des machines, galerie
	_lampe(g, _p(F, true, -1.6, y_haut - 0.8, t0 + 3.4), 13.0, 1.5)
	_lampe(g, _p(F, true, -1.6, y_haut - 0.8, t0 + 8.2), 13.0, 1.5)
	_lampe(g, _p(F, true, xg + 0.8, y_haut - 0.8, tm), 0.0, 0.0)
	_machinerie(g, F)


## Salle des machines. Le câble entre au ras des rails, passe sur la poulie de guidage qui le rabat, s'enroule par le
## bas sur la poulie motrice (première gorge), va à la contre-poulie, revient à la poulie motrice (seconde gorge) et
## repart vers la voie. Chaque organe tourne de (rapport / rayon) radians par mètre de câble.
func _machinerie(g: Node3D, F: Transform3D) -> void:
	var ym: float = -H_MACH
	var axe: Basis = F.basis * Basis(Vector3.BACK, PI * 0.5)        # Y local = −X du bâtiment (arbres en travers)
	var w_m: float = 1.0 / R_MOTRICE                                # rad par mètre de câble
	# centres (t depuis le bout de la voie, y au-dessus des rails du bout)
	var t_g: float = 2.6
	var y_g: float = 0.12 - R_GUIDE
	var t_c: float = 5.6
	var y_c: float = -0.75
	var t_mo: float = 9.2
	var y_mo: float = -0.2
	# poulie motrice : deux gorges, rayons en croix de fonte, couronne à chevrons sur le flanc gauche, bande de frein
	var pm: Node3D = _roue(g, _p(F, true, 0.0, y_mo, t_mo), axe, R_MOTRICE, 0.44, "fonte_noire")
	for yf in [-0.23, 0.0, 0.23]:
		RemonteeKit.roue_ajouree(pm, R_MOTRICE + 0.06, 0.03, Transform3D(Basis.IDENTITY, Vector3(0, yf, 0)), "fonte_noire")
	_denture(pm, R_COURONNE, 0.22, 0.36, 96, true, "fonte_noire")
	pm.name = "PoulieMotrice"
	MeshMerge.merge(pm, [], "PoulieMotrice")
	_roues_mach.append([pm, -w_m, 0.0])
	# bande du frein d'urgence entre les deux gorges (fixe), levier et contrepoids
	RemonteeKit.tube(g, RemonteeKit.arc(_p(F, true, 0.0, y_mo, t_mo), -F.basis.z, Vector3.UP, R_MOTRICE + 0.075, -0.3, PI + 0.3, 24), 0.035, "cuir_courroie", 5)
	RemonteeKit.poutre(g, _p(F, true, 0.42, y_mo - 0.4, t_mo + R_MOTRICE + 0.05), _p(F, true, 0.42, y_mo - 0.25, t_mo + R_MOTRICE + 0.8), 0.06, 0.08, "acier_noir")
	_bloc(g, F, true, 0.28, 0.56, y_mo - 0.75, y_mo - 0.3, t_mo + R_MOTRICE + 0.6, t_mo + R_MOTRICE + 0.85, "fonte_noire")
	# contre-poulie, légèrement inclinée (elle fait passer le câble d'une gorge à l'autre)
	var pc: Node3D = _roue(g, _p(F, true, 0.0, y_c, t_c), axe * Basis(Vector3.FORWARD, 0.06), R_CONTRE, 0.12, "fonte_noire")
	pc.name = "ContrePoulie"
	MeshMerge.merge(pc, [], "ContrePoulie")
	_roues_mach.append([pc, -1.0 / R_CONTRE, 0.0])
	# poulie de guidage
	var pg: Node3D = _roue(g, _p(F, true, -0.14, y_g, t_g), axe, R_GUIDE, 0.14, "fonte_noire")
	pg.name = "PoulieGuidage"
	MeshMerge.merge(pg, [], "PoulieGuidage")
	_roues_mach.append([pg, 1.0 / R_GUIDE, 0.0])
	# paliers et bâtis de fonte des trois poulies
	for e in [[t_mo, y_mo, 0.62], [t_c, y_c, 0.40], [t_g, y_g, 0.44]]:
		for sx2 in [-1.0, 1.0]:
			_bloc(g, F, true, sx2 * float(e[2]) - 0.11, sx2 * float(e[2]) + 0.11, ym, float(e[1]) + 0.16, float(e[0]) - 0.28, float(e[0]) + 0.28, "vert_wagon_fonce")
			_bloc(g, F, true, sx2 * float(e[2]) - 0.14, sx2 * float(e[2]) + 0.14, float(e[1]) - 0.14, float(e[1]) + 0.18, float(e[0]) - 0.20, float(e[0]) + 0.20, "fonte_noire")
		RemonteeKit.barre(g, _p(F, true, -float(e[2]) - 0.2, float(e[1]), float(e[0])), _p(F, true, float(e[2]) + 0.2, float(e[1]), float(e[0])), 0.09, "acier", 12)
	# second étage : pignon à chevrons sur la couronne, arbre intermédiaire
	var r_p2: float = R_COURONNE / K_ETAGE2
	var ang: float = deg_to_rad(20.0)
	var t_2: float = t_mo - (R_COURONNE + r_p2) * cos(ang)
	var y_2: float = y_mo - (R_COURONNE + r_p2) * sin(ang)
	var a2: Node3D = _arbre(g, _p(F, true, -1.45, y_2, t_2), axe, 2.6, 0.065)
	_denture(a2, r_p2, 0.24, -1.45 + 0.36, 10, true, "acier")          # (Y local = −X : au droit de la couronne, x = −0,36)
	RemonteeKit.cylindre(a2, r_p2 - 0.03, r_p2 - 0.03, 0.26, Transform3D(Basis.IDENTITY, Vector3(0, -1.45 + 0.36, 0)), "acier", 14)
	# roue du premier étage, à dents de bois, sur le même arbre ; ancien tambour de frein à mâchoires à côté
	var x_r1: float = -1.75
	var y_r1l: float = -1.45 - x_r1          # position le long de l'arbre (Y local = −X)
	RemonteeKit.roue_ajouree(a2, R_ROUE1 - 0.05, 0.16, Transform3D(Basis.IDENTITY, Vector3(0, y_r1l, 0)), "fonte_noire")
	_denture(a2, R_ROUE1, 0.16, y_r1l, 60, false, "dent_bois")
	RemonteeKit.cylindre(a2, 0.32, 0.32, 0.14, Transform3D(Basis.IDENTITY, Vector3(0, y_r1l + 0.45, 0)), "fonte_noire", 20)
	a2.name = "ArbreIntermediaire"
	MeshMerge.merge(a2, [], "ArbreIntermediaire")
	_roues_mach.append([a2, w_m * K_ETAGE2, 0.0])
	# arbre du tambour : pignon droit, volant du frein de service, poulie de courroie
	var r_p1: float = R_ROUE1 / K_ETAGE1
	var t_1: float = t_2 - (R_ROUE1 + r_p1)
	var a1: Node3D = _arbre(g, _p(F, true, -2.55, y_2, t_1), axe, 2.5, 0.055)
	var yl1: float = -2.55 - x_r1
	_denture(a1, r_p1, 0.18, yl1, 12, false, "acier")
	RemonteeKit.cylindre(a1, r_p1 - 0.025, r_p1 - 0.025, 0.18, Transform3D(Basis.IDENTITY, Vector3(0, yl1, 0)), "acier", 12)
	RemonteeKit.cylindre(a1, 0.42, 0.42, 0.10, Transform3D(Basis.IDENTITY, Vector3(0, -2.55 + 2.35, 0)), "galva_sombre", 24)       # volant du frein
	var x_t: float = -3.25
	RemonteeKit.cylindre(a1, R_TAMBOUR, R_TAMBOUR, 0.36, Transform3D(Basis.IDENTITY, Vector3(0, -2.55 - x_t, 0)), "galva_sombre", 32)
	for kr in range(3):
		RemonteeKit.boite(a1, Vector3(2.0 * R_TAMBOUR - 0.04, 0.38, 0.07), Transform3D(Basis(Vector3.UP, PI * float(kr) / 3.0), Vector3(0, -2.55 - x_t, 0)), "fonte_noire")
	a1.name = "ArbreTambour"
	MeshMerge.merge(a1, [], "ArbreTambour")
	_roues_mach.append([a1, -w_m * K_ETAGE2 * K_ETAGE1, 0.0])
	# étrier du frein de service sur son volant, paliers des deux arbres sur socles maçonnés
	_bloc(g, F, true, -2.42, -2.28, y_2 + 0.30, y_2 + 0.62, t_1 - 0.16, t_1 + 0.16, "rouge_carmin")
	for e2 in [[-0.72, t_2], [-1.3, t_2], [-2.6, t_2], [-1.45, t_1], [-2.85, t_1], [-3.65, t_1]]:
		_bloc(g, F, true, float(e2[0]) - 0.12, float(e2[0]) + 0.12, ym, y_2 - 0.10, float(e2[1]) - 0.22, float(e2[1]) + 0.22, "beton")
		_bloc(g, F, true, float(e2[0]) - 0.10, float(e2[0]) + 0.10, y_2 - 0.12, y_2 + 0.13, float(e2[1]) - 0.16, float(e2[1]) + 0.16, "fonte_noire")
	# moteur : la courroie donne le dernier rapport (490 tr/min à la vitesse de la fiche)
	var k_total: float = TOURS_MOTEUR * TAU / 60.0 / (V_FICHE_MACH * w_m)
	var r_mot: float = R_TAMBOUR * K_ETAGE2 * K_ETAGE1 / k_total
	var t_m: float = 2.0
	var y_m: float = ym + 0.75
	var am: Node3D = _arbre(g, _p(F, true, x_t + 0.3, y_m, t_m), axe, 1.2, 0.045)
	RemonteeKit.cylindre(am, r_mot, r_mot, 0.38, Transform3D(Basis.IDENTITY, Vector3(0, 0.3, 0)), "galva_sombre", 24)
	RemonteeKit.boite(am, Vector3(2.0 * r_mot - 0.04, 0.40, 0.05), Transform3D(Basis.IDENTITY, Vector3(0, 0.3, 0)), "fonte_noire")
	am.name = "ArbreMoteur"
	MeshMerge.merge(am, [], "ArbreMoteur")
	_roues_mach.append([am, -w_m * k_total, 0.0])
	for km in range(2):
		# carcasse ronde à ailettes sur semelle, bornes de laiton ; le second moteur (secours) est à l'arrêt
		var xm: float = x_t + 0.65 if km == 0 else x_t - 1.15
		var cm: Vector3 = _p(F, true, xm, y_m, t_m + (0.0 if km == 0 else 0.2))
		RemonteeKit.cylindre(g, 0.46, 0.46, 0.62, Transform3D(axe, cm), "vert_wagon_fonce", 24)
		for ka in range(5):
			RemonteeKit.cylindre(g, 0.49, 0.49, 0.03, Transform3D(axe, cm + F.basis.x * (-0.24 + 0.12 * float(ka))), "fonte_noire", 24)
		RemonteeKit.boite(g, Vector3(0.9, 0.12, 1.1), Transform3D(F.basis, cm + Vector3(0, -0.52, 0)), "fonte_noire")
		RemonteeKit.boite(g, Vector3(1.0, 0.17, 1.3), Transform3D(F.basis, cm + Vector3(0, -0.665, 0)), "beton")
		RemonteeKit.boite(g, Vector3(0.22, 0.10, 0.16), Transform3D(F.basis, cm + Vector3(0, 0.50, 0)), "laiton")
		if km == 1:
			RemonteeKit.cylindre(g, r_mot, r_mot, 0.38, Transform3D(axe, cm + F.basis.x * 0.65), "galva_sombre", 24)
			RemonteeKit.barre(g, cm, cm + F.basis.x * 0.9, 0.045, "acier", 10)
		for st in [-1.0, 1.0]:
			RemonteeKit.barre(g, cm + Vector3(0, -0.5, 0) - F.basis.z * (st * 0.45), cm + Vector3(0, -0.5, 0) - F.basis.z * (st * 0.95), 0.014, "acier", 6)     # tiges de tension
	# courroie plate de cuir : deux brins et les deux enroulements
	var c_t: Vector3 = _p(F, true, x_t, y_2, t_1)
	var c_m: Vector3 = _p(F, true, x_t, y_m, t_m)
	var d: Vector3 = c_m - c_t
	var u: Vector3 = d.normalized()
	var nrm: Vector3 = u.cross(F.basis.x).normalized()
	if nrm.y < 0.0:
		nrm = -nrm
	var beta: float = asin(clampf((R_TAMBOUR - r_mot) / d.length(), -1.0, 1.0))
	for sb in [-1.0, 1.0]:
		var dirn: Vector3 = nrm * (sb * cos(beta)) + u * sin(beta)
		RemonteeKit.poutre(g, c_t + dirn * (R_TAMBOUR + 0.006), c_m + dirn * (r_mot + 0.006), 0.32, 0.012, "cuir_courroie", dirn)
	RemonteeKit.cylindre(g, R_TAMBOUR + 0.012, R_TAMBOUR + 0.012, 0.32, Transform3D(axe, c_t), "cuir_courroie", 32)
	RemonteeKit.cylindre(g, r_mot + 0.012, r_mot + 0.012, 0.32, Transform3D(axe, c_m), "cuir_courroie", 24)
	_courroie = [c_t, c_m, R_TAMBOUR + 0.02, r_mot + 0.02, nrm, u]
	_agrafe = Node3D.new()
	_agrafe.name = "AgrafeCourroie"
	g.add_child(_agrafe)
	RemonteeKit.boite(_agrafe, Vector3(0.30, 0.012, 0.07), Transform3D(Basis(F.basis.x, nrm, F.basis.x.cross(nrm)), Vector3.ZERO), "laiton")
	_agrafe.position = c_t + nrm * (R_TAMBOUR + 0.02)
	_agrafe.set_meta(MeshMerge.SANS_FUSION, true)
	# ancien poste de conduite au milieu de la salle : rhéostat, volant de frein, trois cadrans, indicateur de position
	var t_p: float = 4.0
	_bloc(g, F, true, -1.75, -1.15, ym, ym + 1.05, t_p - 0.35, t_p + 0.35, "fonte_noire", true)
	RemonteeKit.cylindre(g, 0.22, 0.22, 0.03, Transform3D(axe, _p(F, true, -1.10, ym + 0.8, t_p)), "rouge_carmin", 16)       # volant rouge
	for kv in range(3):
		RemonteeKit.boite(g, Vector3(0.03, 0.46, 0.03), Transform3D(axe * Basis(Vector3.UP, PI * float(kv) / 3.0), _p(F, true, -1.10, ym + 0.8, t_p)), "rouge_carmin")
	RemonteeKit.barre(g, _p(F, true, -1.45, ym + 1.05, t_p), _p(F, true, -1.45, ym + 1.55, t_p + 0.18), 0.02, "acier", 6)
	RemonteeKit.cylindre(g, 0.035, 0.035, 0.12, Transform3D(F.basis, _p(F, true, -1.45, ym + 1.6, t_p + 0.20)), "bois_verni", 8)
	for kc in range(3):
		var pcad: Vector3 = _p(F, true, -1.45, ym + 1.75, t_p - 0.9 + 0.32 * float(kc))
		RemonteeKit.cylindre(g, 0.13, 0.13, 0.05, Transform3D(axe, pcad), "laiton", 18)
		RemonteeKit.cylindre(g, 0.11, 0.11, 0.055, Transform3D(axe, pcad), "blanc_plaque", 18)
	_bloc(g, F, true, -1.52, -1.38, ym, ym + 1.62, t_p - 0.95, t_p - 0.85, "fonte_noire")
	_bloc(g, F, true, -1.52, -1.38, ym, ym + 1.62, t_p - 0.33, t_p - 0.23, "fonte_noire")
	# indicateur de position : règle graduée verticale, vis, flèche rouge (position de la voiture n° 1)
	var x_i: float = -0.95
	var t_i: float = t_p + 1.1
	_bloc(g, F, true, x_i - 0.10, x_i + 0.10, ym, ym + 0.25, t_i - 0.12, t_i + 0.12, "fonte_noire")
	_bloc(g, F, true, x_i - 0.07, x_i + 0.07, ym + 0.25, ym + 2.55, t_i + 0.05, t_i + 0.07, "blanc_plaque")
	for kg in range(11):
		_bloc(g, F, true, x_i - 0.06, x_i + (0.06 if kg % 5 == 0 else 0.0), ym + 0.35 + 0.21 * float(kg) - 0.004, ym + 0.35 + 0.21 * float(kg) + 0.004, t_i + 0.045, t_i + 0.05, "noir_mat")
	RemonteeKit.barre(g, _p(F, true, x_i, ym + 0.25, t_i), _p(F, true, x_i, ym + 2.55, t_i), 0.018, "acier", 8)
	_aiguille = Node3D.new()
	_aiguille.name = "FlechePosition"
	g.add_child(_aiguille)
	RemonteeKit.boite(_aiguille, Vector3(0.20, 0.035, 0.05), Transform3D(F.basis, Vector3.ZERO), "catadioptre")
	RemonteeKit.boite(_aiguille, Vector3(0.07, 0.07, 0.07), Transform3D(F.basis * Basis(Vector3.FORWARD, PI * 0.25), -F.basis.x * 0.11), "catadioptre")
	_aiguille.set_meta(MeshMerge.SANS_FUSION, true)
	_aig_a = _p(F, true, x_i + 0.02, ym + 0.35, t_i - 0.01)
	_aig_b = _p(F, true, x_i + 0.02, ym + 2.45, t_i - 0.01)
	_aiguille.position = _aig_a
	_ecriteau(g, Transform3D(F.basis, _p(F, true, x_i, ym + 2.72, t_i + 0.06)), "POSITION", 0.42, 0.10, "creme_interieur", Color(0.1, 0.1, 0.1))
	# établi et caisse à outils le long du mur de gauche
	_bloc(g, F, true, X_MACH + 0.3, X_MACH + 1.0, ym + 0.80, ym + 0.86, 5.5, 8.5, "bois_fonce")
	for tp2 in [5.6, 7.0, 8.4]:
		_bloc(g, F, true, X_MACH + 0.35, X_MACH + 0.95, ym, ym + 0.80, tp2 - 0.04, tp2 + 0.04, "bois_fonce")
	# câbles dans la salle : brin 1 par la poulie de guidage et la première gorge, brin 2 de la seconde gorge à la voie.
	# C'est un seul câble, parcouru dans le même sens par les deux tracés : une matière à torons, dont la phase suit
	# le câble (_tourner_machinerie), comme les poulies
	var e_g: float = 0.14
	var pts: PackedVector3Array = PackedVector3Array()
	var c_g: Vector3 = _p(F, true, -e_g, y_g, t_g)
	var c_mo1: Vector3 = _p(F, true, -e_g, y_mo, t_mo)
	var c_mo2: Vector3 = _p(F, true, e_g, y_mo, t_mo)
	var c_c: Vector3 = _p(F, true, 0.0, y_c, t_c)
	var av: Vector3 = -F.basis.z
	pts.append(_p(F, true, -e_g, 0.03, 0.0))
	pts.append_array(RemonteeKit.arc(c_g, av, Vector3.UP, R_GUIDE, PI * 0.5, 1.25, 4))
	pts.append_array(RemonteeKit.arc(c_mo1, av, Vector3.UP, R_MOTRICE, -1.89, PI * 0.5, 18))
	var d_mm: float = float(reglage("diametre_cable", 33.0))
	_pas_torons = 0.45 * d_mm / 52.0
	_mat_cable_salle = RemonteeKit.materiau_cable_tracteur(d_mm)
	var brin1: MeshInstance3D = RemonteeKit.tube(g, pts, 0.0165, "cable", 8, _mat_cable_salle)
	if brin1 != null:
		brin1.set_meta(MeshMerge.SANS_FUSION, true)
	var pts2: PackedVector3Array = PackedVector3Array()
	pts2.append(c_mo1 + Vector3.UP * R_MOTRICE)
	pts2.append_array(RemonteeKit.arc(c_c, av, Vector3.UP, R_CONTRE, PI * 0.5, PI * 1.5, 14))
	var bas2: PackedVector3Array = RemonteeKit.arc(c_mo2, av, Vector3.UP, R_MOTRICE, -PI * 0.5, PI * 0.5 + 0.19, 18)
	pts2.append_array(bas2)
	pts2.append(_p(F, true, e_g, 0.03, 0.0))
	var brin2: MeshInstance3D = RemonteeKit.tube(g, pts2, 0.0165, "cable", 8, _mat_cable_salle)
	if brin2 != null:
		brin2.set_meta(MeshMerge.SANS_FUSION, true)


## Roue de fonte à rayons : jante, moyeu, bras ; son axe est le Y local du nœud rendu.
func _roue(g: Node3D, c: Vector3, axe: Basis, r: float, larg: float, m: String) -> Node3D:
	var piv: Node3D = Node3D.new()
	piv.transform = Transform3D(axe, c)
	g.add_child(piv)
	RemonteeKit.roue_ajouree(piv, r, larg, Transform3D.IDENTITY, m)
	RemonteeKit.cylindre(piv, 0.24, 0.24, larg + 0.16, Transform3D.IDENTITY, m, 16)
	return piv


func _arbre(g: Node3D, c: Vector3, axe: Basis, l: float, r: float) -> Node3D:
	var piv: Node3D = Node3D.new()
	piv.transform = Transform3D(axe, c)
	g.add_child(piv)
	RemonteeKit.cylindre(piv, r, r, l, Transform3D.IDENTITY, "acier", 12)
	# clavette apparente : on voit l'arbre tourner
	RemonteeKit.boite(piv, Vector3(0.03, l * 0.9, 0.03), Transform3D(Basis.IDENTITY, Vector3(r, 0, 0)), "acier_noir")
	return piv


## Denture autour de l'axe Y local : n dents sur le rayon r, largeur l, centrées en y ; en chevrons (deux demi-dents
## inclinées en sens contraires) ou droites.
func _denture(piv: Node3D, r: float, l: float, y: float, n: int, chevrons: bool, m: String) -> void:
	var pas: float = TAU * r / float(n)
	for k in range(n):
		var a: float = TAU * float(k) / float(n)
		var b: Basis = Basis(Vector3.UP, a)
		if chevrons:
			for s in [-1.0, 1.0]:
				RemonteeKit.boite(piv, Vector3(0.07, l * 0.5, pas * 0.5), Transform3D(b * Basis(Vector3.RIGHT, s * 0.45), b * Vector3(r + 0.02, y + s * l * 0.25, 0)), m)
		else:
			RemonteeKit.boite(piv, Vector3(0.08, l, pas * 0.5), Transform3D(b, b * Vector3(r + 0.025, y, 0)), m)


## Passerelle d'un chemin au-dessus de la voie (abscisse le long des rails), d'après les photos du lieu : deux culées
## de moellons à chaînes claires, tablier mince sur deux poutrelles de fer rivetées, garde-corps de fer à croisillons.
## Là-bas la voie est en tranchée et le chemin arrive de plain-pied ; le relief du jeu n'a pas la tranchée, mais il
## monte le long de la voie : de chaque côté, le chemin tourne vers l'amont et court DE NIVEAU sur un mur en aile de
## moellons jusqu'à ce que le terrain le rejoigne (8 à 10 m) — plus de piles ni de volées d'escalier sur béquilles.
## Cotes ESTIMÉES.
func _pont(g: Node3D, s: float) -> void:
	var xf: Transform3D = xf_rail(s)
	var u: Vector3 = Vector3(-xf.basis.z.x, 0.0, -xf.basis.z.z).normalized()
	var F: Transform3D = Transform3D(Basis(u.cross(Vector3.UP), Vector3.UP, -u), xf.origin)
	var h: float = 4.0               # dessous du tablier au-dessus des rails : toit de la voiture à 3,65 m d'aplomb dans la pente — ESTIMÉ
	var lx: float = 1.9              # demi-ouverture — ESTIMÉ
	var lt: float = 2.2              # largeur du chemin sur le tablier — ESTIMÉ
	var lw: float = 2.0              # largeur du mur en aile (chemin de 1,7 m entre ses garde-corps) — ESTIMÉ
	var yt: float = h + 0.24         # dessus du tablier et du chemin
	var t0: float = -lt * 0.5 - 0.35
	var fer: String = "vert_wagon_fonce"
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for sx in [-1.0, 1.0]:
		var xa: float = minf(sx * lx, sx * (lx + lw))
		var xb: float = maxf(sx * lx, sx * (lx + lw))
		var xm: float = sx * (lx + lw * 0.5)
		# le mur court vers l'amont jusqu'où le terrain atteint le niveau du chemin
		var t_fin: float = lt * 0.5 + 1.0
		while t_fin < 40.0 and _sol_l(_p(F, true, xm, 0.0, t_fin)) - F.origin.y < yt - 0.03:
			t_fin += 0.5
		var an: Array = []
		var t: float = t0
		while true:
			var bas: float = yt
			for xq in [xa, xm, xb]:
				bas = minf(bas, _sol_l(_p(F, true, xq, 0.0, t)) - F.origin.y)
			bas = minf(bas - 0.8, yt - 1.0)
			an.append(PackedVector3Array([_p(F, true, xa, yt - 0.14, t), _p(F, true, xb, yt - 0.14, t), _p(F, true, xb, bas, t), _p(F, true, xa, bas, t)]))
			if t >= t_fin + 0.6 - 0.001:
				break
			t = minf(t + 1.0, t_fin + 0.6)
		_anneaux(st, an)
		for bout in [an[0], an[an.size() - 1]]:
			var q: PackedVector3Array = bout
			for tri in [[0, 1, 2], [0, 2, 3], [0, 2, 1], [0, 3, 2]]:
				for iv in tri:
					st.add_vertex(q[iv])
		# dalles du chemin (le sol qui porte), couronnement clair côté voie, chaînes d'angle de la culée
		_bloc(g, F, true, xa - 0.04, xb + 0.04, yt - 0.14, yt, t0 - 0.04, t_fin + 0.6, "pierre")
		_murs.append([Vector3(lw + 0.08, 1.0, t_fin + 0.6 - t0), Transform3D(F.basis, _p(F, true, xm, yt - 0.5, (t0 + t_fin + 0.6) * 0.5))])
		_bloc(g, F, true, sx * lx - 0.08, sx * lx + 0.08, yt - 0.30, yt - 0.14, t0 - 0.06, t_fin + 0.6, "joint_clair")
		var pied: float = _sol_l(_p(F, true, sx * lx, 0.0, t0)) - F.origin.y - 0.8
		_bloc(g, F, true, sx * lx - sx * 0.03, sx * lx + sx * 0.24, pied, yt - 0.30, t0 - 0.03, t0 + 0.26, "joint_clair")
		# garde-corps du mur en aile : côté voie d'un bout à l'autre, côté terrain et en bout aval tant qu'il y a du vide
		var xi: float = sx * (lx + 0.10)
		var xo: float = sx * (lx + lw - 0.10)
		_garde_fer(g, _p(F, true, xi, yt, lt * 0.5), _p(F, true, xi, yt, t_fin), fer)
		_garde_fer(g, _p(F, true, xi, yt, t0 + 0.08), _p(F, true, xo, yt, t0 + 0.08), fer)
		var t_o: float = t0 + 0.08
		while t_o < t_fin and _sol_l(_p(F, true, sx * (lx + lw + 0.3), 0.0, t_o)) - F.origin.y < yt - 0.5:
			t_o += 0.5
		_garde_fer(g, _p(F, true, xo, yt, t0 + 0.08), _p(F, true, xo, yt, t_o), fer)
	_poser_maillage(st, _matiere_ouvrages(), "Culees", g)
	# tablier : platelage mince sur deux poutrelles de rive rivetées (âme, semelles, raidisseurs)
	_bloc(g, F, true, -lx - 0.30, lx + 0.30, h + 0.12, yt, -lt * 0.5, lt * 0.5, "bois_grise", true)
	for st2 in [-1.0, 1.0]:
		var tp: float = st2 * (lt * 0.5 - 0.02)
		_bloc(g, F, true, -lx - 0.30, lx + 0.30, h - 0.14, h + 0.22, tp - 0.012, tp + 0.012, fer)
		for ys in [h - 0.14, h + 0.22]:
			_bloc(g, F, true, -lx - 0.30, lx + 0.30, ys - 0.012, ys + 0.012, tp - 0.07, tp + 0.07, fer)
		for ir in range(9):
			var xr: float = -lx + 2.0 * lx * float(ir) / 8.0
			_bloc(g, F, true, xr - 0.008, xr + 0.008, h - 0.13, h + 0.21, tp - 0.06, tp + 0.06, fer)
		# garde-corps à croisillons, comme sur les photos
		_garde_fer(g, _p(F, true, -lx - 0.10, yt, st2 * (lt * 0.5 - 0.06)), _p(F, true, lx + 0.10, yt, st2 * (lt * 0.5 - 0.06)), fer, true)


## Garde-corps de fer de 1 m entre deux points de niveau : montants tous les 1,1 m au plus, lisse haute, lisse basse,
## barreaux fins — ou croisillons en X dans chaque travée.
func _garde_fer(g: Node3D, a: Vector3, b: Vector3, fer: String, croisillons: bool = false) -> void:
	var l: float = a.distance_to(b)
	if l < 0.3:
		return
	var up: Vector3 = Vector3.UP
	RemonteeKit.barre(g, a + up * 1.0, b + up * 1.0, 0.022, fer, 6)
	RemonteeKit.barre(g, a + up * 0.12, b + up * 0.12, 0.014, fer, 5)
	var n: int = maxi(1, int(ceil(l / 1.1)))
	for i in range(n + 1):
		var q: Vector3 = a.lerp(b, float(i) / float(n))
		RemonteeKit.barre(g, q, q + up * 1.04, 0.02, fer, 5)
		if i == n:
			break
		var q2: Vector3 = a.lerp(b, float(i + 1) / float(n))
		if croisillons:
			RemonteeKit.barre(g, q + up * 0.12, q2 + up * 1.0, 0.009, fer, 4)
			RemonteeKit.barre(g, q + up * 1.0, q2 + up * 0.12, 0.009, fer, 4)
			RemonteeKit.barre(g, q.lerp(q2, 0.5) + up * 0.12, q.lerp(q2, 0.5) + up * 1.0, 0.009, fer, 4)
		else:
			for ib in range(1, 8):
				var qb: Vector3 = q.lerp(q2, float(ib) / 8.0)
				RemonteeKit.barre(g, qb + up * 0.12, qb + up * 1.0, 0.007, fer, 4)


# --- vie de la machinerie ----------------------------------------------------------------------------------------------

func _tourner_machinerie() -> void:
	super._tourner_machinerie()
	if _s_par_m.is_empty():
		return
	var sc: float = _s_cable_machinerie()
	if _mat_cable_salle != null:
		_mat_cable_salle.set_shader_parameter("cable_phase", fposmod(sc, _pas_torons))
	if _aiguille != null and is_instance_valid(_aiguille):
		var s_a: float = s_de_d(_x_quai(true))
		var s_b: float = s_de_d(_x_quai(false))
		_aiguille.position = _aig_a.lerp(_aig_b, clampf((sc - s_a) / maxf(s_b - s_a, 1.0), 0.0, 1.0))
	if _agrafe != null and is_instance_valid(_agrafe) and _courroie.size() == 6:
		# la courroie défile à la vitesse de la jante du tambour : (rayon du tambour × rapports) par mètre de câble
		var c_t: Vector3 = _courroie[0]
		var c_m: Vector3 = _courroie[1]
		var r_t: float = _courroie[2]
		var r_m: float = _courroie[3]
		var nrm: Vector3 = _courroie[4]
		var u: Vector3 = _courroie[5]
		var l_d: float = c_t.distance_to(c_m)
		var tour: float = 2.0 * l_d + PI * (r_t + r_m)
		var p: float = fposmod(sc * R_TAMBOUR * K_ETAGE2 * K_ETAGE1 / R_MOTRICE, tour)
		var pos: Vector3
		if p < l_d:
			pos = c_t.lerp(c_m, p / l_d) + nrm * lerpf(r_t, r_m, p / l_d)
		elif p < l_d + PI * r_m:
			var a: float = (p - l_d) / r_m
			pos = c_m + nrm * (r_m * cos(a)) + u * (r_m * sin(a))
		elif p < 2.0 * l_d + PI * r_m:
			var f: float = (p - l_d - PI * r_m) / l_d
			pos = c_m.lerp(c_t, f) - nrm * lerpf(r_m, r_t, f)
		else:
			var a2: float = (p - 2.0 * l_d - PI * r_m) / r_t
			pos = c_t - nrm * (r_t * cos(a2)) - u * (r_t * sin(a2))
		_agrafe.position = pos


# --- collisions ------------------------------------------------------------------------------------------------------

func _collisions_funi() -> void:
	super._collisions_funi()
	var corps: Node = null
	for c in (_chantier.get_children() if _chantier != null else get_children()):
		if c.name == "CollisionsLigne":
			corps = c
	if corps == null:
		return
	for f in _murs:
		var cs: CollisionShape3D = CollisionShape3D.new()
		var bx: BoxShape3D = BoxShape3D.new()
		bx.size = f[0]
		cs.shape = bx
		cs.transform = f[1]
		corps.add_child(cs)
