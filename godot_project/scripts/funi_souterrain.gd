class_name FuniSouterrain
extends Funival
## Funiculaire entièrement souterrain (premier : Zermatt – Sunnegga, Garaventa 2013) : la rame, la voie, le tube, les
## galets, le câble, la marche et le pupitre du Funival, sur un tracé tiré des données de la station (réglages de la
## ligne, table REGLAGES : « souterrain », profondeurs des gares, pentes, sortie amont, livrée, écartement).
## Rien dehors : pas de viaduc ni de portail en ligne ; deux gares souterraines voûtées, chacune au bout d'une galerie
## à pied qui débouche à l'air libre ; le relief n'est percé qu'aux bouches des galeries.
##
## Repère : celui du Funival (d distance en plan depuis la gare aval, −Z vers l'amont).
## Sources (lues le 21/12/2026) : standseilbahnen.ch (1 520 m, 1 599 → 2 279 m, rame de 29,19 m, 200 personnes,
## évitement), Wikipédia (1 545 m, 698 m de dénivelé, voie de 1 000 mm, 63 % au plus, 48,7 % en moyenne), panneau de la
## gare aval (1 620 m) ; photos de la gare aval, du tunnel et de la rame (formes et teintes seulement). Les longueurs
## divergent : la longueur en plan est celle du tracé de la carte (1 412 m), le dénivelé celui du relief entre les gares,
## moins les profondeurs des gares (ESTIMÉES).

## Pente en gare : celle pour laquelle les compartiments de la rame sont de niveau (même rame que le Funival).
const PENTE_GARE: float = VehiculeFunival.PENTE_GRADINS
const PENTE_MAXI: float = 0.63               # fiche
const L_GARE_SOUT: float = 36.0                   # quai en plan, à PENTE_GARE (rame de 32 m, marge)
const LARG_ESC: float = 2.6                  # escaliers de chaque côté de la voie (ESTIMÉ, photos de la gare aval)
const H_MUR: float = 4.4                     # naissance de la voûte au-dessus des rails
const H_VOUTE: float = 2.1                   # flèche de la voûte (surbaissée, claire)
const BAS_SALLE: float = -1.6                # bas des murs sous les rails (le tube y entre)
const L_PALIER: float = 6.0                  # palier en bout de salle, de plain-pied avec la galerie
const DEMI_GAL: float = 1.6                  # galerie à pied : 3,2 m de large, 3,0 m de haut (ESTIMÉ)
const H_GAL: float = 3.0
const L_GALERIE_MAX: float = 250.0
const PENTE_RAMPE_GAL: float = 0.12                # rampe de la tranchée, du terrain au portail (ESTIMÉ, pente douce)
const COUCHE_RELIEF_MINI: float = 1.0        # roche au-dessus de la galerie : en deçà, bouche percée dans le relief

var prof_aval: float = 17.6       # rails sous le relief au bout aval (gare à 1 620 m : panneau ; ESTIMÉ)
var prof_amont: float = 11.1      # rails sous le relief au bout amont (gare enterrée, voir _preparer_voie)
var noeuds_pente: Array = []      # [[d, pente]] : forme du profil entre les gares (calée sur les bouts)
var sortie_amont: float = 1.0     # galerie amont : +1 à droite en montant, −1 à gauche, 0 dans l'axe
var livree: String = "facettes"
var ecart_voie: float = 1.0       # écartement (m)
## Salle des machines (réglage « machinerie ») : "amont" — la machinerie du Funival (poulies de déviation, quatre
## poulies motrices, réducteurs, moteurs, freins) sous le palier de la gare amont et derrière son fond vitré, vue par
## la fosse ouverte du palier et par la baie ; "" — aucune.
var machinerie: String = ""
## Fosse du palier amont sur les poulies de déviation : ±FOSSE_MX, de FOSSE_MD0 à FOSSE_MD1 au-delà du bout de la voie.
const FOSSE_MX: float = 1.2
const FOSSE_MD0: float = 0.7
const FOSSE_MD1: float = 4.8
const BAIE_X: float = 2.8         # baie vitrée du fond du palier amont : demi-largeur, hauteur
const BAIE_H: float = 2.6
var couverture_min: float = INF   # roche au-dessus des rails, au plus juste entre les gares (m), et où (d)
var d_couverture_min: float = 0.0
var pente_maxi_voie: float = 0.0
var _k_pente: float = 1.0
var _y_pal: Array = [0.0, 0.0]    # sol des paliers de bout [aval, amont]
## Galeries : [origine du sol (repère de la ligne), direction horizontale, longueur jusqu'à la bouche (relief au niveau
## du sol), longueur de la coque percée avant le portail, distance du portail (au-delà : tranchée à ciel ouvert)]
var _gal: Array = []
var _mat_voute: StandardMaterial3D = null


func _init() -> void:
	tout_souterrain = true


func places_cabine() -> int:
	return int(reglage("places", 200))


func _lire_reglages() -> void:
	prof_aval = float(reglage("profondeur_aval", prof_aval))
	prof_amont = float(reglage("profondeur_amont", prof_amont))
	noeuds_pente = reglage("pentes", []) as Array
	sortie_amont = float(reglage("sortie_amont", sortie_amont))
	livree = String(reglage("livree", livree))
	ecart_voie = float(reglage("ecartement", ecart_voie))
	machinerie = String(reglage("machinerie", machinerie))


var _v_fiche: float = 0.0


func construire() -> void:
	_lire_reglages()
	# (la vitesse de la fiche, posée par RemonteesDomaine : pas les 12 m/s du Funival)
	_v_fiche = vitesse
	await super.construire()
	vitesse = _v_fiche


# --- voie --------------------------------------------------------------------------------

## Pente de base en d (plan) : PENTE_GARE le long des quais, ailleurs les nœuds des données (interpolés), PENTE_GARE
## sans eux.
func _pente_base(d: float) -> float:
	var L: float = longueur_h()
	if d <= L_GARE_SOUT or d >= L - L_GARE_SOUT or noeuds_pente.size() < 2:
		return PENTE_GARE
	var k: int = 0
	while k + 2 < noeuds_pente.size() and float(noeuds_pente[k + 1][0]) < d:
		k += 1
	var a: Array = noeuds_pente[k]
	var b: Array = noeuds_pente[k + 1]
	return lerpf(float(a[1]), float(b[1]), clampf((d - float(a[0])) / maxf(float(b[0]) - float(a[0]), 0.01), 0.0, 1.0))


func _pente_k(d: float, k: float) -> float:
	if d <= L_GARE_SOUT or d >= longueur_h() - L_GARE_SOUT:
		return PENTE_GARE
	return clampf(PENTE_GARE + (_pente_base(d) - PENTE_GARE) * k, 0.05, PENTE_MAXI)


func _montee(k: float) -> float:
	var L: float = longueur_h()
	var y: float = 0.0
	var d: float = 0.0
	while d < L - 0.001:
		var d2: float = minf(d + 1.0, L)
		y += (_pente_k(d, k) + _pente_k(d2, k)) * 0.5 * (d2 - d)
		d = d2
	return y


## Profil des rails : du bout aval (prof_aval sous le relief) au bout amont (prof_amont sous le relief), pente des
## quais aux deux gares, entre elles la forme des nœuds, mise à l'échelle pour rejoindre les deux bouts.
## Gare amont enterrée : le relief monte de 50 % au bas de son quai, plus que la voie qui y est à 30 % ; à fleur au bout
## amont, le bas de la salle et le tube qui la précède sortaient du versant (moins de 3 m de roche) : 10 m plus bas
## (calcul du 22/12/2026 sur le profil de la carte : couverture de 12 m au moins sous la ligne, 5 m au bas de la gare).
func _preparer_voie() -> void:
	var L: float = longueur_h()
	_y_aval = terrain(0.0)
	_y_amont = terrain(L)
	var y0: float = _y_aval - prof_aval
	var y1: float = _y_amont - prof_amont
	var lo: float = 0.0
	var hi: float = 4.0
	# (ligne moins raide que ses quais : la montée DIMINUE quand la forme est accentuée. Cherchée dans l'autre sens, la
	# mise à l'échelle butait à 4 au Dôme Express : rails à 5 %, bout amont 186 m trop bas — 27/12/2026)
	var croissante: bool = _montee(hi) > _montee(lo)
	for _i in range(40):
		var m: float = (lo + hi) * 0.5
		if (_montee(m) < y1 - y0) == croissante:
			lo = m
		else:
			hi = m
	_k_pente = (lo + hi) * 0.5
	var n: int = int(ceil(L / PAS_PROFIL)) + 1
	var prof: PackedFloat32Array = PackedFloat32Array()
	prof.resize(n)
	var y: float = y0
	var d: float = 0.0
	prof[0] = y0
	pente_maxi_voie = 0.0
	for k in range(1, n):
		var dk: float = minf(float(k) * PAS_PROFIL, L)
		while d < dk - 0.001:
			var d2: float = minf(d + 1.0, dk)
			var p1: float = _pente_k(d, _k_pente)
			var p2: float = _pente_k(d2, _k_pente)
			pente_maxi_voie = maxf(pente_maxi_voie, maxf(p1, p2))
			y += (p1 + p2) * 0.5 * (d2 - d)
			d = d2
		prof[k] = y
	_prof = prof
	portail_d = -1.0                 # (pas de portail : tout est sous terre)
	_y_portail = y0
	_table_s()
	# roche au-dessus des rails entre les gares (sous l'axe et à 3 m de part et d'autre)
	couverture_min = INF
	var dc: float = L_GARE_SOUT + 5.0
	while dc < L - L_GARE_SOUT - 5.0:
		var c: float = INF
		for x in [-3.0, 0.0, 3.0]:
			c = minf(c, _sol(x, -dc) - y_voie(dc))
		if c < couverture_min:
			couverture_min = c
			d_couverture_min = dc
		dc += 5.0
	_y_pal[0] = y_voie(0.0) + 1.0
	_y_pal[1] = _plancher_quai(false, VehiculeFunival.N_COMP - 1).y
	print("FUNI_SOUTERRAIN %s : rails %.1f → %.1f m (relief %.1f → %.1f), pente maxi %.1f %%, moyenne %.1f %% (k %.3f), couverture mini %.1f m à %.0f m" % [
		name, y0, y1, _y_aval, _y_amont, pente_maxi_voie * 100.0, (y1 - y0) / L * 100.0, _k_pente, couverture_min, d_couverture_min])
	if absf(y - y1) > 0.5:
		push_warning("%s : profil souterrain non raccordé, rails à %.1f m au bout amont pour %.1f m voulus" % [name, y, y1])


