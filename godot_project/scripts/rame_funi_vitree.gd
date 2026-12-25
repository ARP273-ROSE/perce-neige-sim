class_name RameFuniVitree
extends VehiculeRemontee
## Rame de funiculaire à l'air libre : deux voitures vitrées attelées, compartiments en gradins, portes coulissantes à
## deux vantaux de chaque côté, bogies à deux essieux (une roue à double boudin, l'autre plate : aiguillage passif).
## Le nœud de la rame est au milieu de l'attelage ; chaque voiture (« Voiture0 » à l'aval, « Voiture1 » à l'amont) est
## posée par la ligne sur ses deux bogies (FuniAirLibre._placer), donc articulée en courbe.
##
## Repère d'une voiture : origine sur le dessus des rails au milieu de la voiture, −Z vers l'amont, Y normal à la voie.
## Sources (lues le 24/12/2026) : rame de 26 m en deux voitures de 138 places, 24 t à vide, bogies neufs de 2019
## (page du constructeur des bogies ; liens dans le complément de la station) ; voie de 1,435 m (fiche
## d'un forum de remontées mécaniques, non relue à la source). ESTIMÉ : largeur 3,0 m, hauteur, nombre de
## compartiments (4 par voiture), portes, aménagement intérieur, compartiments cloisonnés.

const L_VOITURE: float = 12.6           # 2 × 12,6 + 0,8 d'attelage = 26 m (source)
const JEU_ATTELAGE: float = 0.8         # ESTIMÉ
const DEMI_L: float = L_VOITURE + JEU_ATTELAGE * 0.5      # demi-longueur de la rame (13 m)
const DEMI_LARGEUR: float = 1.5         # ESTIMÉ
const N_COMP: int = 4                   # compartiments par voiture (ESTIMÉ)
const L_COMP: float = 3.0
const PENTE_GRADINS: float = 0.30       # planchers de niveau à la pente moyenne de la ligne (29 %, source)
const H_PLANCHER: float = 1.05          # plancher au milieu d'un compartiment, au-dessus des rails
const H_TOIT: float = 3.75
const Y_FOND: float = 0.45
const Y_JUPE: float = 1.45              # haut de la jupe pleine (au-dessus : vitrage)
const L_PORTE: float = 1.40             # baie à deux vantaux
const H_PORTE: float = 2.05
const Z_BOGIE: float = 3.8              # pivot des bogies depuis le milieu de la voiture
const R_ROUE: float = 0.30
const N_RANG: int = 6                   # passagers dessinés : 6 × 6 par compartiment (288 pour 276)

var demi_ecart: float = 0.7175
var voitures: Array = []                # [Node3D, Node3D]
var _portes_cote: Dictionary = {-1: [], 1: []}     # côté → [[nœud, position fermée, course en z], …]
var _roues: Array = []
var _feux: Array = []                   # [[disques amont], [disques aval]]
var _ouv: Vector2 = Vector2(-1.0, -1.0)
static var _mat_plafond: StandardMaterial3D = null
static var _mat_feu: StandardMaterial3D = null


## Milieu de la voiture j le long de la voie, depuis le milieu de la rame (m, + vers l'amont).
static func ds_voiture(j: int) -> float:
	return (float(j) - 0.5) * (L_VOITURE + JEU_ATTELAGE)


## Milieu du compartiment k (0 en bas) d'une voiture, repère de la voiture.
static func z_comp(k: int) -> float:
	return (float(N_COMP - 1) * 0.5 - float(k)) * L_COMP


static func compartiment(z: float) -> int:
	return clampi(int(floor((float(N_COMP) * 0.5 * L_COMP - z) / L_COMP)), 0, N_COMP - 1)


## Hauteur du plancher au droit de z (repère de la voiture) : de niveau quand la voie est à PENTE_GRADINS.
static func y_plancher(z: float) -> float:
	return H_PLANCHER + (z - z_comp(compartiment(z))) * PENTE_GRADINS


static func niveau() -> Basis:
	return Basis(Vector3.RIGHT, -atan(PENTE_GRADINS))


## Places dessinées (repère de la rame, voie droite) : debout, 6 × 6 par compartiment.
func places_debout() -> Array:
	var out: Array = []
	var nv: Basis = niveau()
	for j in range(2):
		var zc: float = -ds_voiture(j)
		for k in range(N_COMP):
			for iz in range(N_RANG):
				var z: float = z_comp(k) + (L_COMP - 0.5) * (-0.5 + (float(iz) + 0.5) / float(N_RANG))
				for ix in range(N_RANG):
					var x: float = (2.0 * DEMI_LARGEUR - 0.7) * (-0.5 + (float(ix) + 0.5) / float(N_RANG))
					out.append([Transform3D(nv, Vector3(x, y_plancher(z), z + zc)), false])
	return out


