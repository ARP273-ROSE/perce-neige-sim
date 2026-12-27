class_name VoitureFuniGradins
extends VehiculeRemontee
## Voiture ancienne de funiculaire (fin du XIXe siècle) : caisse en bois à compartiments en gradins sous un toit en
## berceau parallèle à la voie, deux plates-formes ouvertes aux bouts (garde-corps en fer à croisillons), trois
## compartiments ouverts à portillons et bancs de lattes face à face, un compartiment fermé (vitré, banquettes
## rembourrées) du côté amont, châssis à deux essieux (une roue à double boudin, l'autre plate : évitement sans
## aiguille), freins à mâchoires sur le rail-guide, barre de traction du câble à l'amont, lanternes.
## Même interface que RameFuniVitree (FuniAirLibre) : voitures, ouvrir_portes, tourner_roues, phares.
##
## Repère : origine sur le dessus des rails au milieu de la voiture, −Z vers l'amont, Y normal à la voie.
## Sources (reportage d'un site de remontées mécaniques sur le funiculaire du Capucin, lu le 26/12/2026, et ses
## photos, regardées pour les formes et les couleurs) : caisse de 9 m sur 2,4 m, 5 035 kg à vide, quatre compartiments
## et deux plates-formes, 10 places assises par compartiment ouvert (deux bancs de lattes rouge carmin face à face),
## 8 dans le compartiment fermé, livrée vert bouteille à liserés blancs, intérieur blanc crème, rideaux blancs aux
## montants, ferronneries foncées, essieux à roue à double boudin et roue plate, trois freins de voie par voiture sur
## le rail-guide (un commandé par le levier de chaque plate-forme), voie de 1 m.
## ESTIMÉ : longueur des compartiments et des plates-formes, pente des gradins, hauteurs (plancher, toit, portillons),
## empattement, rayon des roues, sections du châssis, largeur des portes, détail des ferronneries, teintes exactes.

const L_VOITURE: float = 9.0            # source
const DEMI_L: float = L_VOITURE * 0.5
const DEMI_LARGEUR: float = 1.2         # 2,4 m (source)
const N_COMP: int = 4                   # source : trois ouverts, un fermé (le plus haut)
const L_COMP: float = 1.625             # ESTIMÉ : (9 − 2 × 1,25) / 4
const L_PLATE: float = 1.25             # plate-forme, le long de la voie — ESTIMÉ
const PENTE_GRADINS: float = 0.39       # planchers de niveau à 39 % (pente à l'évitement ; 54,5 % en bas, 24,4 % en haut) — ESTIMÉ
const H_PLANCHER: float = 0.90          # plancher au milieu d'un compartiment, au-dessus des rails — ESTIMÉ
const H_PLATE: float = 0.86             # plancher au milieu d'une plate-forme — ESTIMÉ
const H_TOIT: float = 2.95              # dessous du toit au bord — ESTIMÉ
const FLECHE_TOIT: float = 0.20         # berceau — ESTIMÉ
const Y_FOND: float = 0.26              # attache du câble au-dessus des rails — ESTIMÉ
const H_ALLEGE: float = 0.95            # haut des panneaux et des portillons au-dessus du plancher — ESTIMÉ
const L_PORTE: float = 0.62             # ESTIMÉ
const L_FIXE_COLLISION: float = 0.20    # panneau plein de part et d'autre du passage, pour les collisions
const Z_BOGIE: float = 2.6              # essieux depuis le milieu — ESTIMÉ (plan du châssis : aux quarts)
const R_ROUE: float = 0.30              # ESTIMÉ
const L_TAMBOUR: float = 0.22           # largeur de la table de la roue à tambour — ESTIMÉ
const PLACES_COMP: Array = [10, 10, 10, 8]     # source

const VERT: String = "vert_bouteille"
const FONCE: String = "vert_wagon_fonce"
const CREME: String = "creme_interieur"
const LISERE: String = "cabine_blanche"

var demi_ecart: float = 0.5
var voitures: Array = []                # [Node3D] : une seule caisse
var _portes_cote: Dictionary = {-1: [], 1: []}     # côté → [[pivot, angle ouvert (rad)], …]
var _roues: Array = []
var _feux: Array = [[], []]             # [[lanternes amont], [lanternes aval]]
var _halos: Array = []                  # lueurs de nuit autour de la caisse
var _etat_feux: int = -1
var _ouv: Vector2 = Vector2(-1.0, -1.0)
static var _mat_lampe: StandardMaterial3D = null
static var _mat_feu: StandardMaterial3D = null
static var _mat_feu_eteint: StandardMaterial3D = null


static func ds_voiture(_j: int) -> float:
	return 0.0


## Milieu du compartiment k (0 en bas), repère de la voiture.
static func z_comp(k: int) -> float:
	return (float(N_COMP - 1) * 0.5 - float(k)) * L_COMP


static func compartiment(z: float) -> int:
	return clampi(int(floor((float(N_COMP) * 0.5 * L_COMP - z) / L_COMP)), 0, N_COMP - 1)


## Hauteur du plancher au droit de z : de niveau quand la voie est à PENTE_GRADINS.
static func y_plancher(z: float) -> float:
	return H_PLANCHER + (z - z_comp(compartiment(z))) * PENTE_GRADINS


static func angle() -> float:
	return atan(PENTE_GRADINS)


static func niveau() -> Basis:
	return Basis(Vector3.RIGHT, -angle())


## Repère de niveau d'un compartiment : origine au milieu du plancher, Y à la verticale (voie à PENTE_GRADINS),
## +Z vers l'aval à l'horizontale.
static func repere_comp(k: int) -> Transform3D:
	return Transform3D(niveau(), Vector3(0.0, H_PLANCHER, z_comp(k)))


static func repere_plate(amont: bool) -> Transform3D:
	return Transform3D(niveau(), Vector3(0.0, H_PLATE, (-1.0 if amont else 1.0) * (DEMI_L - L_PLATE * 0.5)))


## Hauteur libre sous le toit (bord) à la verticale du point (0, 0, zl) d'un repère de niveau d'origine o.
static func h_sous_toit(o: Vector3, zl: float) -> float:
	var a: float = angle()
	return (H_TOIT - o.y - zl * sin(a)) / cos(a)


## Places dessinées (repère de la voiture) : assises sur les bancs face à face, 5 par banc (4 dans le compartiment fermé).
func places_debout() -> Array:
	var out: Array = []
	var lh: float = L_COMP * cos(angle())
	for k in range(N_COMP):
		var x: Transform3D = repere_comp(k)
		var n: int = int(PLACES_COMP[k]) / 2
		for cote in [-1.0, 1.0]:
			# banc contre la cloison (cote −1 : amont), on regarde l'autre banc
			var b: Basis = x.basis * Basis(Vector3.UP, 0.0 if cote > 0.0 else PI)
			for i in range(n):
				var xx: float = (2.0 * DEMI_LARGEUR - 0.5) * (-0.5 + (float(i) + 0.5) / float(n))
				out.append([Transform3D(b, x * Vector3(xx, 0.0, cote * (lh * 0.5 - 0.42))), true])
	return out