## Bornes des salles (d) : aval de −L_PALIER au haut du quai, amont du bas du quai à L + L_PALIER.
func _salle_aval_fin() -> float:
	return L_GARE_SOUT - 1.5


func _salle_amont_debut() -> float:
	return longueur_h() - L_GARE_SOUT + 1.5


func trace_voie() -> TraceFuni:
	var t: TraceFuni = super.trace_voie()
	var L: float = longueur_h()
	t.tube_debut = s_de_d(_salle_aval_fin() - 0.5)
	t.tube_fin = s_de_d(_salle_amont_debut() + 0.5)
	t.carre_bas_fin = t.tube_debut
	t.carre_haut_debut = t.tube_fin
	# galets au pas régulier, d'un bout de quai à l'autre (pas de supports numérotés relevés)
	t.galets_reperes = []
	t.galets_debut = s_de_d(2.0)
	t.galets_fin = s_de_d(L - 1.0)
	return t


# --- construction ----------------------------------------------------------------------

func _construire_corps() -> void:
	if _v_fiche > 0.0:
		vitesse = _v_fiche
	_preparer_voie()
	voie = 0.0
	H_CABLE_GARE = 0.0
	await _pause("funiculaire souterrain : tracé")
	await cuire_textures(_pause.bind("funiculaire souterrain : matières"))
	await _tunnel()
	await _pause("funiculaire souterrain : tunnel")
	_galeries()
	_salles()
	await _pause("funiculaire souterrain : gares")
	if _machinerie_en_haut():
		_machinerie_amont()
		await _pause("funiculaire souterrain : machinerie")
	_amenager_relief.call_deferred()
	_habiller(_chantier if _chantier != null else self)
	for k in range(2):
		var v: VehiculeFunival = VehiculeFunival.new()
		v.construit_par_la_ligne = true
		v.famille = famille
		v.numero = k + 1
		v.livree = livree
		v.demi_ecart = ecart_voie * 0.5
		_enfant(v)
		await v.construire_par_tranches(_pause.bind("funiculaire souterrain : véhicule"))
		_vehicules.append([v, 0.0])
		# éclairage intérieur à toute heure (la rame roule sous terre ; la nuit, EclairagesNuit y ajoute le sien)
		if EclairagesNuit.lumieres_max() > 0:
			for dz in [-8.0, 0.0, 8.0]:
				var o: OmniLight3D = OmniLight3D.new()
				o.name = "PlafondSouterrain"
				o.light_color = Color(1.0, 0.95, 0.86)
				o.light_energy = 1.1
				o.omni_range = 7.0
				o.shadow_enabled = false
				o.position = Vector3(0.0, VehiculeFunival.y_plancher(dz) + 2.1, dz)
				v.add_child(o)
		await _pause("funiculaire souterrain : véhicule")
	_s = _x_quai(true)
	_maj_positions()
	if avec_collisions:
		_collisions_funi()
		await _pause("funiculaire souterrain : collisions")
		for i in range(2):
			_corps_vehicule(i)


## Tube, voie, galets, câble et éclairage du Perce-Neige sur le tracé (comme au Funival), d'une salle à l'autre.
func _tunnel() -> void:
	var L: float = longueur_h()
	var t: TraceFuni = trace_voie()
	tunnel_pn = TunnelBuilder.new()
	tunnel_pn.name = "TunnelPN"
	tunnel_pn.trace = t
	tunnel_pn.ring_spacing = 3.0
	tunnel_pn.ring_segments = 20
	tunnel_pn.tunnel_radius = R_TUNNEL
	tunnel_pn.passing_offset_max = E_VOIES * 0.5
	tunnel_pn.wall_cable_x_local = -(R_TUNNEL - 0.11)
	tunnel_pn.station_low_end = t.tube_debut
	tunnel_pn.station_high_start = t.tube_fin
	await tunnel_pn.build_par_etapes(_pause.bind("funiculaire souterrain : tunnel"))
	voie_pn = TrackBuilder.new()
	voie_pn.name = "VoiePN"
	voie_pn.trace = t
	voie_pn.gauge_m = ecart_voie
	voie_pn.pit_low_end = 0.0
	voie_pn.pit_high_start = t.longueur
	# passerelle-escalier à gauche en montant (photo du tube : passerelle et éclairage du même côté ; lequel, ESTIMÉ)
	voie_pn.walkway_side = -1.0
	voie_pn.walkway_s0 = t.tube_debut
	voie_pn.sleepers_s0 = 0.0
	voie_pn.walkway_s1 = t.tube_fin
	await voie_pn.build_par_etapes(tunnel_pn, _pause.bind("funiculaire souterrain : voie"))
	lumieres_pn = TunnelLights.new()
	lumieres_pn.name = "TunnelLightsPN"
	lumieres_pn.spacing_m = ECART_LAMPES
	lumieres_pn.un_sur = 1
	lumieres_pn.neon_color = Color(1.0, 0.93, 0.80)
	lumieres_pn.neon_taille = Vector3(0.06, 0.20, 0.70)
	lumieres_pn.wall_offset = R_TUNNEL - 0.10
	lumieres_pn.height_offset = 1.7 - RAIL_SUR_CENTRE
	lumieres_pn.light_energy = 4.0
	lumieres_pn.build(tunnel_pn)
	await _pause("funiculaire souterrain : tunnel")
	for n in [tunnel_pn, voie_pn, lumieres_pn]:
		_marquer_voie(n)
		_enfant(n)
	await _pause("funiculaire souterrain : tunnel")


# --- gares -------------------------------------------------------------------------------

func _mat_salle() -> StandardMaterial3D:
	if _mat_voute == null:
		var m: StandardMaterial3D = StandardMaterial3D.new()
		m.resource_name = "funi_voute_claire"
		m.albedo_color = Color(0.86, 0.83, 0.72)        # voûte crème (photo de la gare aval)
		m.roughness = 0.9
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		_mat_voute = m
	return _mat_voute


## Coupe d'une salle (repère des rails) : murs de BAS_SALLE à H_MUR, voûte surbaissée ; de gauche à droite.
func _coupe_salle(avec_murs: bool = true) -> PackedVector2Array:
	var hx: float = _hx()
	var p: PackedVector2Array = PackedVector2Array()
	if avec_murs:
		p.append(Vector2(-hx, BAS_SALLE))
	for k in range(13):
		var a: float = PI - PI * float(k) / 12.0
		p.append(Vector2(hx * cos(a), H_MUR + H_VOUTE * sin(a)))
	if avec_murs:
		p.append(Vector2(hx, BAS_SALLE))
	return p


func _hx() -> float:
	return VehiculeFunival.DEMI_LARGEUR + 0.05 + LARG_ESC