func place_assise(i: int = -1, _avant: bool = false) -> Vector3:
	var k: int = clampi(i if i >= 0 else 0, 0, 2 * N_COMP - 1)
	return Vector3(0.5, H_PLANCHER + 0.02, z_comp(k % N_COMP) - ds_voiture(k / N_COMP))


func inclinaison(_a: float) -> void:
	pass


func balancer(_dt: float, _en_gare: bool, _libre: bool = false) -> void:
	pass


func construire() -> void:
	_vider()
	for j in range(2):
		_voiture(j)
		_fusionner(j)
	_attelage()


func construire_par_tranches(pause: Callable) -> void:
	_vider()
	for j in range(2):
		_voiture(j)
		await pause.call()
		var v: Node3D = voitures[j]
		await MeshMerge.merge_par_tranches(v, _mobiles(v), "Rame", false, pause)
		await pause.call()
	_attelage()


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
		if c.has_meta("mobile"):
			g.append(c)
	return g


func _fusionner(j: int) -> void:
	var v: Node3D = voitures[j]
	MeshMerge.merge(v, _mobiles(v), "Rame")


static func _b(p: Node3D, taille: Vector3, c: Vector3, m: String, b: Basis = Basis.IDENTITY) -> MeshInstance3D:
	return RemonteeKit.boite(p, taille, Transform3D(b, c), m)


static func _vitre(p: Node3D, taille: Vector3, c: Vector3, b: Basis = Basis.IDENTITY) -> MeshInstance3D:
	var mi: MeshInstance3D = _b(p, taille, c, "cabine_noire", b)
	mi.material_override = VehiculeFunival.vitre_funi()
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


static func mat_plafond() -> StandardMaterial3D:
	if _mat_plafond == null:
		var m: StandardMaterial3D = StandardMaterial3D.new()
		m.albedo_color = Color(1.0, 0.97, 0.90)
		m.emission_enabled = true
		m.emission = Color(1.0, 0.95, 0.85)
		m.emission_energy_multiplier = 1.6
		_mat_plafond = m
	return _mat_plafond