func place_assise(i: int = -1, _avant: bool = false) -> Vector3:
	var k: int = clampi(i if i >= 0 else 0, 0, N_COMP - 1)
	return Vector3(0.3, H_PLANCHER + 0.02, z_comp(k))


func inclinaison(_a: float) -> void:
	pass


func balancer(_dt: float, _en_gare: bool, _libre: bool = false) -> void:
	pass


func construire() -> void:
	_vider()
	_voiture()
	var v: Node3D = voitures[0]
	MeshMerge.merge(v, _mobiles(v), "Voiture")


func construire_par_tranches(pause: Callable) -> void:
	_vider()
	_voiture()
	await pause.call()
	var v: Node3D = voitures[0]
	await MeshMerge.merge_par_tranches(v, _mobiles(v), "Voiture", false, pause)
	await pause.call()


func _vider() -> void:
	for c in get_children():
		c.queue_free()
	voitures.clear()
	_roues.clear()
	_feux = [[], []]
	_portes_cote = {-1: [], 1: []}
	_ouv = Vector2(-1.0, -1.0)
	_construit = true


func _mobiles(v: Node3D) -> Array:
	var g: Array = []
	for c in v.get_children():
		if c.has_meta("mobile") or c.has_meta(MeshMerge.SANS_FUSION) or c is Light3D:
			g.append(c)
	return g


static func _b(p: Node3D, taille: Vector3, x: Transform3D, c: Vector3, m: String, b: Basis = Basis.IDENTITY) -> MeshInstance3D:
	return RemonteeKit.boite(p, taille, Transform3D(x.basis * b, x * c), m)


static func _vitre(p: Node3D, taille: Vector3, x: Transform3D, c: Vector3) -> MeshInstance3D:
	var mi: MeshInstance3D = _b(p, taille, x, c, "cabine_noire")
	mi.material_override = VehiculeFunival.vitre_funi()
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.set_meta(MeshMerge.SANS_FUSION, true)
	return mi


static func mat_lampe() -> StandardMaterial3D:
	if _mat_lampe == null:
		var m: StandardMaterial3D = StandardMaterial3D.new()
		m.albedo_color = Color(1.0, 0.93, 0.78)
		m.emission_enabled = true
		m.emission = Color(1.0, 0.86, 0.60)          # ampoule à filament
		m.emission_energy_multiplier = 2.2
		_mat_lampe = m
	return _mat_lampe


func _feu(allume: bool) -> StandardMaterial3D:
	if _mat_feu == null:
		_mat_feu = StandardMaterial3D.new()
		_mat_feu.albedo_color = Color(1.0, 0.92, 0.72)
		_mat_feu.emission_enabled = true
		_mat_feu.emission = Color(1.0, 0.82, 0.50)
		_mat_feu.emission_energy_multiplier = 5.0
		_mat_feu_eteint = StandardMaterial3D.new()
		_mat_feu_eteint.albedo_color = Color(0.80, 0.78, 0.66)
		_mat_feu_eteint.roughness = 0.2
	return _mat_feu if allume else _mat_feu_eteint


## Panneau de caisse (frise verticale vert bouteille) bordé de liserés blancs sur sa face extérieure. `x` : repère de
## niveau ; `c` : centre ; le panneau est dans le plan YZ (flanc, sx = côté extérieur) ou XY (bout, sz).
func _panneau_flanc(v: Node3D, x: Transform3D, c: Vector3, h: float, l: float, sx: float, dedans: String = CREME) -> void:
	_b(v, Vector3(0.035, h, l), x, c, VERT)
	_b(v, Vector3(0.012, h - 0.02, l - 0.02), x, c - Vector3(sx * 0.022, 0, 0), dedans)
	var xe: float = c.x + sx * 0.02
	for sy in [-1.0, 1.0]:
		_b(v, Vector3(0.008, 0.018, l - 0.10), x, Vector3(xe, c.y + sy * (h * 0.5 - 0.07), c.z), LISERE)
	for sz in [-1.0, 1.0]:
		_b(v, Vector3(0.008, h - 0.14, 0.018), x, Vector3(xe, c.y, c.z + sz * (l * 0.5 - 0.05)), LISERE)


func _panneau_bout(v: Node3D, x: Transform3D, c: Vector3, h: float, w: float, sz: float, dedans: String = CREME) -> void:
	_b(v, Vector3(w, h, 0.035), x, c, VERT)
	_b(v, Vector3(w - 0.02, h - 0.02, 0.012), x, c - Vector3(0, 0, sz * 0.022), dedans)
	var ze: float = c.z + sz * 0.02
	for sy in [-1.0, 1.0]:
		_b(v, Vector3(w - 0.16, 0.018, 0.008), x, Vector3(c.x, c.y + sy * (h * 0.5 - 0.07), ze), LISERE)
	for sx in [-1.0, 1.0]:
		_b(v, Vector3(0.018, h - 0.14, 0.008), x, Vector3(c.x + sx * (w * 0.5 - 0.08), c.y, ze), LISERE)


## Console en fer forgé (équerre à volute) au pied du toit : du montant (p, vers le haut) vers `dir` (horizontal).
func _console(v: Node3D, x: Transform3D, p: Vector3, dir: Vector3, t: float = 0.30) -> void:
	var a: Vector3 = x * (p + Vector3(0, -t, 0))
	var b: Vector3 = x * (p + dir * t)
	var m: Vector3 = x * (p + dir * (t * 0.42) + Vector3(0, -t * 0.42, 0))
	RemonteeKit.barre(v, a, b, 0.008, FONCE, 5)
	RemonteeKit.tube(v, RemonteeKit.arc(m, x.basis * dir, x.basis.y, t * 0.20, 0.0, TAU * 0.85, 9), 0.006, FONCE, 4)


## Garde-corps en fer à croisillons entre a et b (pieds, repère monde de la voiture), hauteur h.
func _garde_croisillons(v: Node3D, a: Vector3, b: Vector3, haut: Vector3, h: float, mailles: int) -> void:
	RemonteeKit.barre(v, a + haut * h, b + haut * h, 0.016, FONCE, 6)
	RemonteeKit.barre(v, a + haut * 0.10, b + haut * 0.10, 0.010, FONCE, 5)
	RemonteeKit.barre(v, a + haut * (h - 0.12), b + haut * (h - 0.12), 0.008, FONCE, 5)
	for e in [a, b]:
		RemonteeKit.barre(v, e, e + haut * h, 0.014, FONCE, 6)
	for i in range(mailles):
		var p0: Vector3 = a.lerp(b, float(i) / float(mailles))
		var p1: Vector3 = a.lerp(b, float(i + 1) / float(mailles))
		RemonteeKit.barre(v, p0 + haut * 0.10, p1 + haut * (h - 0.12), 0.005, FONCE, 4)
		RemonteeKit.barre(v, p1 + haut * 0.10, p0 + haut * (h - 0.12), 0.005, FONCE, 4)