## Sol d'une galerie (repère de la ligne) au départ, direction, longueur ; la bouche est là où le relief descend au
## niveau du sol (au plus L_GALERIE_MAX) ; percée sur sa fin là où il reste moins de COUCHE_RELIEF_MINI de roche.
func _galerie(o: Vector3, u: Vector3) -> Array:
	var l: float = 0.0
	while l < L_GALERIE_MAX:
		var q: Vector3 = o + u * l
		if _sol(q.x, q.z) <= o.y + 0.3:
			break
		l += 1.0
	l += 1.0
	# portail : là où le relief ne passe plus au-dessus de la voûte ; au-delà, tranchée à ciel ouvert jusqu'à la bouche
	var lb: float = 4.0
	while lb < l - 1.0:
		var q1: Vector3 = o + u * lb
		if _sol(q1.x, q1.z) < o.y + H_GAL + 1.0:
			break
		lb += 1.0
	if lb >= l - 1.0:
		lb = l
	# entrée de la tranchée : là où la rampe, montant du portail à PENTE_RAMPE_GAL, rejoint le terrain
	var le: float = lb
	while le < l:
		var q3: Vector3 = o + u * le
		# (0,4 m de marge : le relief de collision, en triangles, s'écarte de _sol, bilinéaire, jusqu'à ~0,4 m)
		if _sol(q3.x, q3.z) <= o.y + PENTE_RAMPE_GAL * (le - lb) - 0.4:
			break
		le += 0.5
	var lp: float = 0.0
	while lp < lb:
		var q2: Vector3 = o + u * (lb - lp)
		if _sol(q2.x, q2.z) > o.y + H_GAL + 0.4 + COUCHE_RELIEF_MINI:
			break
		lp += 1.0
	return [o, u, le, minf(lp + 2.0, lb), lb]


func _galeries() -> void:
	var L: float = longueur_h()
	_gal.clear()
	# aval : dans l'axe, vers l'aval, depuis le bout du palier
	_gal.append(_galerie(Vector3(0.0, _y_pal[0], L_PALIER), Vector3(0, 0, 1)))
	# amont : de côté (ou dans l'axe), depuis le milieu du palier
	var dm: float = L + L_PALIER * 0.5 + 0.25
	if absf(sortie_amont) > 0.5:
		var sg: float = signf(sortie_amont)
		_gal.append(_galerie(Vector3(sg * _hx(), _y_pal[1], -dm), Vector3(sg, 0, 0)))
	else:
		_gal.append(_galerie(Vector3(0.0, _y_pal[1], -(L + L_PALIER)), Vector3(0, 0, -1)))
	for g in _gal:
		print("FUNI_SOUTERRAIN %s : galerie de %.0f m, portail à %.0f m, bouche en %s, coque percée sur %.0f m" % [name, g[2], g[4],
			((g[0] as Vector3) + (g[1] as Vector3) * float(g[2])).snappedf(0.1), g[3]])


## Hauteur du relief au-dessus du sol de la galerie, au plus haut entre l0 et l1 (repère de la galerie).
func _haut_tranchee(gl: Array, l0: float, l1: float) -> float:
	var o: Vector3 = gl[0]
	var u: Vector3 = gl[1]
	var h: float = 0.0
	var e: float = l0
	while e <= l1 + 0.01:
		for x in [-DEMI_GAL - 0.4, 0.0, DEMI_GAL + 0.4]:
			var q: Vector3 = o + u * e + u.cross(Vector3.UP) * x
			h = maxf(h, _sol(q.x, q.z) - o.y)
		e += 1.0
	return h


## Portail de béton encastré dans la pente là où le relief ne couvre plus la voûte : mur de tête percé, encadrement
## sombre, puis tranchée à ciel ouvert jusqu'à la bouche (dalle et murs de soutènement suivant le relief, par 2 m).
func _portail_galerie(g: Node3D, gl: Array) -> void:
	var xg: Transform3D = _xf_galerie(gl)
	var lg: float = gl[2]
	var lb: float = gl[4]
	var bx: Callable = func(t: Vector3, c: Vector3, m: String) -> void:
		RemonteeKit.boite(g, t, xg * Transform3D(Basis.IDENTITY, c), m)
	# mur de tête : au ras du relief (au moins 0,4 m au-dessus de la voûte), large de 3 m de part et d'autre
	var la: float = 3.0
	var ht: float = maxf(_ras_tranchee(gl, lb - 0.6, lb, DEMI_GAL + la), H_GAL + 0.4)
	for sx in [-1.0, 1.0]:
		bx.call(Vector3(la, ht + 0.6, 0.6), Vector3(sx * (DEMI_GAL + la * 0.5), ht * 0.5 - 0.3, -lb - 0.3), "beton")
	bx.call(Vector3(2.0 * DEMI_GAL, ht - H_GAL, 0.6), Vector3(0, (ht + H_GAL) * 0.5, -lb - 0.3), "beton")
	# encadrement sombre de l'ouverture
	bx.call(Vector3(2.0 * DEMI_GAL + 0.5, 0.3, 0.2), Vector3(0, H_GAL + 0.15, -lb - 0.68), "peinture_anthracite")
	for sx2 in [-1.0, 1.0]:
		bx.call(Vector3(0.25, H_GAL + 0.3, 0.2), Vector3(sx2 * (DEMI_GAL + 0.12), (H_GAL + 0.3) * 0.5, -lb - 0.68), "peinture_anthracite")
	# rampe du terrain au portail et seuil
	for rp in _rampes_gal():
		if (rp[2] as Array) == gl:
			# (dalle vue mince, 6 cm, dessus au même niveau : là où le terrain est plus bas, pas de bord épais en l'air)
			var tr: Transform3D = rp[1]
			var t0: Vector3 = rp[0]
			RemonteeKit.boite(g, Vector3(t0.x, 0.06, t0.z), tr * Transform3D(Basis.IDENTITY, Vector3(0, t0.y * 0.5 - 0.03, 0)), "beton")
	if lg - lb < 0.5:
		return
	# tranchée creusée : murs de soutènement au ras du relief, par tronçons de 2 m
	var e: float = lb + 0.6
	while e < lg - 0.01:
		var e1: float = minf(e + 2.0, lg)
		var y_bas: float = PENTE_RAMPE_GAL * (e - lb) - 0.6
		var y_haut: float = _ras_tranchee(gl, e, e1, DEMI_GAL + 0.4)
		if y_haut - PENTE_RAMPE_GAL * (e1 - lb) > 0.15:
			for sx3 in [-1.0, 1.0]:
				bx.call(Vector3(0.35, y_haut - y_bas, e1 - e + 0.02), Vector3(sx3 * (DEMI_GAL + 0.18), (y_haut + y_bas) * 0.5, -(e + e1) * 0.5), "beton")
		e = e1


## Relief au plus bas (au-dessus du sol de la galerie) le long des deux murs à ±x, de l0 à l1 : le haut des murs y
## est posé, au ras du terrain.
func _ras_tranchee(gl: Array, l0: float, l1: float, x: float) -> float:
	var o: Vector3 = gl[0]
	var u: Vector3 = gl[1]
	var h: float = INF
	var e: float = l0
	while e <= l1 + 0.01:
		for sx in [-1.0, 1.0]:
			var q: Vector3 = o + u * e + u.cross(Vector3.UP) * (sx * x)
			h = minf(h, _sol(q.x, q.z) - o.y)
		e += 0.5
	return h


## Rampes des tranchées [taille, repère (ligne), galerie] : dalle inclinée à PENTE_RAMPE_GAL du portail à l'entrée, son
## dessus sur la ligne du sol de marche.
func _rampes_gal() -> Array:
	var r: Array = []
	for gl in _gal:
		var lg: float = gl[2]
		var lb: float = gl[4]
		if lg - lb >= 0.5:
			var a: float = atan(PENTE_RAMPE_GAL)
			var lr: float = (lg - lb) / cos(a) + 0.1
			var c: Vector3 = Vector3(0, PENTE_RAMPE_GAL * (lg - lb) * 0.5, -(lb + lg) * 0.5) - Vector3(0, cos(a), sin(a)) * 0.2
			r.append([Vector3(2.0 * DEMI_GAL + 0.4, 0.4, lr), _xf_galerie(gl) * Transform3D(Basis(Vector3.RIGHT, a), c), gl])
		# seuil : dalle qui redescend dans le terrain au-delà de l'entrée (pas de marche ni de bord en l'air) ; aussi sans
		# tranchée, là où la pente du versant tombe d'un coup à la bouche (Dôme Express, gare du haut : 1 m de vide au
		# bout de la galerie, on ne pouvait plus y rentrer — banc_funi_souterrain, 27/12/2026). Longue de 3,2 m, plus si le
		# terrain est encore plus bas (12 m au plus).
		var a2: float = -atan(0.35)
		var y_e: float = PENTE_RAMPE_GAL * (lg - lb)
		var ls: float = 3.2
		while ls < 12.0:
			var q: Vector3 = (gl[0] as Vector3) + (gl[1] as Vector3) * (lg + ls)
			if _sol(q.x, q.z) - float((gl[0] as Vector3).y) >= y_e - 0.35 * ls + 0.4:
				break
			ls += 0.4
		var c2: Vector3 = Vector3(0, y_e - 0.35 * ls * 0.5, -(lg + ls * 0.5)) - Vector3(0, cos(a2), sin(a2)) * 0.2
		r.append([Vector3(2.0 * DEMI_GAL + 0.4, 0.4, ls / cos(a2) + 0.01), _xf_galerie(gl) * Transform3D(Basis(Vector3.RIGHT, a2), c2), gl])
	return r