## Une voiture : châssis, jupe, montants, vitrages, toit vitré, planchers en gradins, cloisons, barres, bancs,
## réglettes, portes, bogies ; feux au bout libre.
func _voiture(j: int) -> void:
	var v: Node3D = Node3D.new()
	v.name = "Voiture%d" % j
	v.position = Vector3(0.0, 0.0, -ds_voiture(j))
	add_child(v)
	voitures.append(v)
	var W: float = DEMI_LARGEUR
	var hl: float = L_VOITURE * 0.5
	var nv: Basis = niveau()
	var blanc: String = "cabine_blanche"
	var sombre: String = "peinture_anthracite"
	# châssis et jupe
	_b(v, Vector3(2.0 * W - 0.3, 0.22, L_VOITURE - 0.2), Vector3(0, Y_FOND + 0.11, 0), "acier_noir")
	for sx in [-1.0, 1.0]:
		_b(v, Vector3(0.06, Y_JUPE - Y_FOND, L_VOITURE), Vector3(sx * (W - 0.03), (Y_JUPE + Y_FOND) * 0.5, 0), sombre)
		_b(v, Vector3(0.07, 0.10, L_VOITURE), Vector3(sx * (W - 0.03), Y_JUPE + 0.05, 0), blanc)
		# longeron de toit
		_b(v, Vector3(0.14, 0.14, L_VOITURE), Vector3(sx * (W - 0.07), H_TOIT - 0.07, 0), blanc)
	# toit vitré : nervures aux cloisons, verre entre elles, faîtière
	_b(v, Vector3(0.10, 0.08, L_VOITURE), Vector3(0, H_TOIT - 0.04, 0), blanc)
	_vitre(v, Vector3(2.0 * W - 0.28, 0.02, L_VOITURE - 0.2), Vector3(0, H_TOIT - 0.03, 0))
	# bouts : pied plein, pare-brise, montants
	for sz in [-1.0, 1.0]:
		var zb: float = sz * (hl - 0.04)
		_b(v, Vector3(2.0 * W, Y_JUPE + 0.10 - Y_FOND, 0.08), Vector3(0, (Y_JUPE + 0.10 + Y_FOND) * 0.5, zb), sombre)
		_vitre(v, Vector3(2.0 * W - 0.2, H_TOIT - Y_JUPE - 0.24, 0.02), Vector3(0, (H_TOIT + Y_JUPE) * 0.5 - 0.02, zb))
		_b(v, Vector3(2.0 * W, 0.14, 0.10), Vector3(0, H_TOIT - 0.07, zb), blanc)
		for sx in [-1.0, 1.0]:
			_b(v, Vector3(0.12, H_TOIT - Y_JUPE, 0.12), Vector3(sx * (W - 0.06), (H_TOIT + Y_JUPE) * 0.5, sz * (hl - 0.06)), blanc)
	# feux au bout libre de la rame (voiture 0 : aval, +Z ; voiture 1 : amont, −Z)
	var sz_libre: float = 1.0 if j == 0 else -1.0
	for sx in [-1.0, 1.0]:
		var f: MeshInstance3D = RemonteeKit.cylindre(v, 0.09, 0.09, 0.04,
			Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(sx * (W - 0.35), Y_JUPE - 0.25, sz_libre * (hl + 0.01))), "blanc_plaque", 12)
		f.set_meta("mobile", true)
		f.material_override = _feu(false)
		(_feux[0 if j == 1 else 1] as Array).append(f)
	for k in range(N_COMP):
		var zc: float = z_comp(k)
		var yc: float = H_PLANCHER
		# plancher de niveau, bandeau clair au pied du vitrage (il suit les gradins)
		_b(v, Vector3(2.0 * W - 0.12, 0.06, L_COMP / cos(atan(PENTE_GRADINS))), Vector3(0, yc - 0.03, zc), "tapis_fonce", nv)
		# cloison côté amont du compartiment (le plancher suivant est plus haut) : pleine jusqu'à la taille, verre au-dessus
		var z_cl: float = zc - L_COMP * 0.5
		var y_bas: float = y_plancher(z_cl + 0.01)
		if k < N_COMP - 1:
			var y_haut: float = y_plancher(z_cl - 0.01)
			_b(v, Vector3(2.0 * W - 0.12, y_haut + 0.9 - y_bas + 0.3, 0.06), Vector3(0, (y_haut + 0.9 + y_bas - 0.3) * 0.5, z_cl), blanc)
			_vitre(v, Vector3(2.0 * W - 0.2, H_TOIT - 0.12 - y_haut - 0.9, 0.02), Vector3(0, (H_TOIT - 0.12 + y_haut + 0.9) * 0.5, z_cl))
			_b(v, Vector3(2.0 * W - 0.14, 0.08, 0.10), Vector3(0, H_TOIT - 0.10, z_cl), blanc)
		# banc contre la cloison amont, barres de maintien, réglette
		_b(v, Vector3(2.0 * W - 0.5, 0.06, 0.40), Vector3(0, y_bas + 0.46, z_cl + 0.26), "assise_grise")
		_b(v, Vector3(2.0 * W - 0.5, 0.40, 0.05), Vector3(0, y_bas + 0.26, z_cl + 0.44), "coque_siege")
		for sx in [-1.0, 1.0]:
			var yp: float = y_plancher(zc + 0.5)
			RemonteeKit.cylindre(v, 0.02, 0.02, H_TOIT - 0.1 - yp, Transform3D(Basis.IDENTITY, Vector3(sx * 0.55, (H_TOIT - 0.1 + yp) * 0.5, zc + 0.5)), "galva", 8)
		var regl: MeshInstance3D = _b(v, Vector3(0.12, 0.03, L_COMP - 0.6), Vector3(0, H_TOIT - 0.10, zc), "blanc_plaque")
		regl.material_override = mat_plafond()
		regl.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		for sx in [-1.0, 1.0]:
			var xs: float = sx * (W - 0.03)
			# bandeau au pied du vitrage, de niveau
			_b(v, Vector3(0.07, 0.42, L_COMP / cos(atan(PENTE_GRADINS))), Vector3(xs, yc + 0.10, zc), blanc, nv)
			# montants : cloisons et baie de porte
			for zm in [zc - L_COMP * 0.5, zc + L_COMP * 0.5]:
				_b(v, Vector3(0.10, H_TOIT - Y_JUPE, 0.12), Vector3(xs, (H_TOIT + Y_JUPE) * 0.5, zm), blanc)
			for sp in [-1.0, 1.0]:
				_b(v, Vector3(0.09, H_TOIT - Y_JUPE, 0.07), Vector3(xs, (H_TOIT + Y_JUPE) * 0.5, zc + sp * (L_PORTE * 0.5 + 0.035)), blanc)
				# vitre fixe entre le montant de cloison et la baie
				var l_fixe: float = (L_COMP - L_PORTE) * 0.5 - 0.13
				_vitre(v, Vector3(0.02, H_TOIT - 0.14 - Y_JUPE - 0.10, l_fixe), Vector3(xs, (H_TOIT - 0.14 + Y_JUPE + 0.10) * 0.5, zc + sp * (L_PORTE * 0.5 + 0.07 + l_fixe * 0.5)))
			# linteau de la baie, imposte vitrée
			_b(v, Vector3(0.09, 0.08, L_PORTE), Vector3(xs, yc + H_PORTE + 0.04, zc), blanc)
			_vitre(v, Vector3(0.02, H_TOIT - 0.14 - yc - H_PORTE - 0.08, L_PORTE), Vector3(xs, (H_TOIT - 0.14 + yc + H_PORTE + 0.08) * 0.5, zc))
			_porte(v, int(sx), zc, yc)
	for zb2 in [-Z_BOGIE, Z_BOGIE]:
		_bogie(v, zb2)