func _voiture() -> void:
	var v: Node3D = Node3D.new()
	v.name = "Voiture0"
	add_child(v)
	voitures.append(v)
	var W: float = DEMI_LARGEUR
	var a: float = angle()
	var lh: float = L_COMP * cos(a)             # longueur d'un plancher, à l'horizontale
	var marche: float = L_COMP * sin(a)         # hauteur d'un gradin
	_chassis(v)
	_toit(v)
	# --- compartiments -------------------------------------------------------------------------------------------
	for k in range(N_COMP):
		var x: Transform3D = repere_comp(k)
		var ferme: bool = k == N_COMP - 1
		var o: Vector3 = x.origin
		# plancher de lattes, plinthe
		_b(v, Vector3(2.0 * W - 0.06, 0.04, lh), x, Vector3(0, -0.02, 0), "bois_fonce")
		for il in range(1, 8):
			_b(v, Vector3(0.012, 0.004, lh - 0.04), x, Vector3(-W + 0.03 + float(il) * (2.0 * W - 0.06) / 8.0, 0.002, 0), "toit_brun")
		# cloisons : côté amont (elle porte le dossier du banc d'en haut), côté aval
		for cote in [-1.0, 1.0]:
			var zl: float = cote * lh * 0.5
			var h_cl: float = h_sous_toit(o, zl) - 0.02
			var plein: bool = ferme or (cote > 0.0 and k == 0) or (cote < 0.0 and k == N_COMP - 2)
			# (la cloison amont monte du plancher jusqu'à la taille du compartiment suivant ; la cloison aval est le
			# dossier : le plancher d'en dessous est une marche plus bas)
			var h_pl: float = (marche + H_ALLEGE) if cote < 0.0 else H_ALLEGE
			if ferme:
				h_pl = h_cl
			if cote < 0.0 or k == 0 or ferme:
				_b(v, Vector3(2.0 * W - 0.08, h_pl, 0.03), x, Vector3(0, h_pl * 0.5, zl), CREME)
				# frises verticales (rainures)
				for ir in range(1, 16):
					_b(v, Vector3(0.006, h_pl - 0.04, 0.004), x, Vector3(-W + 0.04 + float(ir) * (2.0 * W - 0.08) / 16.0, h_pl * 0.5, zl - cote * 0.017), "garniture")
				if not plein:
					_b(v, Vector3(2.0 * W - 0.06, 0.035, 0.07), x, Vector3(0, h_pl + 0.017, zl), FONCE)       # main courante
			if ferme:
				# deux petites baies vitrées dans chaque cloison du compartiment fermé
				for sx in [-1.0, 1.0]:
					_b(v, Vector3(0.50, 0.50, 0.045), x, Vector3(sx * 0.55, 1.45, zl), "bois_verni")
					_vitre(v, Vector3(0.42, 0.42, 0.05), x, Vector3(sx * 0.55, 1.45, zl))
			# banc contre la cloison
			var zb: float = zl - cote * 0.24
			if ferme:
				# banquettes rembourrées
				RemonteeKit.coussin(v, Vector3(2.0 * W - 0.30, 0.12, 0.44), Transform3D(x.basis, x * Vector3(0, 0.44, zb)), "rouge_carmin", 0.04)
				RemonteeKit.coussin(v, Vector3(2.0 * W - 0.30, 0.46, 0.09), Transform3D(x.basis, x * Vector3(0, 0.76, zl - cote * 0.07)), "rouge_carmin", 0.04)
				_b(v, Vector3(2.0 * W - 0.30, 0.38, 0.40), x, Vector3(0, 0.19, zb), "bois_verni")
			else:
				for il2 in range(5):
					_b(v, Vector3(2.0 * W - 0.24, 0.022, 0.07), x, Vector3(0, 0.44, zb + (float(il2) - 2.0) * 0.085), "rouge_carmin")
				for il3 in range(3):
					_b(v, Vector3(2.0 * W - 0.24, 0.075, 0.02), x, Vector3(0, 0.60 + float(il3) * 0.11, zl - cote * (0.035 + float(il3) * 0.012)), "rouge_carmin")
				for sx2 in [-1.0, 0.0, 1.0]:
					_b(v, Vector3(0.035, 0.43, 0.40), x, Vector3(sx2 * (W - 0.20), 0.215, zb), FONCE)       # pieds de fonte
		# plafonnier et plaque du nombre de places
		var h_pf: float = h_sous_toit(o, 0.0) + FLECHE_TOIT * 0.9
		var lampe: MeshInstance3D = RemonteeKit.cylindre(v, 0.05, 0.07, 0.08, Transform3D(x.basis, x * Vector3(0, h_pf - 0.10, 0)), "blanc_plaque", 10)
		lampe.material_override = mat_lampe()
		lampe.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		lampe.set_meta(MeshMerge.SANS_FUSION, true)
		_b(v, Vector3(0.03, 0.06, 0.03), x, Vector3(0, h_pf - 0.03, 0), "laiton")
		_plaque(v, Transform3D(x.basis, x * Vector3(0, h_sous_toit(o, -lh * 0.5) - 0.20, -lh * 0.5 + 0.03)), "%d PLACES" % int(PLACES_COMP[k]))
		# --- flancs ---
		for sx3 in [-1.0, 1.0]:
			var xs: float = sx3 * (W - 0.018)
			var l_fixe: float = (lh - L_PORTE) * 0.5
			# longrine de caisse sous le plancher, à liseré
			_b(v, Vector3(0.045, 0.12, lh + 0.02), x, Vector3(xs, -0.08, 0), VERT)
			_b(v, Vector3(0.008, 0.016, lh - 0.04), x, Vector3(xs + sx3 * 0.024, -0.08, 0), LISERE)
			for sp in [-1.0, 1.0]:
				var zc2: float = sp * (L_PORTE + l_fixe) * 0.5
				if ferme:
					# panneau bas, baie vitrée, imposte
					_panneau_flanc(v, x, Vector3(xs, H_ALLEGE * 0.5, zc2), H_ALLEGE, l_fixe, sx3)
					var h_m: float = h_sous_toit(o, zc2)
					_b(v, Vector3(0.035, 0.06, l_fixe), x, Vector3(xs, H_ALLEGE + 0.03, zc2), VERT)
					_vitre(v, Vector3(0.012, 0.86, l_fixe - 0.08), x, Vector3(xs, H_ALLEGE + 0.06 + 0.43, zc2))
					var h_imp: float = h_m - (H_ALLEGE + 0.92)
					_panneau_flanc(v, x, Vector3(xs, H_ALLEGE + 0.92 + h_imp * 0.5 - 0.08, zc2), h_imp + 0.16, l_fixe, sx3)
				else:
					# panneau de taille ; son bord supérieur est chantourné vers le montant (un rehaut en quart de rond)
					_panneau_flanc(v, x, Vector3(xs, H_ALLEGE * 0.5, zc2), H_ALLEGE, l_fixe, sx3)
					_b(v, Vector3(0.04, 0.035, l_fixe + 0.02), x, Vector3(xs, H_ALLEGE + 0.017, zc2), FONCE)
					_b(v, Vector3(0.035, 0.22, 0.16), x, Vector3(xs, H_ALLEGE + 0.11, sp * (lh * 0.5 - 0.08)), VERT)
					_b(v, Vector3(0.008, 0.016, 0.12), x, Vector3(xs + sx3 * 0.02, H_ALLEGE + 0.19, sp * (lh * 0.5 - 0.08)), LISERE)
				# montant de porte
				var zm: float = sp * (L_PORTE * 0.5 + 0.02)
				var h_mp: float = h_sous_toit(o, zm) if ferme else H_ALLEGE + 0.02
				_b(v, Vector3(0.05, h_mp, 0.04), x, Vector3(xs, h_mp * 0.5, zm), VERT)
			# montants de cloison, du plancher au toit (chanfreinés : liseré), consoles en fer, rideaux noués
			for cote2 in [-1.0, 1.0]:
				var zp: float = cote2 * (lh * 0.5 - 0.005)
				if cote2 > 0.0 and k > 0:
					continue                     # (le montant aval est celui du compartiment d'en dessous)
				var h_p: float = h_sous_toit(o, zp)
				var y0: float = -0.14 if cote2 > 0.0 else -0.14
				_b(v, Vector3(0.075, h_p - y0, 0.075), x, Vector3(xs, (h_p + y0) * 0.5, zp), VERT)
				_b(v, Vector3(0.008, h_p - y0 - 0.2, 0.014), x, Vector3(xs + sx3 * 0.04, (h_p + y0) * 0.5, zp), LISERE)
				if not ferme or cote2 > 0.0:
					_console(v, x, Vector3(xs, h_p - 0.02, zp + 0.04), Vector3(0, 0, 1))
				if cote2 < 0.0 and k < N_COMP - 1:
					_console(v, x, Vector3(xs, h_p - 0.02, zp - 0.04), Vector3(0, 0, -1))
				if not ferme and not (cote2 < 0.0 and k == N_COMP - 2):
					_rideau(v, x, Vector3(xs - sx3 * 0.05, 0.0, zp + (0.07 if cote2 < 0.0 else -0.07)), H_ALLEGE + 0.30 + (marche if cote2 < 0.0 else 0.0), h_p - 0.06)
			_porte(v, x, int(sx3), k, ferme, h_sous_toit(o, 0.0))
	# --- bouts de caisse et plates-formes ------------------------------------------------------------------------
	for amont in [false, true]:
		var xp: Transform3D = repere_plate(amont)
		var sz: float = -1.0 if amont else 1.0                # vers l'extérieur de la voiture, repère de niveau
		var lp: float = L_PLATE * cos(a)
		# plancher à chevrons, traverse de tête
		_b(v, Vector3(2.0 * W - 0.04, 0.045, lp), xp, Vector3(0, -0.022, 0), "bois_fonce")
		for il4 in range(10):
			_b(v, Vector3(0.012, 0.004, 0.30), xp, Vector3((float(il4) - 4.5) * 0.24, 0.002, 0.18 * (1.0 if il4 % 2 == 0 else -1.0)), "toit_brun", Basis(Vector3.UP, 0.6 if il4 % 2 == 0 else -0.6))
		_b(v, Vector3(2.0 * W, 0.14, 0.06), xp, Vector3(0, -0.09, sz * (lp * 0.5 - 0.03)), FONCE)
		# garde-corps : en bout et sur les deux côtés (repère de la voiture)
		var up: Vector3 = xp.basis.y
		var c0: Vector3 = xp * Vector3(-W + 0.03, 0, sz * (lp * 0.5 - 0.03))
		var c1: Vector3 = xp * Vector3(W - 0.03, 0, sz * (lp * 0.5 - 0.03))
		_garde_croisillons(v, c0, c1, up, 1.05, 9)
		for sx4 in [-1.0, 1.0]:
			var d0: Vector3 = xp * Vector3(sx4 * (W - 0.03), 0, sz * (lp * 0.5 - 0.03))
			var d1: Vector3 = xp * Vector3(sx4 * (W - 0.03), 0, -sz * (lp * 0.5 - 0.10))
			_garde_croisillons(v, d0, d1, up, 1.05, 4)
			# colonnette de fonte du coin, jusqu'au toit, et sa console
			var h_c: float = h_sous_toit(xp.origin, sz * (lp * 0.5 - 0.03))
			RemonteeKit.barre(v, d0, d0 + up * h_c, 0.018, FONCE, 6)
			_console(v, xp, Vector3(sx4 * (W - 0.03), h_c - 0.02, sz * (lp * 0.5 - 0.03)), Vector3(0, 0, -sz), 0.36)
			_console(v, xp, Vector3(sx4 * (W - 0.03), h_c - 0.02, sz * (lp * 0.5 - 0.03)), Vector3(-sx4, 0, 0), 0.36)
		# levier du frein de voie et son secteur, volant
		var pl: Vector3 = xp * Vector3(-W + 0.22, 0, sz * (lp * 0.5 - 0.20))
		RemonteeKit.barre(v, pl, pl + up * 1.10 + xp.basis.z * (-sz * 0.12), 0.014, "acier_noir", 6)
		RemonteeKit.cylindre(v, 0.022, 0.022, 0.14, Transform3D(xp.basis, pl + up * 1.16 + xp.basis.z * (-sz * 0.13)), "bois_verni", 8)
		_b(v, Vector3(0.03, 0.30, 0.22), xp, Vector3(-W + 0.20, 0.15, sz * (lp * 0.5 - 0.20)), "fonte_noire")
		# bout de caisse : à l'amont le compartiment fermé (pleine hauteur, deux baies) ; à l'aval la cloison de taille
		# du premier compartiment est déjà posée : on ne ferme que les côtés
		var zw: float = -sz * (lp * 0.5 - 0.005)
		if amont:
			var h_w: float = h_sous_toit(xp.origin, zw)
			_panneau_bout(v, xp, Vector3(0, h_w * 0.5 - 0.05, zw), h_w + 0.10, 2.0 * W - 0.04, sz)
			for sx5 in [-1.0, 1.0]:
				_b(v, Vector3(0.56, 0.62, 0.05), xp, Vector3(sx5 * 0.62, 1.52, zw + sz * 0.005), VERT)
				_vitre(v, Vector3(0.46, 0.52, 0.06), xp, Vector3(sx5 * 0.62, 1.52, zw + sz * 0.005))
			# coffret de commande en bois verni à témoins de laiton, plaque du numéro
			_b(v, Vector3(0.24, 0.42, 0.12), xp, Vector3(0.0, 1.32, zw + sz * 0.08), "bois_verni")
			for it in range(4):
				RemonteeKit.cylindre(v, 0.012, 0.012, 0.01, Transform3D(xp.basis * Basis(Vector3.RIGHT, PI * 0.5), xp * Vector3(-0.06 + 0.04 * float(it), 1.44, zw + sz * 0.145)), "laiton", 8)
			_b(v, Vector3(0.10, 0.14, 0.02), xp, Vector3(0.0, 1.26, zw + sz * 0.145), "laiton")
			_disque_numero(v, Transform3D(xp.basis * Basis(Vector3.UP, PI), xp * Vector3(0.0, 2.12, zw + sz * 0.03)))
		else:
			# à l'aval : panneau du bout de caisse, du plancher de la plate-forme à la taille du premier compartiment
			var q: Vector3 = xp.affine_inverse() * (repere_comp(0) * Vector3(0, H_ALLEGE, lh * 0.5))
			_panneau_bout(v, xp, Vector3(0, q.y * 0.5 - 0.05, q.z + 0.02), q.y + 0.10, 2.0 * W - 0.04, sz)
			_disque_numero(v, Transform3D(xp.basis, xp * Vector3(0.0, q.y - 0.32, q.z + 0.045)))
		# lanternes des deux coins (feux de marche)
		for sx6 in [-1.0, 1.0]:
			var h_l: float = h_sous_toit(xp.origin, sz * (lp * 0.5 - 0.05)) - 0.30
			var pc: Vector3 = xp * Vector3(sx6 * (W - 0.16), h_l, sz * (lp * 0.5 - 0.05))
			_b(v, Vector3(0.13, 0.03, 0.13), xp, Vector3(sx6 * (W - 0.16), h_l + 0.11, sz * (lp * 0.5 - 0.05)), "laiton")
			_b(v, Vector3(0.11, 0.025, 0.11), xp, Vector3(sx6 * (W - 0.16), h_l - 0.10, sz * (lp * 0.5 - 0.05)), "laiton")
			RemonteeKit.barre(v, pc + up * 0.12, pc + up * 0.30, 0.008, FONCE, 5)
			var f: MeshInstance3D = RemonteeKit.boite(v, Vector3(0.10, 0.18, 0.10), Transform3D(xp.basis, pc), "blanc_plaque")
			f.set_meta("mobile", true)
			f.material_override = _feu(false)
			f.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			(_feux[0 if amont else 1] as Array).append(f)
	# lumière chaude de l'intérieur (une seule source, sans ombre)
	var lum: OmniLight3D = OmniLight3D.new()
	lum.name = "Plafonnier"
	lum.position = Vector3(0, H_TOIT - 0.5, 0)
	lum.light_color = Color(1.0, 0.84, 0.58)
	lum.light_energy = 0.9
	lum.omni_range = 5.5
	lum.shadow_enabled = false
	lum.distance_fade_enabled = true
	lum.distance_fade_begin = 60.0
	lum.distance_fade_length = 20.0
	v.add_child(lum)
	# la nuit, vue de dehors, la caisse restait noire (le plafonnier n'éclaire que le dedans) : halo des lanternes
	# devant chaque bout, lueur des compartiments ouverts le long de chaque flanc — sans ombre, éteints le jour. ESTIMÉ
	_halos.clear()
	_etat_feux = -1
	for e in [[Vector3(0.0, 2.2, -DEMI_L - 0.9), 6.0, 1.1], [Vector3(0.0, 2.2, DEMI_L + 0.9), 6.0, 1.1],
			[Vector3(-DEMI_LARGEUR - 1.4, 1.9, 0.0), 7.5, 0.9], [Vector3(DEMI_LARGEUR + 1.4, 1.9, 0.0), 7.5, 0.9]]:
		var halo: OmniLight3D = OmniLight3D.new()
		halo.name = "Halo"
		halo.position = e[0]
		halo.light_color = Color(1.0, 0.84, 0.58)
		halo.light_energy = float(e[2])
		halo.omni_range = float(e[1])
		halo.omni_attenuation = 0.8
		halo.shadow_enabled = false
		halo.distance_fade_enabled = true
		halo.distance_fade_begin = 120.0
		halo.distance_fade_length = 40.0
		halo.visible = false
		v.add_child(halo)
		_halos.append(halo)