## Sol de marche d'une galerie à la distance e (repère de la ligne, y) : plat jusqu'au portail, puis la rampe.
func y_sol_galerie(gl: Array, e: float) -> float:
	return float((gl[0] as Vector3).y) + PENTE_RAMPE_GAL * clampf(e - float(gl[4]), 0.0, float(gl[2]) - float(gl[4]))


## Repère d'une galerie : x de côté, y vers le haut, −z le long d'elle (vers la bouche).
func _xf_galerie(g: Array) -> Transform3D:
	var u: Vector3 = g[1]
	return Transform3D(Basis.looking_at(u, Vector3.UP), g[0])


## Les deux salles, leurs paliers, escaliers, galeries, butoirs et lampes.
func _salles() -> void:
	var L: float = longueur_h()
	var hx: float = _hx()
	var g: Node3D = Node3D.new()
	g.name = "Gares"
	_enfant(g)
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	# salles : murs et voûte le long de la voie ; paliers des bouts : voûte seule (murs percés de leurs galeries)
	_extruder(st, _coupe_salle(), 0.0, _salle_aval_fin(), 2.0)
	_extruder(st, _coupe_salle(), _salle_amont_debut(), L, 2.0)
	_extruder(st, _coupe_salle(false), -L_PALIER, 0.0, 2.0)
	_extruder(st, _coupe_salle(false), L, L + L_PALIER, 2.0)
	# murs des paliers (repère des rails à plat : y_voie y est constant)
	var y_a: float = y_voie(0.0)
	var y_m: float = y_voie(L)
	for sx in [-1.0, 1.0]:
		_boite_st(st, Vector3(0.3, H_MUR - BAS_SALLE, L_PALIER), Vector3(sx * (hx + 0.15), y_a + (H_MUR + BAS_SALLE) * 0.5, L_PALIER * 0.5))
	var sg: float = signf(sortie_amont) if absf(sortie_amont) > 0.5 else 0.0
	var dm: float = L + L_PALIER * 0.5 + 0.25
	for sx in [-1.0, 1.0]:
		var xm: float = sx * (hx + 0.15)
		if sx == sg:
			# percé de la galerie : jambages et linteau
			var y_s: float = _y_pal[1]
			var lg0: float = (dm - DEMI_GAL) - L
			var lg1: float = (L + L_PALIER) - (dm + DEMI_GAL)
			_boite_st(st, Vector3(0.3, H_MUR - BAS_SALLE, lg0), Vector3(xm, y_m + (H_MUR + BAS_SALLE) * 0.5, -(L + lg0 * 0.5)))
			_boite_st(st, Vector3(0.3, H_MUR - BAS_SALLE, lg1), Vector3(xm, y_m + (H_MUR + BAS_SALLE) * 0.5, -(L + L_PALIER - lg1 * 0.5)))
			var y_l: float = y_s + H_GAL
			_boite_st(st, Vector3(0.3, y_m + H_MUR - y_l, 2.0 * DEMI_GAL), Vector3(xm, (y_l + y_m + H_MUR) * 0.5, -dm))
		else:
			_boite_st(st, Vector3(0.3, H_MUR - BAS_SALLE, L_PALIER), Vector3(xm, y_m + (H_MUR + BAS_SALLE) * 0.5, -(L + L_PALIER * 0.5)))
	# fonds des salles : à l'aval percé de la galerie, à l'amont plein (ou percé si elle part dans l'axe) ; têtes du tube
	_anneau(st, _coupe_salle(), _rect(DEMI_GAL, _y_pal[0] - y_a, _y_pal[0] - y_a + H_GAL), Transform3D(Basis.IDENTITY, Vector3(0, y_a, L_PALIER)))
	if sg == 0.0:
		_anneau(st, _coupe_salle(), _rect(DEMI_GAL, _y_pal[1] - y_m, _y_pal[1] - y_m + H_GAL), Transform3D(Basis.IDENTITY, Vector3(0, y_m, -(L + L_PALIER))))
	elif _machinerie_en_haut():
		# fond vitré sur la salle des machines (la baie est fermée par _salle_machinerie)
		_anneau(st, _coupe_salle(), _rect(BAIE_X, _y_pal[1] - y_m, _y_pal[1] - y_m + BAIE_H), Transform3D(Basis.IDENTITY, Vector3(0, y_m, -(L + L_PALIER))))
	else:
		_anneau(st, _coupe_salle(), PackedVector2Array(), Transform3D(Basis.IDENTITY, Vector3(0, y_m, -(L + L_PALIER))))
	for bout in [_salle_aval_fin(), _salle_amont_debut()]:
		var db: float = float(bout)
		var a: float = atan(pente_voie(db))
		var q: Vector2 = _axe_tube(db + RAIL_SUR_CENTRE * sin(a))
		var yb: float = y_voie(db)
		var ell: PackedVector2Array = PackedVector2Array()
		for k in range(24):
			var t: float = TAU * float(k) / 24.0
			ell.append(Vector2(R_TUNNEL * cos(t), q.y - yb + R_TUNNEL / cos(a) * sin(t)))
		_anneau(st, _coupe_salle(), ell, Transform3D(Basis.IDENTITY, Vector3(0, yb, -db)))
	# galeries : murs, voûte, sol ; coque de béton dehors (là où le relief ne la couvre plus)
	for gl in _gal:
		var xg: Transform3D = _xf_galerie(gl)
		var lg: float = gl[2]
		var lb: float = gl[4]
		var cg: PackedVector2Array = _rect(DEMI_GAL, 0.0, H_GAL)
		for k in range(cg.size()):
			var a0: Vector2 = cg[k]
			var a1: Vector2 = cg[(k + 1) % cg.size()]
			_quad_st(st, xg * Vector3(a0.x, a0.y, 0.0), xg * Vector3(a1.x, a1.y, 0.0), xg * Vector3(a1.x, a1.y, -lb), xg * Vector3(a0.x, a0.y, -lb))
		var lp: float = gl[3]
		for f in [[Vector3(0.35, H_GAL + 0.6, lp), Vector3(-(DEMI_GAL + 0.18), H_GAL * 0.5, -(lb - lp * 0.5))],
				[Vector3(0.35, H_GAL + 0.6, lp), Vector3(DEMI_GAL + 0.18, H_GAL * 0.5, -(lb - lp * 0.5))],
				[Vector3(2.0 * DEMI_GAL + 0.7, 0.35, lp), Vector3(0, H_GAL + 0.18, -(lb - lp * 0.5))]]:
			RemonteeKit.boite(g, f[0], xg * Transform3D(Basis.IDENTITY, f[1] as Vector3), "beton")
		_portail_galerie(g, gl)
	var mi: MeshInstance3D = _maillage(st, _mat_salle(), "Voutes", false)
	mi.reparent(g, false)
	# sols : paliers, galeries, fond de fosse de la voie dans les salles
	var sol: SurfaceTool = SurfaceTool.new()
	sol.begin(Mesh.PRIMITIVE_TRIANGLES)
	for b in _sols():
		_boite_ombree(sol, b[0], b[1], Color(0.62, 0.62, 0.60))
	for sx3 in [-1.0, 1.0]:
		for aval in [true, false]:
			for b2 in _gradins_s(sx3, aval, false):
				_boite_ombree(sol, b2[0], b2[1], Color(0.70, 0.69, 0.66))
	var ms: MeshInstance3D = _maillage(sol, mat_funi("cuit"), "Escaliers", false)
	ms.reparent(g, false)
	# mains courantes inox le long des murs des escaliers
	for sx4 in [-1.0, 1.0]:
		for aval2 in [true, false]:
			var dq: float = _x_quai(aval2)
			var d0: float = dq - VehiculeFunival.z_comp(0) - VehiculeFunival.l_comp() * 0.5
			var d1: float = dq - VehiculeFunival.z_comp(VehiculeFunival.N_COMP - 1) + VehiculeFunival.l_comp() * 0.5
			var ya: float = VehiculeFunival.y_plancher_monde(self, d0) + 0.95
			var yb2: float = VehiculeFunival.y_plancher_monde(self, d1) + 0.95
			RemonteeKit.barre(g, Vector3(sx4 * (hx - 0.08), ya, -d0), Vector3(sx4 * (hx - 0.08), yb2, -d1), 0.025, "acier", 8)
	# butoirs
	RemonteeKit.boite_en(g, Vector3(1.6, 0.9, 0.7), Vector3(0, y_voie(0.3) + 0.45, -0.3), "jaune_securite")
	if _machinerie_en_haut():
		# (deux tampons : les brins du câble passent entre eux vers les poulies de déviation)
		for sxb in [-1.0, 1.0]:
			RemonteeKit.boite_en(g, Vector3(0.5, 0.9, 0.7), Vector3(sxb * 0.55, y_voie(L - 0.3) + 0.45, -(L - 0.3)), "jaune_securite")
	else:
		RemonteeKit.boite_en(g, Vector3(1.6, 0.9, 0.7), Vector3(0, y_voie(L - 0.3) + 0.45, -(L - 0.3)), "jaune_securite")
	# lampes : bandeau lumineux sous la clé de voûte des salles et des galeries
	var lampes: SurfaceTool = SurfaceTool.new()
	lampes.begin(Mesh.PRIMITIVE_TRIANGLES)
	for pl in [[-L_PALIER, _salle_aval_fin()], [_salle_amont_debut(), L + L_PALIER]]:
		var d: float = float(pl[0]) + 2.0
		while d < float(pl[1]) - 1.0:
			_boite_st(lampes, Vector3(0.25, 0.05, 2.4), Vector3(0, y_voie(clampf(d, 0.0, L)) + H_MUR + H_VOUTE - 0.06, -d))
			d += 4.0
	for gl2 in _gal:
		var xg2: Transform3D = _xf_galerie(gl2)
		var e: float = 2.0
		while e < float(gl2[4]) - 1.0:
			_boite_st(lampes, Vector3(0.2, 0.05, 1.8), xg2 * Vector3(0, H_GAL - 0.04, -e))
			e += 6.0
	var ml: MeshInstance3D = _maillage(lampes, mat_funi("lampe"), "Lampes", false)
	ml.reparent(g, false)
	# lumières de salle (PC : vraies lumières, sans ombre)
	if EclairagesNuit.lumieres_max() > 0:
		for dl in [L_GARE_SOUT * 0.3, L_GARE_SOUT * 0.8, L - L_GARE_SOUT * 0.8, L - L_GARE_SOUT * 0.3]:
			var o: OmniLight3D = OmniLight3D.new()
			o.name = "LumiereSalle"
			o.light_color = Color(1.0, 0.95, 0.85)
			o.light_energy = 1.6
			o.omni_range = 22.0
			o.shadow_enabled = false
			o.position = Vector3(0, y_voie(dl) + H_MUR + 1.0, -dl)
			g.add_child(o)
	MeshMerge.merge(g, [mi, ms, ml], "Gares")