func _feu(allume: bool) -> StandardMaterial3D:
	if _mat_feu == null:
		_mat_feu = StandardMaterial3D.new()
		_mat_feu.albedo_color = Color(1.0, 0.97, 0.88)
		_mat_feu.emission_enabled = true
		_mat_feu.emission = Color(1.0, 0.95, 0.82)
		_mat_feu.emission_energy_multiplier = 4.0
	return _mat_feu if allume else RemonteeKit.mat("blanc_plaque")


## Baie de porte : deux vantaux vitrés (pied plein) qui se déboîtent puis coulissent devant les vitres fixes.
func _porte(v: Node3D, sx: int, zc: float, yc: float) -> void:
	var lv: float = L_PORTE * 0.5
	for sp in [-1.0, 1.0]:
		var p: Node3D = Node3D.new()
		p.name = "Porte_%d_%d_%d" % [compartiment(zc), sx, int(sp)]
		p.set_meta("mobile", true)
		v.add_child(p)
		_b(p, Vector3(0.04, 0.45, lv - 0.01), Vector3(0, -H_PORTE * 0.5 + 0.225, 0), "cabine_blanche")
		for zm in [-lv * 0.5 + 0.025, lv * 0.5 - 0.025]:
			_b(p, Vector3(0.04, H_PORTE, 0.05), Vector3(0, 0, zm), "cabine_blanche")
		_b(p, Vector3(0.04, 0.06, lv), Vector3(0, H_PORTE * 0.5 - 0.03, 0), "cabine_blanche")
		var g: MeshInstance3D = _vitre(p, Vector3(0.015, H_PORTE - 0.51, lv - 0.1), Vector3(0, 0.195, 0))
		g.set_meta(MeshMerge.SANS_FUSION, true)
		# poignée en creux, joint central
		_b(p, Vector3(0.05, 0.9, 0.03), Vector3(float(sx) * 0.01, 0.0, -sp * (lv * 0.5 - 0.04)), "joint")
		MeshMerge.merge(p, [g], "Porte")
		var ferme: Vector3 = Vector3(float(sx) * (DEMI_LARGEUR + 0.025), yc + H_PORTE * 0.5, zc + sp * lv * 0.5)
		p.position = ferme
		(_portes_cote[sx] as Array).append([p, ferme, Vector3(float(sx) * 0.07, 0.0, sp * (lv + 0.04))])