## Plaque ovale émaillée (texte simple) sous le plafond.
func _plaque(v: Node3D, x: Transform3D, texte: String) -> void:
	RemonteeKit.cylindre(v, 0.13, 0.13, 0.008, Transform3D(x.basis * Basis(Vector3.RIGHT, PI * 0.5) * Basis.from_scale(Vector3(1.0, 1.0, 0.55)), x.origin), "blanc_plaque", 16)
	var t: MeshInstance3D = RemonteeKit.texte_fige(v, texte, 28, 0.0011, Color(0.08, 0.08, 0.10))
	if t != null:
		t.transform = Transform3D(x.basis, x.origin + x.basis.z * 0.006)
		t.set_meta(MeshMerge.SANS_FUSION, true)


## Disque blanc au numéro de la voiture.
func _disque_numero(v: Node3D, x: Transform3D) -> void:
	RemonteeKit.cylindre(v, 0.085, 0.085, 0.01, Transform3D(x.basis * Basis(Vector3.RIGHT, PI * 0.5), x.origin + x.basis.z * 0.02), "blanc_plaque", 16)
	var t: MeshInstance3D = RemonteeKit.texte_fige(v, str(maxi(numero, 1)), 40, 0.0022, Color(0.08, 0.08, 0.10), HORIZONTAL_ALIGNMENT_CENTER, true)
	if t != null:
		t.transform = Transform3D(x.basis, x.origin + x.basis.z * 0.028)
		t.set_meta(MeshMerge.SANS_FUSION, true)