## Rectangle (porte de galerie) de demi-largeur e, de y0 à y1, dans le sens des aiguilles.
static func _rect(e: float, y0: float, y1: float) -> PackedVector2Array:
	return PackedVector2Array([Vector2(-e, y0), Vector2(-e, y1), Vector2(e, y1), Vector2(e, y0)])


static func _quad_st(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3) -> void:
	for v in [a, b, c, a, c, d]:
		st.add_vertex(v)


## Intersection du rayon c + t·u (t > 0) avec le contour fermé p : t le plus petit.
static func _rayon(p: PackedVector2Array, c: Vector2, u: Vector2) -> float:
	var best: float = INF
	for k in range(p.size()):
		var a: Vector2 = p[k]
		var b: Vector2 = p[(k + 1) % p.size()]
		var e: Vector2 = b - a
		var den: float = u.x * e.y - u.y * e.x
		if absf(den) < 1e-9:
			continue
		var w: Vector2 = a - c
		var t: float = (w.x * e.y - w.y * e.x) / den
		var s: float = (w.x * u.y - w.y * u.x) / den
		if t > 1e-4 and s >= -1e-4 and s <= 1.0001:
			best = minf(best, t)
	return best


## Paroi plane (plan xy de xf) entre le contour extérieur `ext` et le trou `trou` (vide : paroi pleine), en rayons
## depuis le centre du trou (ou du contour) : les deux contours sont étoilés autour de lui.
func _anneau(st: SurfaceTool, ext: PackedVector2Array, trou: PackedVector2Array, xf: Transform3D) -> void:
	var c: Vector2 = Vector2.ZERO
	var src: PackedVector2Array = trou if not trou.is_empty() else ext
	for q in src:
		c += q
	c /= float(src.size())
	var n: int = 48
	var prec_i: Vector2 = Vector2.INF
	var prec_e: Vector2 = Vector2.INF
	for k in range(n + 1):
		var a: float = TAU * float(k) / float(n)
		var u: Vector2 = Vector2(cos(a), sin(a))
		var pe: Vector2 = c + u * _rayon(ext, c, u)
		var pi_: Vector2 = c + u * (_rayon(trou, c, u) if not trou.is_empty() else 0.0)
		if k > 0:
			_quad_st(st, xf * Vector3(prec_i.x, prec_i.y, 0), xf * Vector3(pi_.x, pi_.y, 0), xf * Vector3(pe.x, pe.y, 0),
				xf * Vector3(prec_e.x, prec_e.y, 0))
		prec_i = pi_
		prec_e = pe


## Sols plats [taille, centre] : paliers des bouts, fond de la fosse des salles (sous les rails), galeries.
## Palier amont au-dessus de la machinerie : dalle de 0,3 m ouverte sur la fosse des poulies de déviation ; `pleins`
## (collisions) : le bloc plein, comme au Funival (on ne tombe pas dans la fosse, fermée par son garde-corps).
func _sols(pleins: bool = false) -> Array:
	var L: float = longueur_h()
	var hx: float = _hx()
	var r: Array = []
	var y_a: float = y_voie(0.0)
	r.append([Vector3(2.0 * hx, _y_pal[0] - (y_a + BAS_SALLE), L_PALIER - 0.5), Vector3(0, (_y_pal[0] + y_a + BAS_SALLE) * 0.5, (L_PALIER - 0.5) * 0.5 + 0.5)])
	var y_m: float = y_voie(L)
	if _machinerie_en_haut() and not pleins:
		var yd: float = _y_pal[1] - 0.15
		for m in [[-hx, -FOSSE_MX, 0.5, L_PALIER], [FOSSE_MX, hx, 0.5, L_PALIER], [-FOSSE_MX, FOSSE_MX, 0.5, FOSSE_MD0],
				[-FOSSE_MX, FOSSE_MX, FOSSE_MD1, L_PALIER]]:
			r.append([Vector3(float(m[1]) - float(m[0]), 0.3, float(m[3]) - float(m[2])),
				Vector3((float(m[0]) + float(m[1])) * 0.5, yd, -(L + (float(m[2]) + float(m[3])) * 0.5))])
	else:
		r.append([Vector3(2.0 * hx, _y_pal[1] - (y_m + BAS_SALLE), L_PALIER - 0.5), Vector3(0, (_y_pal[1] + y_m + BAS_SALLE) * 0.5, -(L + 0.5 + (L_PALIER - 0.5) * 0.5))])
	for gl in _gal:
		var u: Vector3 = gl[1]
		var lg: float = float(gl[4]) + 1.0 if float(gl[2]) - float(gl[4]) > 0.5 else float(gl[2]) + 2.0
		var c: Vector3 = (gl[0] as Vector3) + u * (lg * 0.5 - 1.0) + Vector3(0, -0.2, 0)
		var t: Vector3 = Vector3(2.0 * DEMI_GAL, 0.4, lg) if absf(u.z) > 0.5 else Vector3(lg, 0.4, 2.0 * DEMI_GAL)
		r.append([t, c])
	return r


## Escaliers d'un côté d'une salle, en boîtes [taille, centre] (repère de la ligne), ou avec `rampes` des dalles
## inclinées [taille, centre, angle] sous chaque volée : un palier au niveau du plancher de chaque compartiment de la
## rame à quai, une volée de marches de MARCHE entre deux paliers ; à l'aval, la première volée part du palier de bout ;
## à l'amont, le dernier palier rejoint celui du bout. Pleins jusqu'au bas de la fosse.
## Plancher (d, y) du compartiment k de la rame à quai : z_comp(k) le long de la caisse, inclinée comme la voie
## (Funival._placer) — les paliers des escaliers sont à sa hauteur.
func _plancher_quai(aval: bool, k: int) -> Vector2:
	var dq: float = _x_quai(aval)
	var zc: float = VehiculeFunival.z_comp(k)
	var pw: Vector3 = Vector3(0.0, y_voie(dq), -dq) + Basis(Vector3.RIGHT, atan(pente_voie(dq))) * Vector3(0.0, VehiculeFunival.y_plancher(zc), zc)
	return Vector2(-pw.z, pw.y)