func _bogie(v: Node3D, zc: float) -> void:
	var y_ax: float = R_ROUE
	var xl: float = demi_ecart + 0.20
	for sx in [-1.0, 1.0]:
		_b(v, Vector3(0.12, 0.18, 2.5), Vector3(sx * xl, y_ax + 0.16, zc), "acier_noir")
	_b(v, Vector3(2.0 * xl, 0.20, 0.34), Vector3(0, y_ax + 0.20, zc), "acier_noir")
	var guide_gauche: bool = numero != 2
	var axe: Basis = Basis(Vector3.BACK, PI * 0.5)
	for dz in [-0.9, 0.9]:
		_b(v, Vector3(2.0 * demi_ecart + 0.3, 0.09, 0.09), Vector3(0, y_ax, zc + dz), "acier")
		for sx in [-1.0, 1.0]:
			var piv: Node3D = Node3D.new()
			piv.name = "Roue"
			piv.set_meta("mobile", true)
			piv.position = Vector3(sx * demi_ecart, y_ax, zc + dz)
			v.add_child(piv)
			_roues.append(piv)
			var ext: float = sx * 0.07
			if (sx < 0.0) == guide_gauche:
				RemonteeKit.cylindre(piv, R_ROUE, R_ROUE, 0.10, Transform3D(axe, Vector3.ZERO), "acier", 20)
				for fx in [-0.065, 0.065]:
					RemonteeKit.cylindre(piv, R_ROUE + 0.035, R_ROUE + 0.035, 0.025, Transform3D(axe, Vector3(fx, 0, 0)), "acier", 20)
			else:
				ext = sx * 0.13
				RemonteeKit.cylindre(piv, R_ROUE, R_ROUE, 0.24, Transform3D(axe, Vector3.ZERO), "acier", 20)
			RemonteeKit.cylindre(piv, 0.09, 0.09, 0.02, Transform3D(axe, Vector3(ext, 0, 0)), "galva", 12)
			_b(piv, Vector3(0.015, 2.0 * R_ROUE - 0.08, 0.05), Vector3(ext, 0, 0), "galva")
			MeshMerge.merge(piv, [], "Roue")


## Barre d'attelage et soufflet bas entre les deux voitures (repère de la rame).
func _attelage() -> void:
	var a: Node3D = Node3D.new()
	a.name = "Attelage"
	add_child(a)
	_b(a, Vector3(0.16, 0.12, JEU_ATTELAGE + 0.6), Vector3(0, Y_FOND + 0.10, 0), "acier_noir")
	_b(a, Vector3(1.2, 0.5, JEU_ATTELAGE - 0.1), Vector3(0, Y_FOND + 0.45, 0), "caoutchouc")
	MeshMerge.merge(a, [], "Attelage")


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
		var t: float = gauche if sx < 0 else droite
		for p in _portes_cote[sx]:
			CommandesGare.poser_vantail(p[0] as Node3D, p[1] as Vector3, p[2] as Vector3, t)


func portes(t: float) -> void:
	ouvrir_portes(t, t)


func phares(vers_amont: bool, oui: bool) -> void:
	for k in range(2):
		var allume: bool = oui and (k == 0) == vers_amont
		for f in _feux[k]:
			(f as MeshInstance3D).material_override = _feu(allume)


## Formes de collision d'une voiture (son repère) : [taille, transformée, côté de la baie (0 : paroi fixe)].
## Planchers épais de 0,6 m (la caisse est déplacée à chaque image : un plancher mince se faisait traverser).
static func formes_voiture() -> Array:
	var r: Array = []
	var nv: Basis = niveau()
	var W: float = DEMI_LARGEUR
	var hl: float = L_VOITURE * 0.5
	var ep: float = 0.6
	var lf: float = L_COMP / cos(atan(PENTE_GRADINS))
	for k in range(N_COMP):
		var zc: float = z_comp(k)
		r.append([Vector3(2.0 * W, ep, lf), Transform3D(nv, Vector3(0, H_PLANCHER, zc) + nv * Vector3(0, -ep * 0.5, 0)), 0])
		if k < N_COMP - 1:
			r.append([Vector3(2.0 * W, H_TOIT, 0.12), Transform3D(Basis.IDENTITY, Vector3(0, H_TOIT * 0.5, zc - L_COMP * 0.5)), 0])
		for sx in [-1, 1]:
			var xs: float = float(sx) * W
			var l_fixe: float = (L_COMP - L_PORTE) * 0.5
			for sp in [-1.0, 1.0]:
				r.append([Vector3(0.12, H_TOIT, l_fixe), Transform3D(Basis.IDENTITY, Vector3(xs, H_TOIT * 0.5, zc + sp * (L_PORTE + l_fixe) * 0.5)), 0])
			r.append([Vector3(0.12, H_TOIT, L_PORTE), Transform3D(Basis.IDENTITY, Vector3(xs, H_TOIT * 0.5, zc)), sx])
	for sz in [-1.0, 1.0]:
		r.append([Vector3(2.0 * W, H_TOIT, 0.2), Transform3D(Basis.IDENTITY, Vector3(0, H_TOIT * 0.5, sz * (hl - 0.1))), 0])
	r.append([Vector3(2.0 * W, 0.2, L_VOITURE), Transform3D(Basis.IDENTITY, Vector3(0, H_TOIT + 0.1, 0)), 0])
	return r