## Rideau blanc noué au montant : deux pans, serrés par une embrasse à mi-hauteur.
func _rideau(v: Node3D, x: Transform3D, p: Vector3, y0: float, y1: float) -> void:
	var ym: float = lerpf(y0, y1, 0.42)
	_b(v, Vector3(0.03, y1 - ym, 0.16), x, Vector3(p.x, (y1 + ym) * 0.5, p.z), "rideau_blanc")
	_b(v, Vector3(0.035, 0.05, 0.07), x, Vector3(p.x, ym, p.z), VERT)
	_b(v, Vector3(0.03, ym - y0, 0.11), x, Vector3(p.x, (ym + y0) * 0.5, p.z), "rideau_blanc")


## Portillon (compartiments ouverts) ou porte pleine à baie cintrée (compartiment fermé), battant vers l'extérieur,
## charnières côté aval.
func _porte(v: Node3D, x: Transform3D, sx: int, k: int, ferme: bool, h_baie: float) -> void:
	var p: Node3D = Node3D.new()
	p.name = "Porte_%d_%d" % [k, sx]
	p.set_meta("mobile", true)
	v.add_child(p)
	var fx: float = float(sx)
	var h: float = (minf(h_baie, 1.95) - 0.02) if ferme else H_ALLEGE
	var I: Transform3D = Transform3D.IDENTITY
	# (repère du pivot : charnière en x = 0, z = 0 ; le vantail s'étend vers −z)
	var c: Vector3 = Vector3(0.0, h * 0.5, -L_PORTE * 0.5)
	if ferme:
		_b(p, Vector3(0.035, H_ALLEGE, L_PORTE - 0.01), I, Vector3(0, H_ALLEGE * 0.5, c.z), VERT)
		_b(p, Vector3(0.012, H_ALLEGE - 0.02, L_PORTE - 0.03), I, Vector3(-fx * 0.022, H_ALLEGE * 0.5, c.z), CREME)
		for sz in [-1.0, 1.0]:
			_b(p, Vector3(0.035, h - H_ALLEGE, 0.07), I, Vector3(0, (h + H_ALLEGE) * 0.5, c.z + sz * (L_PORTE * 0.5 - 0.04)), VERT)
		_b(p, Vector3(0.035, 0.10, L_PORTE - 0.01), I, Vector3(0, h - 0.05, c.z), VERT)
		# cintre de la baie : deux écoinçons
		for sz2 in [-1.0, 1.0]:
			_b(p, Vector3(0.035, 0.10, 0.12), I, Vector3(0, h - 0.13, c.z + sz2 * (L_PORTE * 0.5 - 0.11)), VERT, Basis(Vector3.RIGHT, sz2 * 0.7))
		var g: MeshInstance3D = _vitre(p, Vector3(0.012, h - H_ALLEGE - 0.10, L_PORTE - 0.14), I, Vector3(0, (h + H_ALLEGE) * 0.5 - 0.05, c.z))
		g.set_meta(MeshMerge.SANS_FUSION, true)
	else:
		_b(p, Vector3(0.035, h, L_PORTE - 0.01), I, c, VERT)
		_b(p, Vector3(0.012, h - 0.02, L_PORTE - 0.03), I, c - Vector3(fx * 0.022, 0, 0), CREME)
		_b(p, Vector3(0.04, 0.035, L_PORTE), I, Vector3(0, h + 0.017, c.z), FONCE)
	# liserés : cadre et panneau cintré
	var xe: float = fx * 0.02
	for sy in [-1.0, 1.0]:
		_b(p, Vector3(0.008, 0.016, L_PORTE - 0.16), I, Vector3(xe, H_ALLEGE * 0.5 + sy * (H_ALLEGE * 0.5 - 0.09), c.z), LISERE)
	for sz3 in [-1.0, 1.0]:
		_b(p, Vector3(0.008, H_ALLEGE - 0.18, 0.016), I, Vector3(xe, H_ALLEGE * 0.5, c.z + sz3 * (L_PORTE * 0.5 - 0.08)), LISERE)
	# poignée de laiton, charnières
	_b(p, Vector3(0.05, 0.03, 0.10), I, Vector3(fx * 0.03, H_ALLEGE - 0.22, -L_PORTE + 0.10), "laiton")
	for yh in [0.15, H_ALLEGE - 0.15]:
		_b(p, Vector3(0.02, 0.07, 0.04), I, Vector3(fx * 0.02, yh, -0.02), "fonte_noire")
	var garder: Array = []
	for ch in p.get_children():
		if ch.has_meta(MeshMerge.SANS_FUSION):
			garder.append(ch)
	MeshMerge.merge(p, garder, "Porte")
	p.transform = Transform3D(x.basis, x * Vector3(fx * (DEMI_LARGEUR - 0.018), 0.0, L_PORTE * 0.5))
	p.set_meta("base", p.transform.basis)
	(_portes_cote[sx] as Array).append([p, -fx * deg_to_rad(105.0)])