func _gradins_s(sx: float, aval: bool, rampes: bool) -> Array:
	var r: Array = []
	var L: float = longueur_h()
	var n: int = VehiculeFunival.N_COMP
	var lc: float = VehiculeFunival.l_comp()
	var W: float = VehiculeFunival.DEMI_LARGEUR + 0.05
	var larg: float = _hx() - W
	var x: float = sx * (W + larg * 0.5)
	var y_prec: float = _y_pal[0] if aval else NAN
	var d_prec: float = -0.5 if aval else _salle_amont_debut() + 0.1    # fin (d) de la surface précédente
	for k in range(n):
		var pq: Vector2 = _plancher_quai(aval, k)
		var d: float = pq.x
		var y: float = pq.y
		if is_nan(y_prec):
			y_prec = y
		var d_bas: float = d_prec
		var h: float = y - y_prec
		var ns: int = clampi(int(ceil(absf(h) / MARCHE)), 0, 40)
		var lf: float = clampf(float(ns) * GIRON, 0.0, d + lc * 0.5 - d_bas - 0.4)
		var bas_f: float = y_voie(d) - 1.3
		if rampes and ns > 0:
			var lr: float = Vector2(lf, h).length()
			var a: float = atan2(h, lf)
			var c: Vector3 = Vector3(x, (y_prec + y) * 0.5, -(d_bas + lf * 0.5)) + Vector3(0, -0.1 * cos(a), -0.1 * sin(a))
			r.append([Vector3(larg, 0.2, lr + 0.05), c, a])
		elif ns > 0:
			for j in range(ns):
				var haut: float = y_prec + h * float(j + 1) / float(ns)
				var prof_m: float = lf / float(ns)
				var dm2: float = d_bas + prof_m * (float(j) + 0.5)
				var bas: float = minf(y_voie(dm2) - 1.3, haut - 0.12)
				r.append([Vector3(larg, haut - bas, prof_m + 0.01), Vector3(x, (haut + bas) * 0.5, -dm2)])
		var d_fin: float = d + lc * 0.5
		if k == n - 1:
			d_fin = (L + 0.5) if not aval else _salle_aval_fin() - 0.1
		var lp: float = d_fin - (d_bas + lf)
		var b0: float = minf(bas_f, y - 0.12)
		if rampes:
			b0 = y - 0.3
		r.append([Vector3(larg, y - b0, lp + 0.02), Vector3(x, (y + b0) * 0.5, -(d_bas + lf + lp * 0.5))])
		y_prec = y
		d_prec = d_fin
	return r


# --- salle des machines ---------------------------------------------------------------------

func _machinerie_en_haut() -> bool:
	return machinerie == "amont"


## Le câble défile à la vitesse de la rame LE LONG des rails (les poulies tournent à la vitesse vraie du câble).
func _s_cable_machinerie() -> float:
	return s_de_d(_s) if not _s_par_m.is_empty() else _s


## Lisses du garde-corps de la fosse du palier amont [emprise au sol (x, 0, z), pied (repère de la ligne)].
func _garde_corps_fosse() -> Array:
	if not _machinerie_en_haut():
		return []
	var L: float = longueur_h()
	var y: float = _y_pal[1]
	var lf: float = FOSSE_MD1 - FOSSE_MD0
	var zc: float = -(L + (FOSSE_MD0 + FOSSE_MD1) * 0.5)
	return [[Vector3(0.04, 0, lf), Vector3(-FOSSE_MX, y, zc)], [Vector3(0.04, 0, lf), Vector3(FOSSE_MX, y, zc)],
		[Vector3(2.0 * FOSSE_MX, 0, 0.04), Vector3(0, y, -(L + FOSSE_MD0))], [Vector3(2.0 * FOSSE_MX, 0, 0.04), Vector3(0, y, -(L + FOSSE_MD1))]]


## Étendue de la salle des machines (repère de la ligne) : [demi-largeur, d du mur de face, d du mur du fond].
func etendue_machinerie(c_h: Dictionary = {}) -> Array:
	var L: float = longueur_h()
	# (centres des poulies horizontales, comme Funival._machinerie_amont les pose)
	var q: float = sqrt(0.5)
	var xh: float = X_DEV_MACH + R_MOT_MACH * q + L_HORIZ_MACH * q - R_MOT_MACH * q
	var dh: float = L + 2.4 + R_DEV_MACH + R_MOT_MACH * q + L_HORIZ_MACH * q + R_MOT_MACH * q
	if c_h.has(1):
		xh = absf((c_h[1] as Vector3).x)
		dh = -(c_h[1] as Vector3).z
	return [maxf(xh + R_MOT_MACH + 2.0, 6.0), L + 0.7, dh + R_MOT_MACH + 2.2]


## Salle des machines de la gare amont, sous le palier et derrière son fond : sol vert, murs blancs à soubassement
## rouge (ceux du Funival — même constructeur de rame, salle réelle non relevée : ESTIMÉ), plafond bas sous le palier et
## la galerie, haut derrière la baie vitrée (sortie de côté) ; garde-corps de la fosse, vitrage de la baie, néons.
func _salle_machinerie(g: Node3D, c_h: Dictionary, y_sol: float) -> void:
	var L: float = longueur_h()
	var yr: float = y_voie(L)
	var yp: float = _y_pal[1]
	var hx: float = _hx()
	var et: Array = etendue_machinerie(c_h)
	var hxm: float = et[0]
	var d0: float = et[1]
	var d1: float = et[2]
	var dv: float = L + L_PALIER
	var haute: bool = absf(sortie_amont) > 0.5
	var y_bas: float = yp - 0.45
	var y_haut: float = yr + H_MUR + 0.5 if haute else y_bas
	var lz: float = d1 - d0
	var zm: float = -(d0 + d1) * 0.5
	RemonteeKit.boite_en(g, Vector3(2.0 * hxm, 0.2, lz), Vector3(0, y_sol - 0.1, zm), "vert_sol_machine")
	# triangle blanc au sol entre les poulies à 45°
	var tri: SurfaceTool = SurfaceTool.new()
	tri.begin(Mesh.PRIMITIVE_TRIANGLES)
	var zv0: float = -(L + 2.4 + R_DEV_MACH)
	for v in [Vector3(-0.3, y_sol + 0.01, zv0), Vector3(-2.6, y_sol + 0.01, zv0 - 2.4), Vector3(2.6, y_sol + 0.01, zv0 - 2.4),
			Vector3(-0.3, y_sol + 0.01, zv0), Vector3(2.6, y_sol + 0.01, zv0 - 2.4), Vector3(0.3, y_sol + 0.01, zv0)]:
		tri.set_normal(Vector3.UP)
		tri.add_vertex(v)
	var mi_t: MeshInstance3D = MeshInstance3D.new()
	mi_t.mesh = tri.commit()
	mi_t.material_override = RemonteeKit.mat("cabine_blanche")
	g.add_child(mi_t)
	# murs de côté et du fond : soubassement rouge de 1,6 m, blanc au-dessus (plafond bas, puis haut derrière la baie)
	for sx in [-1.0, 1.0]:
		var xm: float = sx * (hxm + 0.15)
		RemonteeKit.boite_en(g, Vector3(0.3, 1.6, lz), Vector3(xm, y_sol + 0.8, zm), "rouge_val")
		RemonteeKit.boite_en(g, Vector3(0.3, y_bas - y_sol - 1.6, lz), Vector3(xm, (y_bas + y_sol + 1.6) * 0.5, zm), "crepi")
		if haute:
			RemonteeKit.boite_en(g, Vector3(0.3, y_haut - y_bas, d1 - dv), Vector3(xm, (y_haut + y_bas) * 0.5, -(dv + d1) * 0.5), "crepi")
			# retombée entre le plafond bas et le plafond haut, de part et d'autre du fond du palier
			RemonteeKit.boite_en(g, Vector3(hxm - hx, y_haut - y_bas, 0.3), Vector3(sx * (hxm + hx) * 0.5, (y_haut + y_bas) * 0.5, -(dv + 0.15)), "crepi")
		# plafond bas, hors de l'emprise du palier (dessous de la galerie)
		RemonteeKit.boite_en(g, Vector3(hxm - hx, 0.15, (dv if haute else d1) - d0), Vector3(sx * (hxm + hx) * 0.5, y_bas + 0.075, -(d0 + (dv if haute else d1)) * 0.5), "crepi")
	RemonteeKit.boite_en(g, Vector3(2.0 * hxm, 1.6, 0.3), Vector3(0, y_sol + 0.8, -(d1 + 0.15)), "rouge_val")
	RemonteeKit.boite_en(g, Vector3(2.0 * hxm, y_haut - y_sol - 1.6, 0.3), Vector3(0, (y_haut + y_sol + 1.6) * 0.5, -(d1 + 0.15)), "crepi")
	if haute:
		RemonteeKit.boite_en(g, Vector3(2.0 * hxm, 0.15, d1 - dv), Vector3(0, y_haut + 0.075, -(dv + d1) * 0.5), "crepi")
	else:
		RemonteeKit.boite_en(g, Vector3(2.0 * hx, 0.15, d1 - dv), Vector3(0, y_bas + 0.075, -(dv + d1) * 0.5), "crepi")
	# mur de face, sous le bout de la voie : jusque sous les brins du câble au milieu, sous la dalle du palier ailleurs
	RemonteeKit.boite_en(g, Vector3(2.0 * FOSSE_MX, yr + 0.1 - y_sol, 0.2), Vector3(0, (yr + 0.1 + y_sol) * 0.5, -(d0 - 0.1)), "beton")
	for sx2 in [-1.0, 1.0]:
		RemonteeKit.boite_en(g, Vector3(hxm - FOSSE_MX, y_bas - y_sol, 0.2), Vector3(sx2 * (hxm + FOSSE_MX) * 0.5, (y_bas + y_sol) * 0.5, -(d0 - 0.1)), "beton")
	# garde-corps galvanisé de la fosse : poteaux, lisse et sous-lisse
	for gc in _garde_corps_fosse():
		var t: Vector3 = gc[0]
		var c: Vector3 = gc[1]
		for h in [0.55, 1.05]:
			RemonteeKit.boite_en(g, Vector3(maxf(t.x, 0.05), 0.05, maxf(t.z, 0.05)), c + Vector3(0, h, 0), "galva")
		var lg: float = maxf(t.x, t.z)
		var np: int = maxi(int(ceil(lg / 1.4)), 1)
		for k in range(np + 1):
			var f: float = float(k) / float(np) - 0.5
			RemonteeKit.boite_en(g, Vector3(0.05, 1.05, 0.05), c + Vector3(f * t.x if t.x > t.z else 0.0, 0.525, f * t.z if t.z >= t.x else 0.0), "galva")
	# baie vitrée du fond du palier : montants, traverses, verre
	if haute:
		var zb: float = -(dv + 0.02)
		for k2 in range(5):
			RemonteeKit.boite_en(g, Vector3(0.08, BAIE_H, 0.12), Vector3(lerpf(-BAIE_X, BAIE_X, float(k2) / 4.0), yp + BAIE_H * 0.5, zb), "acier_noir")
		for yt in [0.04, 1.05, BAIE_H - 0.04]:
			RemonteeKit.boite_en(g, Vector3(2.0 * BAIE_X, 0.08, 0.10), Vector3(0, yp + yt, zb), "acier_noir")
		RemonteeKit.boite_en(g, Vector3(2.0 * BAIE_X, BAIE_H, 0.02), Vector3(0, yp + BAIE_H * 0.5, zb), "vitre")
	# néons (bandeaux lumineux) sous les plafonds ; vraies lumières sur PC
	var lampes: SurfaceTool = SurfaceTool.new()
	lampes.begin(Mesh.PRIMITIVE_TRIANGLES)
	var pts_l: Array = []
	for sx3 in [-1.0, 1.0]:
		pts_l.append(Vector3(sx3 * (hx + hxm) * 0.5, y_bas - 0.04, -(d0 + dv) * 0.5))
		pts_l.append(Vector3(sx3 * hxm * 0.5, y_haut - 0.04, -(dv + d1) * 0.5))
	for pl in pts_l:
		_boite_st(lampes, Vector3(0.25, 0.06, 2.4), pl)
	var ml: MeshInstance3D = _maillage(lampes, mat_funi("lampe"), "LampesMachines", false)
	ml.reparent(g, false)
	if EclairagesNuit.lumieres_max() > 0:
		for pl2 in [Vector3(0, y_bas - 1.2, -(d0 + dv) * 0.5 - 1.0), Vector3(0, (y_haut + y_sol) * 0.5 + 1.0, -(dv + d1) * 0.5)]:
			var o: OmniLight3D = OmniLight3D.new()
			o.name = "LumiereMachines"
			o.light_color = Color(1.0, 0.96, 0.88)
			o.light_energy = 1.6
			o.omni_range = 16.0
			o.shadow_enabled = false
			o.position = pl2
			g.add_child(o)
	print("FUNI_SOUTERRAIN %s : salle des machines amont, %.1f × %.1f m, sol %.1f m sous les rails, %d poulies" % [name, 2.0 * hxm, lz, yr - y_sol, _roues_mach.size()])


# --- relief -------------------------------------------------------------------------------

func _volumes_bouches() -> Array:
	var l: Array = []
	var xf: Transform3D = global_transform
	for gl in _gal:
		var xg: Transform3D = _xf_galerie(gl)
		var lg: float = gl[2]
		var lp: float = gl[3]
		var lb: float = gl[4]
		var c: Vector3 = Vector3(0, H_GAL * 0.5 + 0.1, -(lb - lp * 0.5))
		var bs: Basis = Basis.from_scale(Vector3(DEMI_GAL - 0.02, H_GAL * 0.5 + 0.15, lp * 0.5 + 0.5))
		l.append(xf * xg * Transform3D(bs, c))
		# tranchée : à ciel ouvert, entre ses murs de soutènement
		if lg - lb > 1.0:
			var ht: float = _haut_tranchee(gl, lb, lg) + 1.0
			var l1: float = lg + 0.1           # (jusqu'au bout de la rampe, qui y rejoint le terrain)
			var ct: Vector3 = Vector3(0, ht * 0.5 - 0.2, -(lb - 0.3 + l1) * 0.5)
			var bt: Basis = Basis.from_scale(Vector3(DEMI_GAL + 0.15, ht * 0.5 + 0.2, (l1 - lb + 0.3) * 0.5))
			l.append(xf * xg * Transform3D(bt, ct))
	return l


func _amenager_relief() -> void:
	var rel: ReliefBuilder = relief_trous
	if rel == null or not is_instance_valid(rel) or not is_inside_tree() or _gal.is_empty():
		return
	# (sans_sol : le relief ne porte plus dans les tranchées — sinon le piéton marchait dessus, invisible, au-dessus de
	# la rampe, et butait sur le mur de tête du portail : banc de marche du 25/12/2026)
	rel.percer_volume("%s_bouches" % name, _volumes_bouches(), true)


func _reboucher_fosses() -> void:
	super._reboucher_fosses()
	if relief_trous != null and is_instance_valid(relief_trous):
		relief_trous.reboucher_volume("%s_bouches" % name)


# --- collisions ---------------------------------------------------------------------------