## Toit en berceau parallèle à la voie : voliges crème dessous, couverture grise dessus, rive verte à liseré, courbes
## de pavillon au droit des cloisons.
func _toit(v: Node3D) -> void:
	var W: float = DEMI_LARGEUR + 0.10
	var L: float = L_VOITURE + 0.30
	var n: int = 6
	for i in range(n):
		var u0: float = -1.0 + 2.0 * float(i) / float(n)
		var u1: float = -1.0 + 2.0 * float(i + 1) / float(n)
		var p0: Vector2 = Vector2(u0 * W, H_TOIT + FLECHE_TOIT * (1.0 - u0 * u0))
		var p1: Vector2 = Vector2(u1 * W, H_TOIT + FLECHE_TOIT * (1.0 - u1 * u1))
		var m: Vector2 = (p0 + p1) * 0.5
		var b: Basis = Basis(Vector3.BACK, atan2(p1.y - p0.y, p1.x - p0.x))
		var l: float = p0.distance_to(p1) + 0.01
		RemonteeKit.boite(v, Vector3(l, 0.02, L), Transform3D(b, Vector3(m.x, m.y + 0.01, 0)), CREME)
		RemonteeKit.boite(v, Vector3(l + 0.01, 0.02, L + 0.04), Transform3D(b, Vector3(m.x, m.y + 0.03, 0)), "toile_toit")
	for sx in [-1.0, 1.0]:
		RemonteeKit.boite(v, Vector3(0.05, 0.11, L), Transform3D(Basis.IDENTITY, Vector3(sx * W, H_TOIT - 0.035, 0)), VERT)
		RemonteeKit.boite(v, Vector3(0.008, 0.016, L - 0.1), Transform3D(Basis.IDENTITY, Vector3(sx * (W + 0.027), H_TOIT - 0.035, 0)), LISERE)
	# courbes de pavillon (cerces) tous les 0,8 m environ, et aux bouts la rive
	var nc: int = 12
	for ic in range(nc + 1):
		var z: float = -L * 0.5 + 0.02 + (L - 0.04) * float(ic) / float(nc)
		var bout: bool = ic == 0 or ic == nc
		for i2 in range(n):
			var u2: float = -1.0 + 2.0 * float(i2) / float(n)
			var u3: float = -1.0 + 2.0 * float(i2 + 1) / float(n)
			var q0: Vector3 = Vector3(u2 * W, H_TOIT + FLECHE_TOIT * (1.0 - u2 * u2) - 0.03, z)
			var q1: Vector3 = Vector3(u3 * W, H_TOIT + FLECHE_TOIT * (1.0 - u3 * u3) - 0.03, z)
			RemonteeKit.poutre(v, q0, q1, 0.04, 0.09 if bout else 0.05, VERT if bout else CREME, Vector3.UP)