func _collisions_funi() -> void:
	var L: float = longueur_h()
	var hx: float = _hx()
	var W: float = VehiculeFunival.DEMI_LARGEUR + 0.05
	var corps: StaticBody3D = StaticBody3D.new()
	corps.name = "CollisionsLigne"
	corps.collision_layer = CollisionsJeu.COUCHE_DECOR | COUCHE_SOUTERRAIN
	corps.collision_mask = 0
	_enfant(corps)
	var murs: StaticBody3D = StaticBody3D.new()
	murs.name = "MursSouterrain"
	murs.collision_layer = COUCHE_SOUTERRAIN | CollisionsJeu.COUCHE_CAMERA
	murs.collision_mask = 0
	_enfant(murs)
	var boite := func(b: StaticBody3D, taille: Vector3, xf: Transform3D) -> void:
		var cs: CollisionShape3D = CollisionShape3D.new()
		var bx: BoxShape3D = BoxShape3D.new()
		bx.size = taille
		cs.shape = bx
		cs.transform = xf
		b.add_child(cs)
	for sx in [-1.0, 1.0]:
		for aval in [true, false]:
			for e in _gradins_s(sx, aval, true):
				boite.call(corps, e[0], Transform3D(Basis(Vector3.RIGHT, float(e[2])) if (e as Array).size() > 2 else Basis.IDENTITY, e[1] as Vector3))
	for b in _sols(true):
		boite.call(corps, b[0], Transform3D(Basis.IDENTITY, b[1] as Vector3))
	# garde-corps de la fosse de la machinerie
	for gc in _garde_corps_fosse():
		boite.call(corps, Vector3((gc[0] as Vector3).x + 0.08, 1.1, (gc[0] as Vector3).z + 0.08), Transform3D(Basis.IDENTITY, (gc[1] as Vector3) + Vector3(0, 0.55, 0)))
	for rp in _rampes_gal():
		boite.call(corps, rp[0], rp[1])
	# fond de la fosse et radier de la voie, du palier aval au palier amont ; dans le tube, parois et voûte
	var dv: float = -0.5
	while dv < L + 0.5:
		var dv2: float = minf(dv + 12.0, L + 0.5)
		var yv: float = y_voie(dv)
		var yv2: float = y_voie(dv2)
		var av: float = atan2(yv2 - yv, dv2 - dv)
		var lgv: float = Vector2(dv2 - dv, yv2 - yv).length() + 0.3
		var rotv: Basis = Basis(Vector3.RIGHT, av)
		var cv: Vector3 = Vector3(0, (yv + yv2) * 0.5, -(dv + dv2) * 0.5)
		var tube: bool = dv > _salle_aval_fin() - 1.0 and dv2 < _salle_amont_debut() + 1.0
		var tv: float = maxf(_t_evit(dv), _t_evit(dv2))
		var rxv: float = lerpf(R_TUNNEL, R_TUNNEL_EVIT, tv) - 0.15
		var ryv: float = lerpf(R_TUNNEL, R_TUNNEL * 1.2, tv)
		var demi_v: float = rxv if tube else W
		boite.call(corps, Vector3(2.0 * demi_v + 0.6, 0.3, lgv), Transform3D(rotv, cv + rotv * Vector3(0, -0.60, 0)))
		if tube:
			var hm: float = ryv * 1.6 + 0.5
			for f in [[Vector3(0.3, hm, lgv), Vector3(-rxv - 0.15, hm * 0.5 - 0.5, 0)], [Vector3(0.3, hm, lgv), Vector3(rxv + 0.15, hm * 0.5 - 0.5, 0)],
					[Vector3(2.0 * rxv + 0.6, 0.3, lgv), Vector3(0, -0.45 + ryv * 1.62 + 0.15, 0)]]:
				boite.call(murs, f[0], Transform3D(rotv, cv + rotv * (f[1] as Vector3)))
		dv = dv2
	# salles : murs et plafond par tranches de 4 m ; bouts de fosse sous les paliers ; fonds des salles
	for pl in [[-L_PALIER, _salle_aval_fin()], [_salle_amont_debut(), L + L_PALIER]]:
		var d: float = float(pl[0])
		while d < float(pl[1]) - 0.01:
			var d2: float = minf(d + 4.0, float(pl[1]))
			var ym: float = y_voie(clampf((d + d2) * 0.5, 0.0, L))
			for sx2 in [-1.0, 1.0]:
				if not (d >= L and sx2 == signf(sortie_amont) and absf(sortie_amont) > 0.5):
					boite.call(murs, Vector3(0.4, 14.0, d2 - d + 0.02), Transform3D(Basis.IDENTITY, Vector3(sx2 * (hx + 0.2), ym + 3.0, -(d + d2) * 0.5)))
			boite.call(murs, Vector3(2.0 * hx + 0.8, 0.4, d2 - d + 0.02), Transform3D(Basis.IDENTITY, Vector3(0, ym + H_MUR + H_VOUTE + 0.2, -(d + d2) * 0.5)))
			d = d2
	var sg: float = signf(sortie_amont) if absf(sortie_amont) > 0.5 else 0.0
	if sg != 0.0:
		# mur du palier amont, de part et d'autre de la galerie
		var dm: float = L + L_PALIER * 0.5 + 0.25
		var ym2: float = y_voie(L)
		for f2 in [[L, dm - DEMI_GAL], [dm + DEMI_GAL, L + L_PALIER]]:
			boite.call(murs, Vector3(0.4, 14.0, float(f2[1]) - float(f2[0])), Transform3D(Basis.IDENTITY, Vector3(sg * (hx + 0.2), ym2 + 3.0, -(float(f2[0]) + float(f2[1])) * 0.5)))
		boite.call(murs, Vector3(0.4, 6.0, 2.0 * DEMI_GAL), Transform3D(Basis.IDENTITY, Vector3(sg * (hx + 0.2), _y_pal[1] + H_GAL + 3.0, -dm)))
	# bouts de fosse (sous les paliers) et fonds des salles (de part et d'autre des galeries, au-dessus d'elles)
	boite.call(corps, Vector3(2.0 * W + 0.6, _y_pal[0] - y_voie(0.0) + 0.6, 0.3), Transform3D(Basis.IDENTITY, Vector3(0, (_y_pal[0] + y_voie(0.0) - 0.6) * 0.5, 0.35)))
	boite.call(corps, Vector3(2.0 * W + 0.6, _y_pal[1] - y_voie(L) + 0.6, 0.3), Transform3D(Basis.IDENTITY, Vector3(0, (_y_pal[1] + y_voie(L) - 0.6) * 0.5, -(L + 0.35))))
	for bout in [[L_PALIER + 0.2, _y_pal[0], true], [-(L + L_PALIER + 0.2), _y_pal[1], sg == 0.0]]:
		var z: float = bout[0]
		var yf: float = bout[1]
		if bool(bout[2]):
			for sx3 in [-1.0, 1.0]:
				boite.call(murs, Vector3(hx - DEMI_GAL + 0.4, 14.0, 0.4), Transform3D(Basis.IDENTITY, Vector3(sx3 * (hx + DEMI_GAL) * 0.5, yf + 3.0, z)))
			boite.call(murs, Vector3(2.0 * DEMI_GAL, 6.0, 0.4), Transform3D(Basis.IDENTITY, Vector3(0, yf + H_GAL + 3.0, z)))
		else:
			boite.call(murs, Vector3(2.0 * hx + 0.8, 14.0, 0.4), Transform3D(Basis.IDENTITY, Vector3(0, yf + 3.0, z)))
	# galeries : parois et plafond
	for gl in _gal:
		var xg: Transform3D = _xf_galerie(gl)
		var lg: float = gl[2]
		var lb: float = gl[4]
		for f3 in [[Vector3(0.4, H_GAL + 1.0, lg), Vector3(-(DEMI_GAL + 0.2), H_GAL * 0.5, -lg * 0.5)],
				[Vector3(0.4, H_GAL + 1.0, lg), Vector3(DEMI_GAL + 0.2, H_GAL * 0.5, -lg * 0.5)],
				[Vector3(2.0 * DEMI_GAL + 0.8, 0.4, lb), Vector3(0, H_GAL + 0.2, -lb * 0.5)]]:
			boite.call(murs, f3[0], xg * Transform3D(Basis.IDENTITY, f3[1] as Vector3))


# --- souterrain ---------------------------------------------------------------------------

func _dans_galerie(loc: Vector3, gl: Array, marge: float, bout: float = 0.0) -> bool:
	var q: Vector3 = _xf_galerie(gl).affine_inverse() * loc
	return q.z <= marge and q.z >= -(float(gl[4]) + bout) and absf(q.x) < DEMI_GAL + marge \
		and q.y > -0.5 - marge and q.y < H_GAL + 0.2 + marge


## Tube, salles (paliers compris) et galeries.
func souterrain(p: Vector3) -> bool:
	if not pret or not is_inside_tree():
		return false
	var loc: Vector3 = global_transform.affine_inverse() * p
	var d: float = -loc.z
	var L: float = longueur_h()
	if d > -L_PALIER - 0.5 and d < L + L_PALIER + 0.5:
		var dc: float = clampf(d, 0.0, L)
		var salle: bool = d < _salle_aval_fin() + 1.0 or d > _salle_amont_debut() - 1.0
		var demi: float = _hx() + 1.0 if salle else lerpf(R_TUNNEL, R_TUNNEL_EVIT, _t_evit(d)) + 3.0
		var haut: float = H_MUR + H_VOUTE + 1.0 if salle else 8.0
		if absf(loc.x) < demi and loc.y > y_voie(dc) + BAS_SALLE - 1.0 and loc.y < y_voie(dc) + haut:
			return true
	for gl in _gal:
		if _dans_galerie(loc, gl, 0.6):
			return true
	if _machinerie_en_haut():
		# salle des machines (on la voit du palier ; une caméra peut y être posée)
		var et: Array = etendue_machinerie()
		if absf(loc.x) < float(et[0]) + 0.5 and d > float(et[1]) - 0.5 and d < float(et[2]) + 0.5 \
				and loc.y > y_voie(L) - 7.7 and loc.y < y_voie(L) + H_MUR + 1.0:
			return true
	return false


## Corps du skieur : dans les murs et sous les plafonds seulement (dehors, devant une bouche, il garde le relief).
func souterrain_corps(p: Vector3) -> bool:
	if not souterrain(p):
		return false
	var loc: Vector3 = global_transform.affine_inverse() * p
	for gl in _gal:
		if _dans_galerie(loc, gl, 0.0):
			return true
	var d: float = -loc.z
	var L: float = longueur_h()
	if d < -L_PALIER or d > L + L_PALIER:
		return false
	return absf(loc.x) < _hx() + 0.1 or (d > _salle_aval_fin() and d < _salle_amont_debut())


## Caméra sous la roche (relief masqué) : partout sauf dans les derniers mètres des galeries, d'où l'on voit dehors.
func sous_la_roche(p: Vector3) -> bool:
	if not souterrain(p):
		return false
	var loc: Vector3 = global_transform.affine_inverse() * p
	for gl in _gal:
		var q: Vector3 = _xf_galerie(gl).affine_inverse() * loc
		if absf(q.x) < DEMI_GAL + 0.6 and q.z < -(float(gl[4]) - 12.0) and q.z > -(float(gl[2]) + 1.0):
			return false
	return true


# --- quais (appels communs des remontées : jeu, PNJ, bancs) -----------------------------------
# Pas de boucle de câble ici (_zones, _boucle et _cumul restent vides) : ces appels de LigneRemontee y sortaient des
# bornes (banc_station, pub27 : « rien en 60 s »). Repère de la voie : abscisse = distance en plan d le long des rails.

## Point d'attente sur le palier de bout (aval : au pied des escaliers ; amont : en haut), repère de la ligne.
func point_embarquement(aval: bool) -> Vector3:
	var L: float = longueur_h()
	return Vector3(-2.0, _y_pal[0], 3.0) if aval else Vector3(2.0, _y_pal[1], -(L + 3.0))


func s_gare(aval: bool, x: float) -> float:
	return x if aval else longueur_h() - L_GARE_SOUT + x


func longueur_zone(_aval: bool) -> float:
	return L_GARE_SOUT


func _point_cable(s: float) -> Array:
	if not _boucle.is_empty():
		return super._point_cable(s)
	var d: float = clampf(s, 0.0, longueur_h())
	return [Vector3(0.0, y_voie(d), -d), Vector3(0.0, pente_voie(d), -1.0)]


## Où déposer le piéton qui va prendre ce funiculaire : dehors, devant la bouche de la galerie aval (repère monde).
func depose_a_pied() -> Vector3:
	if _gal.is_empty():
		return global_transform * Vector3(0, 0, 10.0)
	var gl: Array = _gal[0]
	return global_transform * ((gl[0] as Vector3) + (gl[1] as Vector3) * (float(gl[2]) + 4.0))