## Châssis : deux longerons, traverses, croix de contreventement, deux essieux (roue à double boudin d'un côté, roue
## plate de l'autre), freins de voie à mâchoires sur le rail-guide, tringlerie, barre de traction et culot du câble à
## l'amont, tampon à l'aval.
func _chassis(v: Node3D) -> void:
	var xl: float = demi_ecart + 0.17
	var yl: float = 0.50
	var lg: float = L_VOITURE - 0.25
	var I: Transform3D = Transform3D.IDENTITY
	for sx in [-1.0, 1.0]:
		_b(v, Vector3(0.09, 0.20, lg), I, Vector3(sx * xl, yl, 0), FONCE)
		_b(v, Vector3(0.16, 0.02, lg), I, Vector3(sx * xl, yl + 0.10, 0), FONCE)
		_b(v, Vector3(0.16, 0.02, lg), I, Vector3(sx * xl, yl - 0.10, 0), FONCE)
	for zt in [-lg * 0.5 + 0.04, -Z_BOGIE - 0.7, -Z_BOGIE + 0.7, 0.0, Z_BOGIE - 0.7, Z_BOGIE + 0.7, lg * 0.5 - 0.04]:
		_b(v, Vector3(2.0 * xl + 0.09, 0.18, 0.08), I, Vector3(0, yl, zt), FONCE)
	# croix de contreventement entre les essieux
	RemonteeKit.poutre(v, Vector3(-xl, yl, -Z_BOGIE + 0.7), Vector3(xl, yl, 0.0), 0.06, 0.012, FONCE)
	RemonteeKit.poutre(v, Vector3(xl, yl, -Z_BOGIE + 0.7), Vector3(-xl, yl, 0.0), 0.06, 0.012, FONCE)
	RemonteeKit.poutre(v, Vector3(-xl, yl, Z_BOGIE - 0.7), Vector3(xl, yl, 0.0), 0.06, 0.012, FONCE)
	RemonteeKit.poutre(v, Vector3(xl, yl, Z_BOGIE - 0.7), Vector3(-xl, yl, 0.0), 0.06, 0.012, FONCE)
	# consoles qui portent la caisse en gradins : une sous chaque cloison
	for k in range(N_COMP + 1):
		var zc: float = (float(N_COMP) * 0.5 - float(k)) * L_COMP
		var yh: float = H_PLANCHER + (L_COMP * 0.5) * PENTE_GRADINS - 0.05
		for sx2 in [-1.0, 1.0]:
			_b(v, Vector3(0.07, yh - yl, 0.07), I, Vector3(sx2 * xl, (yh + yl) * 0.5, zc + 0.04), FONCE)
			RemonteeKit.poutre(v, Vector3(sx2 * xl, yl + 0.08, zc - 0.55), Vector3(sx2 * xl, yh - 0.06, zc), 0.05, 0.012, FONCE)
	var guide_gauche: bool = numero != 2
	var axe: Basis = Basis(Vector3.BACK, PI * 0.5)
	var xg: float = (-1.0 if guide_gauche else 1.0) * demi_ecart
	for zb in [-Z_BOGIE, Z_BOGIE]:
		# essieu tournant : arbre rond ; sur celui d'amont, la grande roue dentée et le tambour à gorges du frein
		# automatique (photos du dessous de la voiture) — ESTIMÉ
		var ess: Node3D = Node3D.new()
		ess.name = "Essieu"
		ess.set_meta("mobile", true)
		ess.position = Vector3(0, R_ROUE, zb)
		v.add_child(ess)
		_roues.append(ess)
		RemonteeKit.cylindre(ess, 0.045, 0.045, 2.0 * demi_ecart + 0.36, Transform3D(axe, Vector3.ZERO), "acier", 10)
		if zb < 0.0:
			RemonteeKit.cylindre(ess, 0.215, 0.215, 0.07, Transform3D(axe, Vector3(-0.17, 0, 0)), "peinture_gris", 28)
			for idt in range(28):
				var adt: float = TAU * float(idt) / 28.0
				_b(ess, Vector3(0.07, 0.034, 0.026), I, Vector3(-0.17, 0.228 * cos(adt), 0.228 * sin(adt)), "peinture_gris", Basis(Vector3.RIGHT, adt))
			RemonteeKit.cylindre(ess, 0.17, 0.17, 0.16, Transform3D(axe, Vector3(0.10, 0, 0)), "fonte_noire", 20)
			for xg2 in [0.03, 0.10, 0.17]:
				RemonteeKit.cylindre(ess, 0.182, 0.182, 0.022, Transform3D(axe, Vector3(xg2, 0, 0)), "fonte_noire", 20)
			MeshMerge.merge(ess, [], "Essieu")
		# plaques de garde rivetées de part et d'autre des boîtes d'essieu, sous le longeron
		for sxg in [-1.0, 1.0]:
			for dxg in [-0.085, 0.085]:
				_b(v, Vector3(0.012, 0.20, 0.34), I, Vector3(sxg * xl + dxg, yl - 0.10 - 0.10, zb), FONCE)
			for izr in range(5):
				_b(v, Vector3(0.20, 0.02, 0.02), I, Vector3(sxg * xl, yl - 0.13, zb - 0.14 + 0.07 * float(izr)), FONCE)
		for sx3 in [-1.0, 1.0]:
			# boîte d'essieu, ressort à lames
			_b(v, Vector3(0.14, 0.22, 0.20), I, Vector3(sx3 * xl, R_ROUE + 0.02, zb), "fonte_noire")
			for il in range(4):
				_b(v, Vector3(0.06, 0.012, 0.86 - float(il) * 0.16), I, Vector3(sx3 * xl, R_ROUE + 0.15 + float(il) * 0.013, zb), "acier_noir")
			var piv: Node3D = Node3D.new()
			piv.name = "Roue"
			piv.set_meta("mobile", true)
			piv.position = Vector3(sx3 * demi_ecart, R_ROUE, zb)
			v.add_child(piv)
			_roues.append(piv)
			# roue-guide à double boudin (elle enserre le champignon du rail extérieur) ; en face, roue à tambour large,
			# sans boudin, qui franchit les lacunes de l'évitement. Voile plein à cinq lumières, comme sur les photos.
			var guide: bool = (sx3 < 0.0) == guide_gauche
			var lt: float = 0.070 if guide else L_TAMBOUR
			RemonteeKit.cylindre(piv, R_ROUE, R_ROUE, lt, Transform3D(axe, Vector3.ZERO), "acier", 24)
			if guide:
				for fx in [-1.0, 1.0]:
					# boudin : flanc incliné vers la table, 35 mm de saillie, 44 mm entre le champignon (55 mm) et lui
					RemonteeKit.cylindre(piv, R_ROUE + 0.035, R_ROUE + 0.035, 0.016, Transform3D(axe, Vector3(fx * 0.057, 0, 0)), "acier", 24)
					RemonteeKit.cylindre(piv, R_ROUE + (0.035 if fx > 0.0 else 0.0), R_ROUE + (0.0 if fx > 0.0 else 0.035), 0.014, Transform3D(axe, Vector3(fx * 0.042, 0, 0)), "acier", 24)
			var demi: float = (0.066 if guide else lt * 0.5) + 0.001
			for fx2 in [-1.0, 1.0]:
				RemonteeKit.cylindre(piv, R_ROUE - 0.045, R_ROUE - 0.045, 0.004, Transform3D(axe, Vector3(fx2 * demi, 0, 0)), "peinture_gris", 24)
				for ih in range(5):
					var ah: float = TAU * float(ih) / 5.0
					RemonteeKit.cylindre(piv, 0.042, 0.042, 0.004, Transform3D(axe, Vector3(fx2 * (demi + 0.002), 0.165 * cos(ah), 0.165 * sin(ah))), "fonte_noire", 10)
				RemonteeKit.cylindre(piv, 0.075, 0.06, 0.05, Transform3D(axe, Vector3(fx2 * (demi + 0.025), 0, 0)), "fonte_noire", 12)
			MeshMerge.merge(piv, [], "Roue")
	# freins de voie : trois paires de mâchoires qui enserrent le champignon du rail-guide, vis et renvois
	for zf in [-Z_BOGIE + 0.55, Z_BOGIE - 0.55, Z_BOGIE + 0.55]:
		for sm in [-1.0, 1.0]:
			_b(v, Vector3(0.045, 0.17, 0.34), I, Vector3(xg + sm * 0.060, 0.035, zf), "fonte_noire")
			_b(v, Vector3(0.03, 0.26, 0.05), I, Vector3(xg + sm * 0.075, 0.25, zf), "acier_noir")
		_b(v, Vector3(0.26, 0.05, 0.10), I, Vector3(xg, 0.37, zf), "fonte_noire")
		RemonteeKit.barre(v, Vector3(xg, 0.37, zf), Vector3(0.0, 0.40, zf), 0.018, "acier", 6)
	# arbre longitudinal des freins (vis sans fin), embrayage sur l'essieu amont, tringle des leviers
	RemonteeKit.barre(v, Vector3(0.0, 0.40, -Z_BOGIE - 0.3), Vector3(0.0, 0.40, Z_BOGIE + 0.7), 0.022, "acier", 8)
	RemonteeKit.cylindre(v, 0.10, 0.10, 0.05, Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0.0, 0.40, -Z_BOGIE + 0.02)), "acier", 14)
	RemonteeKit.barre(v, Vector3(-DEMI_LARGEUR + 0.22, 0.62, -DEMI_L + 0.5), Vector3(-DEMI_LARGEUR + 0.22, 0.62, DEMI_L - 0.5), 0.012, "acier_noir", 5)
	# barre de traction : du culot du câble (au bout amont, dans l'axe) à la traverse de l'essieu amont
	RemonteeKit.barre(v, Vector3(0.0, Y_FOND, -DEMI_L), Vector3(0.0, yl - 0.06, -Z_BOGIE - 0.7), 0.028, "acier", 8)
	RemonteeKit.cylindre(v, 0.05, 0.035, 0.30, Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0.0, Y_FOND, -DEMI_L + 0.05)), "fonte_noire", 10)
	_b(v, Vector3(0.20, 0.10, 0.16), I, Vector3(0.0, yl - 0.06, -Z_BOGIE - 0.7), "fonte_noire")
	# tampons de bois à l'aval
	for sx4 in [-1.0, 1.0]:
		_b(v, Vector3(0.16, 0.16, 0.14), I, Vector3(sx4 * xl, yl, lg * 0.5 + 0.07), "bois_fonce")


func tourner_roues(d: float) -> void:
	for piv in _roues:
		(piv as Node3D).rotation.x = -d / R_ROUE


## Portes : ouverture (0 à 1) du côté gauche (x < 0) et du côté droit.
func ouvrir_portes(gauche: float, droite: float) -> void:
	var o: Vector2 = Vector2(gauche, droite)
	if o == _ouv:
		return
	_ouv = o
	for sx in [-1, 1]:
		var t: float = smoothstep(0.0, 1.0, gauche if sx < 0 else droite)
		for p in _portes_cote[sx]:
			var n: Node3D = p[0]
			n.transform.basis = (n.get_meta("base") as Basis) * Basis(Vector3.UP, float(p[1]) * t)


func portes(t: float) -> void:
	ouvrir_portes(t, t)


## Lanternes : le jour, celles de l'avant en marche ; la nuit, les quatre, même à l'arrêt, avec les lueurs de la caisse.
func phares(vers_amont: bool, oui: bool) -> void:
	var nuit: bool = RemonteeKit.facteur_metal() < 0.75
	var etat: int = (4 if nuit else 0) | (2 if oui else 0) | (1 if vers_amont else 0)
	if etat == _etat_feux:
		return
	_etat_feux = etat
	for k in range(2):
		var allume: bool = nuit or (oui and (k == 0) == vers_amont)
		for f in _feux[k]:
			(f as MeshInstance3D).material_override = _feu(allume)
	for h in _halos:
		if is_instance_valid(h):
			(h as OmniLight3D).visible = nuit


## Formes de collision (repère de la voiture) : [taille, transformée, côté de la porte (0 : paroi fixe)].
static func formes_voiture() -> Array:
	var r: Array = []
	var nv: Basis = niveau()
	var W: float = DEMI_LARGEUR
	var ep: float = 0.6
	var a: float = angle()
	var lh: float = L_COMP * cos(a)
	for k in range(N_COMP):
		var x: Transform3D = repere_comp(k)
		var h: float = h_sous_toit(x.origin, 0.0)
		r.append([Vector3(2.0 * W, ep, lh + 0.1), Transform3D(nv, x * Vector3(0, -ep * 0.5, 0)), 0])
		# cloisons (verticales) : amont et aval
		for cote in [-1.0, 1.0]:
			r.append([Vector3(2.0 * W, h + 0.6, 0.10), Transform3D(nv, x * Vector3(0, h * 0.5, cote * (lh * 0.5 + 0.03))), 0])
		for sx in [-1, 1]:
			var xs: float = float(sx) * W
			# (passage plus large que le portillon dessiné : la baie, d'aplomb pour une voie à 39 %, penche de 7 à 8° dans
			# les gares — 54,5 % en bas, 24,4 % en haut — et le piéton, d'aplomb lui, n'avait que 7 à 11 cm de jeu dans
			# 0,62 m : il restait coincé contre le panneau en gare haute. Portillons ouverts, on passe sur 1,1 m)
			var l_passage: float = lh - 2.0 * L_FIXE_COLLISION
			for sp in [-1.0, 1.0]:
				r.append([Vector3(0.12, h, L_FIXE_COLLISION), Transform3D(nv, x * Vector3(xs, h * 0.5, sp * (l_passage + L_FIXE_COLLISION) * 0.5)), 0])
			r.append([Vector3(0.12, h, l_passage), Transform3D(nv, x * Vector3(xs, h * 0.5, 0)), sx])
	for amont in [false, true]:
		var xp: Transform3D = repere_plate(amont)
		var sz: float = -1.0 if amont else 1.0
		var lp: float = L_PLATE * cos(a)
		r.append([Vector3(2.0 * W, ep, lp), Transform3D(nv, xp * Vector3(0, -ep * 0.5, 0)), 0])
		r.append([Vector3(2.0 * W, 1.1, 0.08), Transform3D(nv, xp * Vector3(0, 0.55, sz * lp * 0.5)), 0])
		for sx2 in [-1.0, 1.0]:
			r.append([Vector3(0.08, 1.1, lp), Transform3D(nv, xp * Vector3(sx2 * W, 0.55, 0)), 0])
	r.append([Vector3(2.0 * W + 0.2, 0.2, L_VOITURE + 0.3), Transform3D(Basis.IDENTITY, Vector3(0, H_TOIT + 0.2, 0)), 0])
	return r
