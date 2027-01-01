class_name Telepherique
extends LigneRemontee
## Téléphérique va-et-vient (Grande Motte, Von Roll 1975 ; fiche et photos du
## reportage remontees-mecaniques.net) : deux cabines, une par voie, chacune
## sur son câble porteur ; un câble tracteur sans fin les relie, l'une monte
## pendant que l'autre descend. Cycle : quai (portes ouvertes), départ,
## pleine vitesse (10 m/s), 5,2 m/s au passage du pylône, arrivée en
## douceur, quai. Le poste de commande de la classe mère s'y applique
## (marche, arrêt, urgence, vitesse).
##
## Les véhicules : _vehicules[i] = [VehiculeRemontee, d] avec d la distance
## horizontale depuis le nez de la gare aval (négative dans la gare aval,
## au-delà de L dans la gare amont).

const D_QUAI: float = 7.0              # du nez de gare au centre de la cabine à quai
## Gare aval déjà bâtie (Grande Motte : bâtiment de la gare du funiculaire) :
## seul un quai est posé dedans.
var gare_aval_existante: bool = false
const T_QUAI: float = 45.0             # attente à quai (embarquement), s
## Le véhicule attend le skieur qui arrive (question d'utilisateur du 15/11/2026 : « les TPH ou le Funival peuvent
## m'attendre ? ») : portes ouvertes, tant qu'il se déplace à moins de R_ATTENTE m d'un quai, jusqu'à T_QUAI_MAX.
const T_QUAI_MAX: float = 150.0
const R_ATTENTE: float = 60.0
var _t_quai_tot: float = 0.0
var _t_attente: float = 0.0            # l'attente tient 3 s après le dernier signe du skieur (demi-tour, pause)
const A_ROUTE: float = 0.6             # accélération / freinage de service (m/s²)
const VOIE_TPH: float = 8.0            # écart des deux voies (photos du pylône)

var _sens: float = 1.0                 # +1 : la cabine 0 monte
var _s: float = 0.0                    # position de la cabine 0 (d)
var _s_cab1: float = NAN                   # position de la cabine 1 (d), intégrée à part (voir _avancer)
var _v: float = 0.0                    # vitesse signée de la cabine 0 (m/s)
var _phase: String = "quai"            # quai, route
var _t_quai: float = 20.0
var _mat_tracteurs: ShaderMaterial = null


func vaetvient() -> bool:
	return true


## Modèle des gares et des pylônes, choisi par les données de la station (réglage « modele_gares ») parmi ceux que
## le moteur sait bâtir : "fornet" (gares Von Roll de 1973, motrice aval), "grande_motte" (gare amont sur le glacier,
## départ accolé à une gare de funiculaire). Sans réglage : formes communes.
func _modele_gares() -> String:
	if deux_etages():
		return ""                       # (sa gare à deux niveaux : GareDeuxEtages, par _gare_tph)
	return String(reglage("modele_gares", ""))


## Cabine à deux niveaux (réglage « cabine » : "deux_etages" ; CabineDeuxEtages, GareDeuxEtages).
func deux_etages() -> bool:
	return String(reglage("cabine", "")) == "deux_etages"


## Voie unique (réglage « voie_unique ») : UNE cabine en va-et-vient sur une seule voie, sans cabine en opposition ; le
## brin de retour du tracteur revient à côté, porté par deux câbles (_brin_retour). Le second véhicule de la ligne
## reste un nœud vide, sans masse ni passagers, jamais « en gare » : le reste du moteur compte deux véhicules.
func voie_unique() -> bool:
	return bool(reglage("voie_unique", false))


## Voie unique : axe de la ligne voisine (x signé, repère de la ligne) au droit d'une gare, quand deux lignes à voie
## unique sont côte à côte et partagent le quai du milieu (réglages « jumelle_aval », « jumelle_amont ») ; 0 sans
## voisine.
func jumelle(aval: bool) -> float:
	return float(reglage("jumelle_aval" if aval else "jumelle_amont", 0.0))


## Voie unique : côté (±1 en x) de la suspente, du brin de retour et de l'escalier des gares — à l'opposé de la ligne
## voisine.
func cote_unique() -> float:
	var j: float = jumelle(true)
	return -signf(j) if j != 0.0 else 1.0


## Téléphérique de l'Aiguille Rouge (livrée « /arcs70 ») : chariot, suspente et caisse de CabineAiguilleRouge.
var _ar70: int = -1


func aiguille_rouge() -> bool:
	if _ar70 < 0:
		_ar70 = 1 if CabineAiguilleRouge.est(String(DonneesStation.table("TEINTES_CABINES").get(String(name), ""))) else 0
	return _ar70 == 1


## Écart des deux porteurs d'une voie (m).
func e_porteurs() -> float:
	return CabineAiguilleRouge.E_PORTEURS if aiguille_rouge() else VehiculeRemontee.E_PORTEURS_TPH


## Rayon d'un porteur (m) : 25 mm (22 au Fornet) ; sur une voie unique, celui du réglage « diametre_porteur ».
func r_porteur() -> float:
	if voie_unique():
		return clampf(float(reglage("diametre_porteur", 50.0)), 20.0, 100.0) / 2000.0
	return 0.022 if _modele_gares() == "fornet" else 0.025


func masse_vehicule() -> float:
	if deux_etages():
		return CabineDeuxEtages.MASSE_VIDE
	# (cabine dont la masse est publiée : celle de sa fiche — CabineMonoporteur.masse_vide)
	var mf: float = CabineMonoporteur.masse_vide(String(DonneesStation.table("TEINTES_CABINES").get(String(name), "")))
	if mf > 0.0:
		return mf
	return 4500.0                       # caisse Swoboda, chariot et suspente


## Un seul porteur par voie (réglage « porteurs » : 1), au lieu des deux des téléphériques de Tignes et Val d'Isère.
func porteur_unique() -> bool:
	return int(reglage("porteurs", 2)) == 1


## Aiguille du Midi avec le chariot du modèle 3D (ChariotMidi, s'il est là ; mêmes conditions que
## VehiculeRemontee._cabine_tph) : le mât de suspente y est vertical, fixé au flanc du chariot, la caisse centrée sous le
## mât et non sous le câble. Les cabines restant au milieu des quais (_x_brin), le porteur, le tracteur et leurs sabots
## passent ChariotMidi.DX_SUSPENTE m en dedans de l'axe des cabines (mât vers l'extérieur de la ligne, comme le bras
## de suspente dessiné) ; 0 sur les autres lignes.
var _dx_porteur: float = NAN


func dx_porteur_tph() -> float:
	if is_nan(_dx_porteur):
		var t: String = String(DonneesStation.table("TEINTES_CABINES").get(String(name), ""))
		var midi: bool = porteur_unique() and places_cabine() > 6 and _modele_gares() != "fornet" \
			and VehiculeRemontee.est_trapeze(t) and ChariotMidi.existe()
		_dx_porteur = ChariotMidi.DX_SUSPENTE if midi else 0.0
	return _dx_porteur


## Axe du porteur (et du tracteur) d'une voie : _x_brin, ou en dedans de dx_porteur_tph.
func _x_porteur(montee: bool) -> float:
	var x: float = _x_brin(montee)
	return x - signf(x) * dx_porteur_tph()


## Voies qui s'écartent d'une gare à l'autre (réglages « voie_aval » et « voie_amont », m entre axes aux nez ; le milieu
## garde « voie ») : ce qu'il faut ajouter à x (celui de _x_brin ou _x_porteur) en d. 0 sans ces réglages, et à voie unique.
var _voie_bouts: Vector2 = Vector2(NAN, NAN)


func dx_voie(d: float, x: float) -> float:
	if is_nan(_voie_bouts.x):
		_voie_bouts = Vector2.ZERO if voie_unique() else Vector2(float(reglage("voie_aval", voie)) - voie, float(reglage("voie_amont", voie)) - voie)
	if _voie_bouts == Vector2.ZERO:
		return 0.0
	return signf(x) * 0.5 * lerpf(_voie_bouts.x, _voie_bouts.y, clampf(d / longueur_h(), 0.0, 1.0))


## Les points d'un câble (x compté depuis `x0` s'ils sont relatifs) menés sur la voie qui s'écarte.
func _ecarter(pts: PackedVector3Array, x0: float) -> PackedVector3Array:
	if dx_voie(0.0, x0) == 0.0 and dx_voie(longueur_h(), x0) == 0.0:
		return pts
	var o: PackedVector3Array = PackedVector3Array()
	for q in pts:
		o.append(q + Vector3(dx_voie(-q.z, x0), 0, 0))
	return o


## Tension horizontale d'une voie (deux porteurs, contrepoids aval) : 1,2 MN donnent une flèche de 4 à 6 %
## de la portée, cabine chargée à mi-portée, comme sur les photos ; ajustée sur le profil en long des montées
## enregistrées (traces GPS barométriques d'avril 2026) : Grande Motte 1,3 MN (4 montées, écart moyen 2,7 m,
## pylône recalé de 28 m vers l'amont sur la cassure de pente), Fornet 1,1 MN (une montée ; 1,0 MN collait
## mieux mais laissait 1,8 m sous l'éperon amont du relief).
func tension_h() -> float:
	return float(reglage("tension_h", 1100000.0))


## Porteurs ancrés aux deux bouts, sans contrepoids (réglage « porteurs_ancres », seulement si une source le dit). La
## tension horizontale n'est alors PAS constante : la cabine creuse le câble, qui ne peut s'allonger que de son
## élasticité — sa tension monte, et la flèche augmente bien moins que sous contrepoids. `tension_h` : tension à vide.
func porteurs_ancres() -> bool:
	return bool(reglage("porteurs_ancres", false))


## Tension horizontale d'une voie ancrée, une charge P (N) à a et b mètres des deux appuis d'une portée (câble de poids
## q N/m, à la tension H0 à vide) : même longueur de câble à l'allongement élastique près,
##   ½·(q²l³/12 + P·q·a·b + P²ab/l)/H² − ½·(q²l³/12)/H0² = l·(H − H0)/(E·A)
## (∫ y'² de la poutre équivalente ; A : section d'acier tirée du poids, E 160 GPa pour un câble clos, ESTIMÉ).
static func tension_ancree(p: float, a: float, b: float, q: float, h0: float) -> float:
	var l: float = a + b
	if p <= 0.0 or l < 1.0 or a <= 0.0 or b <= 0.0:
		return h0
	var ea: float = 1.6e11 * q / 9.81 / 7850.0
	var c0: float = q * q * l * l * l / 12.0
	var c: float = c0 + p * q * a * b + p * p * a * b / l
	var h: float = h0 * sqrt(c / c0)
	for _i in range(12):
		var f: float = 0.5 * c / (h * h) - 0.5 * c0 / (h0 * h0) - l * (h - h0) / ea
		var g: float = -c / (h * h * h) - l / ea
		h -= f / g
	return h


## Places d'une cabine (fiches) : 80 au Fornet, 115 à la Grande Motte.
func places_cabine() -> int:
	return int(reglage("places", 115))


## Passagers des deux cabines, tirés à chaque départ du quai (OccupationRemontees : heure, sens) ; la cabine 0
## monte quand _sens > 0.
var _pax_cab: Array = [0, 0]
var _tour_cab: int = -1
var _pax_prec: Array = [0, 0]         # passagers du voyage précédent : ils sortent à quai


func _tirer_cabines() -> void:
	if _tour_cab < 0:
		_tour_cab = int(OccupationRemontees.heure() * 6.0)
	for i in range(2):
		var montee: bool = (_sens > 0.0) == (i == 0)
		_pax_prec[i] = int(_pax_cab[i])
		_pax_cab[i] = OccupationRemontees.occupants(self, places_cabine(), i, _tour_cab, montee)
	if voie_unique():
		_pax_cab[1] = 0
		_pax_prec[1] = 0


func passagers_cabine(i: int) -> int:
	if _tour_cab < 0:
		_tirer_cabines()
	return int(_pax_cab[clampi(i, 0, 1)])


## Passagers dessinés des deux cabines : à quai, la cabine arrivée se vide pendant la première moitié de
## l'attente, puis se remplit pour le voyage suivant (minuterie : _pax_dessin_t, de LigneRemontee).


func _maj_passagers_cabines(delta: float) -> void:
	_pax_dessin_t += delta
	if _pax_dessin_t < 0.3:
		return
	_pax_dessin_t = 0.0
	# (groupe de joueurs arrivé pendant l'attente, avant que les passagers n'entrent : cabine privatisée)
	if _phase == "quai" and _tour_cab >= 0 and T_QUAI - _t_quai < T_QUAI * 0.48:
		for ic in range(2):
			if int(_pax_cab[ic]) > 0 and OccupationRemontees.groupe_en_gare(self, (_sens > 0.0) == (ic == 0)):
				_pax_cab[ic] = 0
	for i in range(mini(2, _vehicules.size())):
		if not is_instance_valid(_vehicules[i][0]):
			continue
		var v: VehiculeRemontee = _vehicules[i][0]
		if v == null:
			continue
		var n: int = passagers_vus(i)
		v.poser_passagers(n, hash([String(name), i]))
		var cam: Camera3D = get_viewport().get_camera_3d() if is_inside_tree() else null
		if cam != null:
			_degager_autour(v, cam.global_position)


## Passagers dessinés de la cabine i à cet instant : à quai, ceux du voyage fini sortent un à un, puis ceux du suivant
## entrent un à un (retour d'essai PC/PWA du 02/12/2026 : « pas d'apparition ni de disparition d'un coup »).
func passagers_vus(i: int) -> int:
	var n: int = passagers_cabine(i)
	if _phase != "quai":
		return n
	if portes_manu:
		return int(round(n * _porte_anim)) if _t_quai > T_QUAI * 0.5 else n
	var te: float = T_QUAI - _t_quai
	if te < T_QUAI * 0.45:
		return int(round(float(int(_pax_prec[i])) * (1.0 - clampf((te - 2.0) / (T_QUAI * 0.36), 0.0, 1.0))))
	return int(round(float(n) * clampf((te - T_QUAI * 0.48) / (T_QUAI * 0.42), 0.0, 1.0)))


func masse_cabine(i: int) -> float:
	if i == 1 and voie_unique():
		return 0.0                          # (pas de cabine en opposition)
	return masse_vehicule() + OccupationRemontees.PAX_KG * passagers_cabine(i)


## Poids d'une cabine en ligne (N), ses passagers compris.
func poids_cabine(i: int = 0) -> float:
	return masse_cabine(i) * 9.81


## Freinage d'urgence d'un va-et-vient (m/s², chantier « mécanismes réels », étape 8) : le frein donne A_URGENCE aux
## deux cabines vides ; la pesanteur de la cabine qui monte aide le frein, celle de la cabine qui descend s'y oppose
## (pente moyenne de la ligne) ; plus de masse, moins de décélération. Régulé comme celui des boucles, à la borne des
## va-et-vient (a_regulee : au plus A_DECEL_MAX_VV), au moins A_URGENCE / 2.
func a_urgence() -> float:
	var L: float = longueur_h()
	var dh: float = terrain(L) - terrain(0.0)
	var sin_p: float = dh / maxf(sqrt(L * L + dh * dh), 1.0)
	var m0: float = masse_cabine(0)
	var m1: float = masse_cabine(1)
	var mc: float = masse_cable_entraine()
	var m_monte: float = m0 if _sens > 0.0 else m1
	var m_desc: float = m1 if _sens > 0.0 else m0
	var a: float = (A_URGENCE * (2.0 * masse_vehicule() + mc) + (m_monte - m_desc) * 9.81 * sin_p) / maxf(m0 + m1 + mc, 1.0)
	return a_regulee(maxf(a, 0.5 * A_URGENCE), A_DECEL_MAX_VV)


## Chaînette à vide d'une voie (retour d'utilisateur, 11/11/2026 : « physique pas bonne ») : ce sont les
## DEUX porteurs clos qui portent la cabine (Fornet 44 mm, Grande Motte 50 mm ; ~0,0056·d² kg/m chacun),
## pas un câble de 47 mm chargé de véhicules répartis. Le poids de la cabine est une charge ponctuelle
## (_charges_ponctuelles), que le chariot suit comme le câble dessiné.
func _parametres_chainette() -> void:
	var dp: float = float(reglage("diametre_porteur", 50.0))
	# (réglage « masse_porteur » : kg par mètre de voie, pour une ligne à un seul porteur dont la section est connue)
	var w: float = float(reglage("masse_porteur", 2.0 * 0.0056 * dp * dp)) * 9.81
	_a_montee = tension_h() / w
	_a_descente = _a_montee


## Sabot de gare (photos du Fornet : grande poutre-caisson cintrée en porte-à-faux au nez du quai) : les
## porteurs quittent l'horizontale du quai sur un arc de rayon R_SABOT_GARE et rejoignent la pente de la
## ligne au bout du sabot — plus de cassure au nez, où le chariot basculait d'un coup.
const R_SABOT_GARE: float = 24.0


## Bout du sabot cintré de nez, depuis le nez (_sabots_tph : t_bout) : appui des porteurs en ligne.
func bout_sabot_nez(aval: bool) -> float:
	return 2.0 * float(_h_nez[0 if aval else 1]) + 0.3


func _preparer_nez() -> void:
	_h_nez = [0.0, 0.0]
	_leve_nez = [0.0, 0.0]
	_arc_nez = [Vector2.ZERO, Vector2.ZERO]
	var pentes: Array = [_pente_sortie(true), _pente_sortie(false)]
	for k in range(2):
		var s: float = pentes[k]
		if porte_a_faux(k == 0):
			continue                   # (la cabine y entre à la pente du câble, pas de sabot : _y_cable_brut prolonge la pente)
		if self is Funival or _a_sabot(k == 0):
			_h_nez[k] = absf(s) * R_SABOT_GARE * 0.5
		elif s < -0.02:
			# la ligne descend en quittant la gare (gare amont) : le porteur se couche sur un sabot en avant du nez
			_h_nez[k] = minf(-s * R_SABOT_GARE, L_SABOT_BATIE) * 0.5
		elif s > 0.02:
			# la ligne monte en quittant la gare : sabot DANS la gare, entre la cabine à quai et le nez ; le porteur sort du
			# bâtiment droit, dans la pente de sa chaînette (la levée change un peu cette pente : trois passes)
			for _it in range(3):
				var th: float = atan(_pente_sortie(k == 0))
				var r: float = minf(R_SABOT_GARE, minf(LEVEE_SABOT / (1.0 - cos(th)), L_SABOT_BATIE / sin(th)))
				_arc_nez[k] = Vector2(r * sin(th), r)
				_leve_nez[k] = r * (1.0 - cos(th))


## Sabot des gares sans sabot d'origine (gare générique ou bâtie par la station) : longueur horizontale au plus — le chariot
## à quai (± 1,95 m autour de D_QUAI) reste à plat — et levée du porteur au nez au plus : les traverses de la gare de
## Chamonix sont à 10,6 m, le chariot monte à 9,4 m. Avant (0.2.24) : porteur à plat jusqu'au nez puis cassure de toute la
## pente en un point, sans rien dessous (retour d'utilisateur : « des arrondis tout seuls » en sortie de gare). ESTIMÉS.
const L_SABOT_BATIE: float = 5.0
const LEVEE_SABOT: float = 1.0
## Sabot dans la gare, [aval, amont] : (longueur horizontale derrière le nez, rayon) ; nul sans lui.
var _arc_nez: Array = [Vector2.ZERO, Vector2.ZERO]


## Pente du porteur (à vide) au nez, comptée en s'éloignant de la gare.
func _pente_sortie(aval: bool) -> float:
	var L: float = longueur_h()
	if aval:
		return (_y_chainette(0.5, true) - _y_chainette(0.0, true)) / 0.5
	return (_y_chainette(L - 0.5, true) - _y_chainette(L, true)) / 0.5


## Porteur en gare, t m derrière le nez.
func _y_dans_gare(aval: bool, t: float) -> float:
	var y: float = terrain(0.0 if aval else longueur_h()) + H_CABLE_GARE
	var a: Vector2 = _arc_nez[0 if aval else 1]
	var u: float = a.x - maxf(t, 0.0)
	return y if u <= 0.0 else y + a.y - sqrt(maxf(a.y * a.y - u * u, 0.0))


## La gare porte-t-elle un sabot cintré dessiné (_sabots_tph) ? Mêmes choix que _construire_corps.
func _a_sabot(aval: bool) -> bool:
	if gare_aval_existante or _modele_gares() == "fornet":
		return true
	var batie: String = String(reglage("gare_batie", ""))
	return _modele_gares() == "grande_motte" and not (batie == "les_deux" or batie == ("aval" if aval else "amont"))


func regime() -> float:
	return 1.0



func _boucle_standard() -> bool:
	return false

func vitesse_en(_s2: float) -> float:
	return absf(_v)


func _x_quai(aval: bool) -> float:
	if porte_a_faux(aval):
		return 0.0 if aval else longueur_h()
	return -D_QUAI if aval else longueur_h() + D_QUAI


## Gare en porte-à-faux sur le vide (réglage « arrivee_pente » : "amont", "aval" ou "les_deux" ; Aiguille du Midi,
## retour d'utilisateur du 11/12/2026) : le porteur garde jusqu'à son ancrage la pente qu'il a au nez, sans sabot cintré
## ni quai à plat ; la cabine s'arrête au nez, son chariot dans cette pente, et entre en gare au-dessus du vide (quais
## de part et d'autre des baies, rien dessous).
func porte_a_faux(aval: bool) -> bool:
	var ap: String = String(reglage("arrivee_pente", ""))
	return ap == "les_deux" or ap == ("aval" if aval else "amont")


## Gare en porte-à-faux : le porteur entre dans son ancrage à PAF_ANCRAGE m derrière la cabine à quai, le tracteur
## passe sur sa poulie de renvoi à PAF_RENVOI m (ESTIMÉS : le chariot à quai déborde de 1,9 m devant et derrière ;
## au-delà, le porteur monté dans la pente sortait par le toit de la halle).
const PAF_ANCRAGE: float = 4.0
const PAF_RENVOI: float = 3.0


## Gare dont l'édifice porte tout (réglage « quai_bati » : "aval", "amont" ou "les_deux" ; Sancy, 30/12/2026) : quais,
## fosses, garde-corps, sabots et leurs collisions sont des pièces de l'édifice ; le moteur ne pose que les câbles et les
## portillons devant les portes.
func quai_bati(aval: bool) -> bool:
	var q: String = String(reglage("quai_bati", ""))
	return q == "les_deux" or q == ("aval" if aval else "amont")


## Bout d'un câble derrière la cabine à quai (réglages « fond_porteur_aval / _amont », « fond_tracteur_aval / _amont ») :
## [[recul], [recul, hauteur sur le quai(, écart vers l'axe de la ligne)], …], en mètres. Jusqu'au premier recul le câble
## garde la pente du porteur ; ensuite il passe par les points donnés (selle, poulie, ancrage). Vide : bout d'origine.
func _fond(cable: String, aval: bool) -> Array:
	return reglage("fond_%s_%s" % [cable, "aval" if aval else "amont"], []) as Array


## Points du bout d'un câble (repère de la ligne, du nez vers le fond de la gare), le premier sur la pente du porteur.
func _points_fond(cable: String, aval: bool, montee: bool, dy: float) -> PackedVector3Array:
	var out: PackedVector3Array = PackedVector3Array()
	var x0: float = _x_porteur(montee)
	var y0: float = terrain(0.0 if aval else longueur_h())
	for q in _fond(cable, aval):
		var d: float = -float(q[0]) if aval else longueur_h() + float(q[0])
		if (q as Array).size() < 2:
			out.append(Vector3(x0, _y_porteur_gare(d, montee) - dy, -d))
		else:
			out.append(Vector3(x0 - signf(x0) * (float(q[2]) if (q as Array).size() > 2 else 0.0), y0 + float(q[1]), -d))
	return out


## Porteur à vide en d, gares comprises : à plat à hauteur de quai au-delà des nez, ou dans la pente du nez
## (porte-à-faux).
func _y_porteur_gare(d: float, montee: bool) -> float:
	var L: float = longueur_h()
	if d <= 0.0 and not porte_a_faux(true):
		return _y_dans_gare(true, -d)
	if d >= L and not porte_a_faux(false):
		return _y_dans_gare(false, d - L)
	return y_cable(d, montee)


## (gare en porte-à-faux : la cabine s'arrête au nez même, d = 0 ou L, et le rebond du câble élastique l'y fait osciller
## de part et d'autre — elle passait de « gare » à « ligne » d'une image à l'autre : portes ouvertes puis fermées, skieur
## rassis dès qu'il se levait, retour d'essai à l'écran du 13/12/2026 ; sa zone est celle de son point sur le câble,
## sans le rebond ; banc_sortie_tph)
func zone_vehicule(i: int) -> String:
	if i == 1 and voie_unique():
		return "ligne"                      # (véhicule vide : jamais à quai, on n'y monte pas)
	var d: float = _vehicules[i][1]
	var dc: float = _s if i == 0 else _s_cab1
	if is_nan(dc):
		dc = d
	if (dc <= 0.01) if porte_a_faux(true) else (d <= 0.0):
		return "gare_aval"
	if (dc >= longueur_h() - 0.01) if porte_a_faux(false) else (d >= longueur_h()):
		return "gare_amont"
	return "ligne"


func zone(s: float) -> Array:
	return ["ligne", 0.0, 0.0]


## Portes à la main (question d'utilisateur du 15/11/2026 : « le TPH, je peux ouvrir et fermer les portes ? ») : en
## exploitation manuelle, l'agent ouvre et ferme les portes à quai (PORTES du pupitre) et donne le départ (DÉMARRER),
## refusé portes ouvertes ; en auto, le cycle de quai les ouvre et les ferme seul (T_QUAI).
var portes_manu: bool = false
var fermetures_manu: int = 0           # compteur de fermetures demandées (buzzer et bruit des portes)
var _porte_cible: float = 0.0
var _porte_anim: float = 0.0
var _depart_demande: bool = false
const T_PORTES: float = 1.5            # s pour ouvrir ou fermer


## Ouverture des portes à quai (0 fermées, 1 ouvertes).
func ouverture_portes() -> float:
	if _phase != "quai":
		return 0.0
	if portes_manu:
		return _porte_anim
	return clampf(minf(T_QUAI - _t_quai, _t_quai) / T_PORTES, 0.0, 1.0)


func portes_ouvertes() -> bool:
	return ouverture_portes() > 0.5


var _t_pique_attente: int = -1000000


func _attendre_skieur(delta: float) -> bool:
	if _skieur_attendu() or _skieur_marche_quai() or _skieur_dans_porte() or _groupe_incomplet():
		# (une pique quand l'attente commence, pas plus d'une toutes les deux minutes)
		if _t_attente <= 0.0 and Time.get_ticks_msec() - _t_pique_attente > 120000:
			_t_pique_attente = Time.get_ticks_msec()
			_pique_exploitation("ATTENTE")
		_t_attente = 3.0
	else:
		_t_attente = maxf(_t_attente - delta, 0.0)
	return _t_attente > 0.0


## Mode réseau : plusieurs joueurs à R_GROUPE m d'un véhicule à quai (ou dedans), et pas tous à bord — on attend que tout
## le monde monte (demande du 02/12/2026), jusqu'à T_QUAI_MAX comme pour un skieur qui arrive.
const R_GROUPE: float = 20.0


func _groupe_incomplet() -> bool:
	if not RemonteesDomaine.autres_joueurs.is_valid() or not is_inside_tree():
		return false
	var autres: Array = RemonteesDomaine.autres_joueurs.call()
	if autres.is_empty():
		return false
	var l: Array = autres.duplicate()
	var mn: Node = get_tree().current_scene if get_tree().current_scene != null else get_tree().root.get_node_or_null("Main")
	var sk: Node = mn.get("skieur") if mn != null else null
	if sk is Node3D and sk.get("actif"):
		var rd: Node = get_parent()
		var ab: Array = rd.get("a_bord") if rd != null and rd.get("a_bord") != null else []
		l.append([(sk as Node3D).global_position, String(name) if not ab.is_empty() and ab[0] == self else ""])
	var dc: Vector2 = _demi_caisse()
	for e in _vehicules:
		var inv: Transform3D = (e[0] as Node3D).global_transform.affine_inverse()
		var dedans: int = 0
		var pres: int = 0
		for j in l:
			var loc: Vector3 = inv * (j[0] as Vector3)
			var dx: float = maxf(absf(loc.x) - dc.x, 0.0)
			var dz: float = maxf(absf(loc.z) - dc.y, 0.0)
			if absf(loc.y) > 12.0 or Vector2(dx, dz).length() > R_GROUPE:
				continue
			pres += 1
			if dx <= 0.0 and dz <= 0.0:
				dedans += 1
		# (personne dedans : ils passent peut-être seulement, le véhicule n'attend pas pour eux)
		if pres >= 2 and dedans >= 1 and dedans < pres:
			return true
	return false


## Correspondance entre deux téléphériques dont deux gares se touchent (Aiguille du Midi : Chamonix → Plan de
## l'Aiguille → sommet ; retour d'essai du 15/12/2026, « le 2e tronçon part ~1 min après l'arrivée du 1er, ou attend
## que le joueur soit sorti de la cabine ») : portes ouvertes, la ligne attend tant qu'un joueur (le nôtre ou un du
## salon) est à bord d'une cabine de l'autre ligne qui va vers la gare voisine, puis T_CORRESP s après qu'il en est
## sorti (le temps de passer d'une gare à l'autre) ; au plus T_CORRESP_MAX s à quai en tout. Le pilote de la ligne voit
## les joueurs du salon (autres_joueurs) : même départ pour tous.
const T_CORRESP: float = 60.0
const T_CORRESP_MAX: float = 900.0
const R_CORRESP: float = 150.0             # m (à plat) entre deux gares pour qu'elles se répondent
var _corresp: Array = []                   # [[autre ligne, sa gare aval ?, notre gare aval ?], …]
var _corresp_pret: bool = false
var _corresp_jusqua: int = 0                # horloge de jeu (_horloge_s, en ms) jusqu'où l'on attend
var _horloge_s: float = 0.0                  # temps de jeu cumulé (delta), indépendant de la charge machine


func _point_gare(aval: bool) -> Vector3:
	var L: float = longueur_h()
	return to_global(Vector3(0.0, terrain(0.0 if aval else L), 0.0 if aval else -L))


func _chercher_correspondances() -> void:
	_corresp_pret = true
	_corresp = []
	if self is Funival or get_parent() == null:
		return
	for n in get_parent().get_children():
		var l1: Telepherique = n as Telepherique
		if l1 == null or l1 == self or l1 is Funival or not l1.vaetvient():
			continue
		for a1 in [true, false]:
			for a2 in [true, false]:
				var p1: Vector3 = l1._point_gare(a1)
				var p2: Vector3 = _point_gare(a2)
				if Vector2(p1.x - p2.x, p1.z - p2.z).length() < R_CORRESP and absf(p1.y - p2.y) < 60.0:
					_corresp.append([l1, a1, a2])


## Cabine i de cette ligne : va vers sa gare aval (a = true) ou amont, ou y est déjà à quai.
func cabine_vers(i: int, a: bool) -> int:
	if i == 1 and voie_unique():
		return 0
	if zone_vehicule(i) == ("gare_aval" if a else "gare_amont"):
		return 2                               # à quai à cette gare
	if _phase == "quai":
		return 0
	var sg: float = _sens if i == 0 else -_sens
	return 1 if (sg > 0.0) != a else 0         # en route vers elle


func _correspondance_attend() -> bool:
	if not is_inside_tree() or not pret:
		return false
	if not _corresp_pret:
		_chercher_correspondances()
	if _corresp.is_empty():
		return false
	var rd: Node = get_parent()
	var ab: Array = rd.get("a_bord") if rd != null and rd.get("a_bord") != null else []
	var autres: Array = RemonteesDomaine.autres_joueurs.call() if RemonteesDomaine.autres_joueurs.is_valid() else []
	var now: int = int(_horloge_s * 1000.0)
	for c in _corresp:
		var l1: Telepherique = c[0]
		if not is_instance_valid(l1) or not l1.pret or l1._vehicules.size() < 2:
			continue
		var a1: bool = c[1]
		var cabines: Array = []                  # cabines de l1 où un joueur est à bord
		if ab.size() >= 2 and ab[0] == l1:
			cabines.append(int(ab[1]))
		for j in autres:
			if String(j[1]) == String(l1.name):
				var p: Vector3 = j[0]
				var d0: float = (l1._vehicules[0][0] as Node3D).global_position.distance_to(p)
				var d1: float = (l1._vehicules[1][0] as Node3D).global_position.distance_to(p)
				cabines.append(0 if d0 <= d1 else 1)
		for i in cabines:
			var v: int = l1.cabine_vers(int(i), a1)
			# en route vers la gare voisine ; ou arrivée à quai, le joueur encore dedans (attente déjà engagée)
			if v == 1 or (v == 2 and now < _corresp_jusqua):
				_corresp_jusqua = now + int(T_CORRESP * 1000.0)
	if now >= _corresp_jusqua:
		return false
	# (notre joueur déjà monté chez nous et personne d'autre en route : on n'attend plus que le cycle normal)
	if ab.size() >= 2 and ab[0] == self and autres.is_empty() and _corresp_jusqua - now < int(T_CORRESP * 1000.0) - 500:
		_corresp_jusqua = now
		return false
	return true


## Demi-largeur et demi-longueur de la caisse (embrasure des portes).
func _demi_caisse() -> Vector2:
	if deux_etages():
		return Vector2(CabineDeuxEtages.DEMI_LARGEUR - 0.01, CabineDeuxEtages.demi_long(CabineDeuxEtages.T_PL_HAUT))
	return Vector2(1.51, 1.51) if _ronde() else Vector2(_demi_largeur_caisse() - 0.01, 2.80 * CabineMonoporteur.echelle(String(DonneesStation.table("TEINTES_CABINES").get(String(name), ""))).z)


## Demi-largeur hors tout de la caisse (Aiguille du Midi d'après le modèle : 1,31 m ; sinon 1,52 m).
func _demi_largeur_caisse() -> float:
	if deux_etages():
		return CabineDeuxEtages.DEMI_LARGEUR
	return VehiculeRemontee.demi_largeur_tph(String(DonneesStation.table("TEINTES_CABINES").get(String(name), "")))


## Demi-largeur des baies du quai : le jeu de 4 cm entre quai et caisse gardé pour une caisse plus étroite (Aiguille du
## Midi : 1,35 m au lieu de 1,56).
func demi_baie() -> float:
	return TphGrandeMotte.DEMI_BAIE - (VehiculeRemontee.DEMI_LARGEUR_TPH - _demi_largeur_caisse())


## Cabines rondes qui tournent sur elles-mêmes (livrée de la ligne suivie de « /ronde »).
func _ronde() -> bool:
	return VehiculeRemontee.est_ronde(String(DonneesStation.table("TEINTES_CABINES").get(String(name), "")))


## Skieur dans l'embrasure d'une porte, même immobile (retour d'utilisateur du 16/11/2026 : « j'ai essayé de rentrer
## dans le Funival, ça a saccadé et je me suis fait éjecter ») : les portes ne se referment pas sur lui — la paroi
## qui revenait le repoussait dehors.
func _skieur_dans_porte() -> bool:
	if not is_inside_tree():
		return false
	var mn: Node = get_tree().current_scene if get_tree().current_scene != null else get_tree().root.get_node_or_null("Main")
	var sk: Node = mn.get("skieur") if mn != null else null
	if sk == null or not (sk is CharacterBody3D) or not sk.get("actif"):
		return false
	var dc: Vector2 = _demi_caisse()
	for e in _vehicules:
		var loc: Vector3 = (e[0] as Node3D).global_transform.affine_inverse() * (sk as Node3D).global_position
		if absf(loc.z) < dc.y and absf(loc.x) > dc.x - 0.55 and absf(loc.x) < dc.x + 0.75 and loc.y > -10.0 and loc.y < 4.0:
			return true
	return false


## Skieur qui marche sur un quai ou à bord (Funival : quais souterrains, voir son override).
func _skieur_marche_quai() -> bool:
	return false


## Le skieur arrive vers un quai : il se déplace (à pied ou à ski, pas assis sur une autre remontée) à moins de
## R_ATTENTE m (à plat) d'un quai et à moins de 25 m de sa hauteur.
func _skieur_attendu() -> bool:
	if not is_inside_tree():
		return false
	var mn: Node = get_tree().current_scene if get_tree().current_scene != null else get_tree().root.get_node_or_null("Main")
	var sk: Node = mn.get("skieur") if mn != null else null
	if sk == null or not (sk is CharacterBody3D) or not sk.get("actif") or sk.get("embarque"):
		return false
	var cb: CharacterBody3D = sk
	if Vector2(cb.velocity.x, cb.velocity.z).length() < 0.3:
		return false
	var loc: Vector3 = global_transform.affine_inverse() * cb.global_position
	var L: float = longueur_h()
	for aval in [true, false]:
		var x: float = _x_quai(aval)
		if Vector2(loc.x, -loc.z - x).length() < R_ATTENTE and absf(loc.y - terrain(clampf(x, 0.0, L))) < 25.0:
			return true
	return false


## Passage auto ↔ manuel (ExploitationRemontee) : les portes reprennent là où elles en sont.
func regler_portes_manu(oui: bool) -> void:
	if oui == portes_manu:
		return
	var o: float = ouverture_portes()
	portes_manu = oui
	_depart_demande = false
	if oui:
		_porte_anim = o
		_porte_cible = 1.0 if o > 0.5 else 0.0
	elif _phase == "quai":
		# (portes ouvertes : le cycle reprend portes ouvertes ; fermées : un nouveau cycle de quai)
		_t_quai = T_QUAI - T_PORTES * o if o > 0.0 else T_QUAI


## PORTES du pupitre (à quai seulement). Renvoie un refus, "" si fait.
func cycler_portes(ouvrir: bool) -> String:
	if _phase != "quai":
		return "Portes : seulement à quai" if ExploitationRemontee.lang_pc != "en" else "Doors: at the platform only"
	if not portes_manu:
		regler_portes_manu(true)
	_porte_cible = 1.0 if ouvrir else 0.0
	if not ouvrir:
		fermetures_manu += 1
	return ""


## DÉMARRER à quai en manuel : départ portes fermées seulement.
func depart_quai() -> String:
	if not portes_manu or _phase != "quai":
		return ""
	if _porte_cible > 0.0 or _porte_anim > 0.0:
		return "Portes ouvertes" if ExploitationRemontee.lang_pc != "en" else "Doors open"
	_depart_demande = true
	return ""


## Cabine i arrivée à quai, portes ouvertes : [gare aval ?] ou [].
func arrivee_cabine(i: int) -> Array:
	# (portes ouvertes : le Funival les ouvre 3 s après l'arrêt, après ses compresseurs)
	if _phase != "quai" or ouverture_portes() < 0.9:
		return []
	var zn: String = zone_vehicule(i)
	if zn == "ligne":
		return []
	return [zn == "gare_aval"]


func demi_interieur() -> Vector2:
	return Vector2(1.45, 1.20) if _ronde() else Vector2(1.45, 2.70)


func construire() -> void:
	_portillons_tph.clear()              # (nœuds de la construction précédente, libérés avec elle)
	_lest.clear()
	_poulies.clear()
	_terrassements.clear()
	_mat_porteurs = null
	_mat_retour = null
	pret = false
	_t_tranche = Time.get_ticks_usec()
	set_process(false)
	for c in get_children():
		c.queue_free()
	_vehicules.clear()
	_corps.clear()
	_pyl.clear()
	# Grande Motte : 9 m (photos d'utilisateur du 11/11/2026 : tête du pylône ~9,7 m de large, arrêtée sous les
	# porteurs extérieurs ; fût de ~9,5 m au pied, entre les deux passages de cabine) ; Fornet : 8 m
	voie = 0.0 if voie_unique() else float(reglage("voie_porteurs", VOIE_TPH))
	espacement = longueur_h() * 4.0
	H_CABLE_GARE = VehiculeRemontee.hauteur_cable_gare(famille)
	if places_cabine() <= 6:
		H_CABLE_GARE = VehiculeRemontee.H_CABLE_NACELLE     # (nacelle de service : courte suspente, quai au plancher)
	elif deux_etages():
		H_CABLE_GARE = CabineDeuxEtages.h_cable_gare()      # (quai bas au plancher bas)
	elif aiguille_rouge():
		H_CABLE_GARE += CabineAiguilleRouge.H_SUSP - VehiculeRemontee.H_SUSP_TPH
	elif porteur_unique():                                  # (suspente propre à la forme de la cabine)
		H_CABLE_GARE += CabineMonoporteur.h_susp(String(DonneesStation.table("TEINTES_CABINES").get(String(name), ""))) - VehiculeRemontee.H_SUSP_TPH
	contenu_prepare = false
	_noyau_fil = false
	xf_monde = global_transform if is_inside_tree() else transform
	if construction_en_fond and progressif and _fil_possible():
		# comme les autres lignes : contenu construit sur un autre fil, hors
		# de la scène, puis rattaché par paquets (LigneRemontee._fil_fini)
		_chantier = Node3D.new()
		FilPrincipal.brancher()
		_tache = WorkerThreadPool.add_task(_construire_fil, false, "ligne " + String(name))
		return
	await _construire_corps()
	await _finir_construction()


func _construire_corps() -> void:
	await _calculer_tetes()
	_preparer_nez()
	var batie: String = String(reglage("gare_batie", ""))
	for aval in [true, false]:
		if gare_aval_existante:
			await _gares_grande_motte(aval)
		elif _modele_gares() == "grande_motte" and not (batie == "les_deux" or batie == ("aval" if aval else "amont")):
			# téléphériques des stations déduites : les gares de la Grande Motte (retour d'utilisateur du 11/12/2026,
			# « gares de la Grande Motte pour tous ») ; en bas, la tête d'acier devant un bâtiment de bardage gris
			await _gares_grande_motte(aval)
			if aval:
				_batiment_aval_gm()
		elif _modele_gares() == "fornet":
			await _gare_fornet(aval)
		else:
			_gare_tph(aval)
		await _pause("téléphérique : gare")
		_fronton_tph(aval)
		await _pause("téléphérique : logos de la gare")
	await _poser_pylones_treillis()
	await _cables_tph()
	await _pause("téléphérique : câbles")
	for k in range(2):
		var v: VehiculeRemontee = VehiculeRemontee.new()
		# (construite ici, par étapes : à l'entrée dans l'arbre, elle l'était déjà une première fois)
		v.construit_par_la_ligne = true
		v.famille = famille
		v.numero = k + 1
		if k == 1 and voie_unique():
			# voie unique : pas de cabine en opposition — un nœud vide tient sa place dans les tableaux
			v.name = "SansCabine"
			_enfant(v)
			_vehicules.append([v, 0.0])
			continue
		v.deux_etages = deux_etages()
		if _modele_gares() == "fornet":
			v.style_tph = "fornet"
		# (livrée et forme propres à la ligne, données par la station ; sans modèle de gares, pas d'inscription)
		v.teinte = String(DonneesStation.table("TEINTES_CABINES").get(String(name), ""))
		# inscription de la Grande Motte (et « VAL D'ISÈRE » du Fornet) : sur ces deux lignes seulement ; les autres
		# téléphériques, qui empruntent les gares de la Grande Motte, n'ont pas d'inscription connue (retour d'essai du
		# 16/12/2026 : le slogan de Tignes s'affichait à Zermatt) — rien plutôt qu'une inscription inventée
		v.inscription_tph = _modele_gares() == "fornet" or (_modele_gares() == "grande_motte" and String(name).contains("grande_motte"))
		v.midi_altitudes = LivreeMidi.altitudes(self, v.teinte)
		if places_cabine() > 6 and not VehiculeRemontee.Logos.a_part(String(name)):
			v.logos = VehiculeRemontee.Logos.liste("cabine", String(name), quartier)
			if v.teinte == "":
				v.teinte = VehiculeRemontee.Logos.caisse(String(name))
			v.inscription_tph = v.inscription_tph and v.logos.is_empty()
		v.porteur_unique = porteur_unique()
		v.mono_altitudes = CabineMonoporteur.altitudes_peintes(v.teinte, altitude_aval)
		v.nacelle_service = places_cabine() <= 6
		v.style_chariot = String(reglage("chariot", ""))
		v.cote_tph = cote_unique() if voie_unique() else signf(_x_brin(k == 0))   # fût de la suspente vers l'extérieur de la ligne
		_enfant(v)
		await v.construire_par_tranches(_pause.bind("téléphérique : cabine"))
		_vehicules.append([v, 0.0])
		await _pause("téléphérique : cabine")
	_s = _x_quai(true)
	_poser_lest()
	_poser_tracteur()
	_maj_positions()
	_portillons_quai()
	for i2 in range(2):
		_maj_portillons_tph(i2)
	if avec_collisions:
		_collisions_tph()
		await _pause("téléphérique : collisions")
		for i in range(1 if voie_unique() else 2):
			_corps_vehicule(i)


## Logos de la vraie gare sur son mur, au-dessus du quai (LogosRemontees : redessinés). La gare bâtie par la station, elle,
## n'a pas de mur ici : rien.
func _fronton_tph(aval: bool) -> void:
	var g: Node3D = (_chantier if _chantier != null else self as Node).get_node_or_null("GareAval" if aval else "GareAmont") as Node3D
	if g != null and places_cabine() > 6 and String(reglage("gare_batie", "")) not in ["les_deux", "aval" if aval else "amont"]:
		# (relevé du secteur, « gare_cote » ou « gare_face » d'un carénage : ici, le mur)
		var l: Array = VehiculeRemontee.Logos.en_fronton(VehiculeRemontee.Logos.liste("gare", String(name), quartier, station))
		VehiculeRemontee.Logos.habiller_fronton(g, l, Vector3(0, 0, -1.0 if aval else 1.0), 2.6)


func _finir_construction() -> void:
	pret = true
	_degager_foret()
	# construite cachée derrière sa version cuite (PWA) : ses corps de cabine, posés sans couche, reprennent la leur —
	# sans cela le plancher des cabines n'arrêtait rien et l'on tombait en sortant (retour d'utilisateur du 19/11/2026)
	if construction_cachee:
		construction_cachee = false
		visible = true
		for c in _corps:
			if c != null:
				(c[0] as StaticBody3D).collision_layer = CollisionsJeu.COUCHE_VEHICULE if collisions_actives else 0
	roule = true
	set_process(true)
	construite.emit()


## Positions : cabine 0 sur la voie de montée à _s, cabine 1 en face.
func _maj_positions() -> void:
	var a: float = _x_quai(true)
	var b: float = _x_quai(false)
	# (cabine 1 recalée si on a déplacé la cabine 0 d'un bloc : sonde, chargement)
	var s1_att: float = _s_cab1_attendu(a, b)
	if is_nan(_s_cab1) or absf(_s_cab1 - s1_att) > 5.0:
		_s_cab1 = s1_att
	_vehicules[0][1] = _decaler(_s, _u[0])
	_vehicules[1][1] = _decaler(_s_cab1, -_u[1])
	_charges_ponctuelles()
	for i in range(2):
		_placer(i)
	_maj_lest()
	_maj_tracteur()


## Position de la cabine 1 qui répond à celle de la cabine 0 (même longueur de câble de part et d'autre) : la même
## part du chemin du chariot (_en_face) ; le Funival la prend le long des rails (sa voie ne monte pas pareil des deux
## côtés).
func _s_cab1_attendu(a: float, b: float) -> float:
	return _en_face(_s)


## (avancé ici, jamais par _etape_gdscript : la mise au repos ne cache pas ses véhicules — LigneRemontee)
func _etape_gdscript_cache_loin() -> bool:
	return false


func _process_corps(delta: float) -> void:
	if not pret:
		return
	_horloge_s += delta
	if not _caches_loin.is_empty():
		remontrer_caches_loin()
		_caches_loin.clear()
	delta = _tic_lod(delta)
	if delta < 0.0:
		return
	_dt = delta
	_maj_vent()
	_maj_passagers_cabines(delta)
	if _exploit != null:
		_exploit.avancer(delta)
	var a: float = _x_quai(true)
	var b: float = _x_quai(false)
	var but: float = b if _sens > 0.0 else a
	if _phase == "quai":
		_v = 0.0
		vitesse_reelle = 0.0
		if portes_manu:
			_porte_anim = move_toward(_porte_anim, _porte_cible, delta / T_PORTES)
			if _depart_demande and etat == "marche" and _porte_anim <= 0.0 and not depart_refuse():
				_depart_demande = false
				_phase = "route"
		elif etat == "marche" and not depart_refuse():
			_t_quai_tot += delta
			# (portes encore ouvertes et skieur qui arrive : on l'attend ; correspondance d'un tronçon à l'autre : on
			# attend le joueur qui arrive par l'autre ligne — _correspondance_attend)
			var corresp: bool = _t_quai - delta < 2.0 and _t_quai_tot < T_CORRESP_MAX and _correspondance_attend()
			if not corresp and not (_t_quai - delta < 2.0 and _t_quai_tot < T_QUAI_MAX and _attendre_skieur(delta)):
				_t_quai -= delta
			if _t_quai <= 0.0:
				_phase = "route"
				_t_quai_tot = 0.0
	else:
		# vitesse permise : consigne, profil relevé au GPS (position de la cabine qui monte), freinage
		# jusqu'au quai puis entrée en gare au pas
		var pr: Dictionary = _profil()
		var v_max: float = minf(vitesse * CRANS[cran] * cap_exploitation(), _v_profil(_vehicules[0 if _sens > 0.0 else 1][1], pr))
		var reste: float = absf(but - _s)
		var a_f: float = float(pr["a_frein"])
		v_max = minf(v_max, sqrt(pow(float(pr["v_pas"]), 2.0) + 2.0 * a_f * maxf(reste - float(pr["d_pas"]), 0.0)))
		v_max = minf(v_max, maxf(sqrt(2.0 * 0.3 * maxf(reste - 0.05, 0.0)), 0.08))
		if pr.has("v_pylone"):
			v_max = minf(v_max, _v_pylones(pr, a_f))
		if _exploit != null and etat == "marche":
			v_max = _exploit.phys.entree_tph(v_max, reste)
		if etat != "marche":
			v_max = 0.0
		var a_frein: float = a_urgence() if etat == "urgence" else maxf(a_f, A_ROUTE)
		var va: float = absf(_v)
		va = move_toward(va, v_max, (float(pr["a_dem"]) if v_max > va else a_frein) * delta)
		_v = va * _sens
		_avancer(_v * delta)
		if (_sens > 0.0 and _s >= but) or (_sens < 0.0 and _s <= but):
			_s = but
			_s_cab1 = a + b - but
			_v = 0.0
			_phase = "quai"
			_t_quai = T_QUAI
			_t_quai_tot = 0.0
			_porte_anim = 0.0
			_porte_cible = 0.0
			_depart_demande = false
			_sens = -_sens
			# (nouveau voyage : les cabines se vident et se remplissent pour le sens qu'elles vont prendre)
			_tour_cab = maxi(_tour_cab, 0) + 1
			_tirer_cabines()
		if etat == "arret_normal" and va <= 0.0:
			etat = "arret"
	vitesse_reelle = absf(_v)
	if _v != 0.0 and details_visibles:
		for pyt in _pyl_treillis:
			(pyt as PyloneTreillis).tourner_galets(_v * delta)
		# roues de renvoi : le brin de la cabine 0 (côté _x_brin(true)) entre en gare amont quand _v > 0
		for rw in _roues_renvoi:
			var v_in: float = _v if signf(float(rw[2])) == signf(_x_brin(true)) else -_v
			(rw[0] as Node3D).rotate_object_local(Vector3.UP, float(rw[1]) * v_in * delta / TphGrandeMotte.R_ROUE_RENVOI)
	_rebond(delta)
	_maj_positions()
	if _v != 0.0:
		sens_tracteur = signf(_v)
	_caler_cavaliers()
	_tourner_cavaliers(delta)
	if _mat_cable != null:
		# (reboucle sur le pas de CE câble : sur 0,45 m, celui du 52 mm, les torons sautaient à chaque tour)
		_phase_cable = fposmod(_phase_cable + _v * delta, float(_mat_cable.get_shader_parameter("strand_pitch")))
		_mat_cable.set_shader_parameter("cable_phase", _phase_cable)
	if _mat_retour != null:
		_phase_retour = fposmod(_phase_retour - _v * delta, float(_mat_retour.get_shader_parameter("strand_pitch")))
		_mat_retour.set_shader_parameter("cable_phase", _phase_retour)
	_dt = 0.0


## Mode réseau (ReseauClient) : état complet du va-et-vient, publié par le pilote de la ligne (l'hôte par défaut)
## et pris tel quel par les autres joueurs — position et vitesse de la cabine 0, sens, phase (quai / route), temps
## de quai restant, portes. [s, v, sens, route ?, t_quai, portes (animation), portes (cible), portes manuelles ?]
func etat_reseau() -> Array:
	return [snappedf(_s, 0.001), snappedf(_v, 0.001), _sens, 1.0 if _phase == "route" else 0.0,
		snappedf(clampf(_t_quai, -999.0, 9999.0), 0.01), snappedf(_porte_anim, 0.01), snappedf(_porte_cible, 0.01),
		1.0 if portes_manu else 0.0]


## État reçu (âge : temps commun écoulé depuis sa publication). Grand écart (autre phase, autre sens, plus de 3 m) :
## posé d'un coup ; sinon rattrapé de moitié à chaque message (les deux jeux avancent pareil entre deux).
func appliquer_reseau(x: Array, age: float) -> void:
	if x.size() < 8:
		return
	var ph: String = "route" if float(x[3]) > 0.5 else "quai"
	var sens: float = 1.0 if float(x[2]) >= 0.0 else -1.0
	var v: float = float(x[1])
	var s_h: float = float(x[0]) + (v * clampf(age, 0.0, 0.5) if ph == "route" else 0.0)
	if ph != _phase or sens != _sens or absf(s_h - _s) > 3.0:
		_phase = ph
		_sens = sens
		_s = s_h
		_v = v
		_t_quai_tot = 0.0
		_s_cab1 = NAN           # (recalée sur la cabine 0 au prochain placement)
		if _entrainement != null:
			_entrainement.reposer()
		_v_prec = v
	else:
		_s += (s_h - _s) * 0.5
		# (la vitesse aussi : parti une demi-seconde après, le véhicule gardait chez l'autre joueur le même retard de vitesse
		# pendant toute la mise en vitesse, 1,1 m/s et près de 1 m au Funival ; banc à deux joueurs du 01/01/2027)
		if ph == "route":
			var a_ici: Variant = get("_a")      # (Funival : l'accélération du moment, le long de sa marche)
			var dv: float = (v + (float(a_ici) * _sens if a_ici is float else 0.0) * clampf(age, 0.0, 0.5) - _v) * 0.5
			_v += dv
			_v_prec += dv                       # (une correction, pas un à-coup du câble)
		if not (self is Funival):
			_s_cab1 = _en_face(_s)
	_t_quai = float(x[4]) - (age if ph == "quai" else 0.0)
	portes_manu = float(x[7]) > 0.5
	_porte_anim = clampf(float(x[5]), 0.0, 1.0)
	_porte_cible = clampf(float(x[6]), 0.0, 1.0)


## Élasticité du câble tracteur : chaque cabine est une masse au bout d'un ressort k = EA / L, L la longueur de
## tracteur jusqu'à la poulie motrice. Aux freinages et à l'arrêt d'urgence elle continue un peu, revient, et
## oscille quelques secondes (Grande Motte : T ≈ 3,6 s, ~0,5 m à 1,5 m/s² ; Fornet : ~2,6 s, ~0,25 m).
## Le calcul est celui du cœur de Cimes (CimesEntrainement), le même pour tous les appareils tirés par un câble :
## intégration exacte, indépendante de la cadence d'affichage. Écart de rendu le long de la voie, borné à 1,5 m.
const EA_TRACTEUR: float = 1.5e8        # N (tracteur à torons, deux brins) — ESTIMÉ (réglage de ligne « ea_tracteur »)
const ZETA_TRACTEUR: float = 0.08       # ESTIMÉ (réglage de ligne « zeta_tracteur »)
const M_CABLE_ENTRAINE: float = 6000.0  # kg : part du câble entraînée avec la cabine
var _u: PackedFloat32Array = PackedFloat32Array([0.0, 0.0])
var _v_prec: float = 0.0
var _entrainement: RefCounted = null
var _entrainement_refuse: bool = false
## Plus grands écarts élastiques vus (m), en route et à quai : lus par les bancs.
var ecart_max_route: float = 0.0
var ecart_max_quai: float = 0.0
## Rebond à quai (m) : plus grand dépassement de l'autre côté de la position de repos, après l'arrêt (l'écart du
## véhicule à l'arrivée change de signe) ; lu par les bancs.
var rebond_max_quai: float = 0.0
var _signe_quai: PackedFloat32Array = PackedFloat32Array([0.0, 0.0])


func _motrice_amont() -> bool:
	return bool(reglage("motrice_amont", true))      # (Fornet : motrice et tensions à l'aval)


## Réglages du câble, par appareil : rigidité du tracteur (N), amortissement réduit, rigidité du câble de retour
## (N ; 0 = aucun), part du câble entraînée avec le véhicule (kg).
func ea_tracteur() -> float:
	return float(reglage("ea_tracteur", EA_TRACTEUR))


func zeta_tracteur() -> float:
	return float(reglage("zeta_tracteur", ZETA_TRACTEUR))


func ea_retour() -> float:
	return 0.0


func masse_cable_entraine() -> float:
	return M_CABLE_ENTRAINE


## Longueur de tracteur (m) entre la poulie motrice et le véhicule `i`.
func _longueur_brin(i: int) -> float:
	var d: float = _s if i == 0 else _s_cab1
	return maxf((longueur_h() - d) if _motrice_amont() else d, 50.0) + 200.0   # (+ boucle en gare)


## Longueur du câble de retour (m) qui tient le véhicule `i` de l'autre côté ; sans objet sans câble de retour.
func _longueur_retour(_i: int) -> float:
	return 1.0


## Faux pour un appareil dont l'observation montre un câble sans élasticité sensible (voir Funival).
func cable_elastique() -> bool:
	return true


func _rebond(delta: float) -> void:
	if delta <= 0.0 or _entrainement_refuse or not cable_elastique():
		return
	if _entrainement == null:
		# (module du cœur s'il est là, sinon le même calcul en GDScript : page web, moteur sans bibliothèque)
		_entrainement = EntrainementCable.creer()
		if not _entrainement.regler(ea_tracteur(), zeta_tracteur(), ea_retour(), 2):
			push_error("[%s] réglage du câble élastique refusé : câble tenu pour rigide" % name)
			_entrainement = null
			_entrainement_refuse = true
			return
	var a_s: float = (_v - _v_prec) / delta    # accélération du tracteur, dans le sens de _s
	_v_prec = _v
	for i in range(2):
		# cabine 1 : son abscisse décroît quand _s croît
		var u: float = _entrainement.avancer(i, masse_cabine(i) + masse_cable_entraine(), _longueur_brin(i),
			_longueur_retour(i), a_s if i == 0 else -a_s, delta)
		_u[i] = clampf(u, -1.5, 1.5)
		if _phase == "quai":
			ecart_max_quai = maxf(ecart_max_quai, absf(u))
			if _signe_quai[i] == 0.0:
				_signe_quai[i] = signf(u) if absf(u) > 1e-4 else 1.0
			rebond_max_quai = maxf(rebond_max_quai, -_signe_quai[i] * u)
		else:
			_signe_quai[i] = 0.0
			ecart_max_route = maxf(ecart_max_route, absf(u))


## Abscisse (d) d'un véhicule décalé de `u` m le long de sa voie depuis `d`.
func _decaler(d: float, u: float) -> float:
	return d + u


## Le câble tracteur avance de `ds` (m, le long du câble) : chaque cabine avance d'autant SUR SA VOIE, soit
## ds·cos θ en horizontale, θ pente du chemin du chariot sous elle (retour d'utilisateur du 12/11/2026 : « tu ne
## respectes pas le balancement de la cabine au passage du pylône » — l'abscisse horizontale avançait à vitesse
## constante, la vitesse le long du câble sautait au pylône sans pousser le pendule : 0° relevé au passage ; à
## vitesse de câble constante, la cassure de pente de 20° de la Grande Motte rend 1 m/s de vitesse horizontale au
## chariot sur la longueur du sabot, ~7° de balancement attendus).
## La cabine d'en face est sur la MÊME boucle de tracteur : elle est placée à la même fraction de longueur de câble
## de sa gare d'arrivée (retour d'utilisateur du 18/11/2026 : « quand les cabines s'arrêtent en gare, juste après
## l'arrêt elles se remettent à la bonne place » — chacune intégrait ds·cos θ sur sa voie, de profil différent ;
## à l'arrivée de la cabine montante, l'autre avait dépassé son quai de 3,45 m à la Grande Motte et y était
## ramenée d'un bloc).
func _avancer(ds: float) -> void:
	_s += ds * _cos_voie(_s, true)
	if self is Funival:
		# (Funival : les deux rames sur le même profil de voie, chacune suit sa pente)
		_s_cab1 -= ds * _cos_voie(_s_cab1, false)
	else:
		_s_cab1 = _en_face(_s)


## Abscisse de la cabine 1 quand la cabine 0 est en `s0` : même part du câble parcourue depuis le quai aval.
func _en_face(s0: float) -> float:
	_preparer_arcs()
	var b: float = _x_quai(false)
	var l0: float = _arc_de(b, 0)
	var l1: float = _arc_de(b, 1)
	return _d_de_arc(l1 * (1.0 - _arc_de(s0, 0) / maxf(l0, 1.0)), 1)


## Longueur du chemin du chariot depuis le quai aval, par voie, tous les mètres (câble à vide).
var _arcs: Array = []
func _preparer_arcs() -> void:
	if not _arcs.is_empty():
		return
	var a: float = _x_quai(true)
	var b: float = _x_quai(false)
	var n: int = int(ceil(b - a)) + 1
	for k in range(2):
		var t: PackedFloat32Array = PackedFloat32Array()
		t.resize(n)
		var acc: float = 0.0
		var y0: float = _y_voie_vide(a, k == 0)
		t[0] = 0.0
		for j in range(1, n):
			# (pas uniforme d'un mètre, au-delà du quai amont au besoin : la lecture interpole par mètre)
			var y1: float = _y_voie_vide(a + j, k == 0)
			acc += sqrt(1.0 + pow(y1 - y0, 2.0))
			y0 = y1
			t[j] = acc
		_arcs.append(t)


func _y_voie_vide(d: float, montee: bool) -> float:
	return _y_porteur_gare(d, montee)


func _arc_de(d: float, k: int) -> float:
	var t: PackedFloat32Array = _arcs[k]
	var x: float = clampf(d - _x_quai(true), 0.0, float(t.size() - 1))
	var j: int = mini(int(x), t.size() - 2)
	return lerpf(t[j], t[j + 1], x - j)


func _d_de_arc(arc: float, k: int) -> float:
	var t: PackedFloat32Array = _arcs[k]
	var j: int = clampi(t.bsearch(arc) - 1, 0, t.size() - 2)
	var u: float = clampf((arc - t[j]) / maxf(t[j + 1] - t[j], 1e-4), 0.0, 1.0)
	return minf(_x_quai(true) + j + u, _x_quai(false))


func _cos_voie(d: float, montee: bool) -> float:
	var p: float = (_y_chariot(d + 0.5, montee) - _y_chariot(d - 0.5, montee))
	return 1.0 / sqrt(1.0 + p * p)


## Marche relevée au GPS (traces du 26 au 28/04/2026, 4 montées à la Grande Motte, 1 au Fornet ; retour
## d'utilisateur du 11/11/2026 : « courbe de vitesse de la trace GPS pas respectée »), puis relevée à la demande
## (« roule à 10 m/s les deux et accélère un peu le mouvement à l'entrée en gare ») : 10 m/s de bout en bout,
## sans ralenti au pylône ; démarrage et freinage plus francs que ceux relevés (0,45 / 0,31 m/s² à la Grande
## Motte, 0,30 / 0,23 au Fornet), et seulement les derniers mètres au pas. Vitesse (m/s) selon la fraction de
## la ligne parcourue par la cabine qui monte.
const PROFIL_DEFAUT: Dictionary = {"pts": [[0.0, 10.0], [1.0, 10.0]], "a_dem": A_ROUTE, "a_frein": A_ROUTE, "v_pas": 0.6, "d_pas": 15.0}


## Grande Motte : la courbe de la montre (7 m/s jusqu'à 23 %, plein régime jusqu'à 72 %, 6,4 m/s ensuite par le
## pylône et l'approche), plein régime porté à 10 m/s et le reste au prorata, arrivée en gare à 1 m/s (demande
## d'utilisateur du 12/11/2026)
## Retour d'utilisateur du 16/11/2026 : « après le départ tu vas à 7,4 m/s jusqu'au pylône, mais ça accélère
## immédiatement vers 10 m/s dès que la cabine descendante a quitté le pylône ; et la cabine montante passe le
## pylône à 6,7 et pas 7,4 » → le ralenti suit la position RÉELLE des cabines sur le sabot du pylône
## (`v_pylone`, mêmes 7,4 m/s aux deux passages), plus un pourcentage figé de la ligne ; la cabine montante,
## le pylône passé, garde ce pas jusqu'à l'approche (la montre ne montre pas de reprise).
## (au pas sur 6 et 4 m seulement : 20 m à 1 m/s faisaient 20 s d'approche, « c'est trop long », retour
## d'utilisateur du 18/11/2026)
## Les valeurs par appareil sont dans sa fiche (réglage « marche »), complétées par PROFIL_DEFAUT.
var _profil_fiche: Dictionary = {}


func _profil() -> Dictionary:
	if _profil_fiche.is_empty():
		_profil_fiche = PROFIL_DEFAUT.duplicate(true)
		var m: Variant = reglage("marche", {})
		if m is Dictionary:
			_profil_fiche.merge(m as Dictionary, true)
	return _profil_fiche


## Marge de part et d'autre d'un sabot de pylône : la cabine (chariot et suspente) doit l'avoir quitté tout
## entière avant que la vitesse reprenne.
const MARGE_SABOT: float = 6.0


## Sabots des pylônes : [début, fin] en abscisse horizontale (portées impaires des appuis).
func _zones_sabots() -> Array:
	var z: Array = []
	for ip in range(1, _n_appuis - 1, 2):
		if portee_sur_sabot(ip):
			z.append([_appuis[ip] - MARGE_SABOT, _appuis[ip + 1] + MARGE_SABOT])
	return z


## Vitesse permise par les pylônes : `v_pylone` tant qu'une des deux cabines est sur un sabot, freinage
## (a_f) pour y arriver à ce pas, reprise dès que la cabine l'a quitté ; avec `garde_apres_pylone`, la cabine
## montante garde ce pas une fois le dernier pylône passé.
func _v_pylones(pr: Dictionary, a_f: float) -> float:
	var vp: float = float(pr["v_pylone"])
	var v: float = INF
	var zones: Array = _zones_sabots()
	if zones.is_empty():
		return v
	for i in range(2):
		var d: float = _s if i == 0 else _s_cab1
		# sens de marche de la cabine i : la 0 avance avec _sens, la 1 à l'opposé
		var sg: float = _sens if i == 0 else -_sens
		for zn in zones:
			var za: float = float(zn[0])
			var zb: float = float(zn[1])
			if d >= za and d <= zb:
				v = minf(v, vp)
			else:
				var reste: float = (za - d) if sg > 0.0 else (d - zb)
				if reste > 0.0:
					v = minf(v, sqrt(vp * vp + 2.0 * a_f * reste))
					# déjà au pas du pylône et trop près pour que la reprise vaille la peine (accélérer, rouler
					# T_REPRISE_MIN au plein, refreiner) : on le garde — au départ de la Grande Motte, la cabine
					# descendante est à moins de 300 m du pylône, on roule à 7,4 jusqu'à ce qu'elle l'ait passé
					if absf(_v) <= vp + 0.1 and reste < _d_reprise(pr, vp, a_f):
						v = minf(v, vp)
		if bool(pr.get("garde_apres_pylone", false)) and sg > 0.0 and d > float(zones[zones.size() - 1][1]):
			v = minf(v, vp)
	return v


const T_REPRISE_MIN: float = 15.0


## Distance en dessous de laquelle repartir au-dessus du pas d'un pylône ne vaut pas la peine.
func _d_reprise(pr: Dictionary, vp: float, a_f: float) -> float:
	var vm: float = vitesse * CRANS[cran]
	if vm <= vp:
		return 0.0
	var a_d: float = float(pr["a_dem"])
	return (vm * vm - vp * vp) / (2.0 * a_d) + (vm * vm - vp * vp) / (2.0 * a_f) + vm * T_REPRISE_MIN


## Vitesse du profil quand la cabine qui monte est en d.
func _v_profil(d: float, pr: Dictionary) -> float:
	var f: float = clampf(d / maxf(longueur_h(), 1.0), 0.0, 1.0)
	var pts: Array = pr["pts"]
	for k in range(pts.size() - 1):
		var a: Array = pts[k]
		var b: Array = pts[k + 1]
		if f <= float(b[0]):
			return lerpf(float(a[1]), float(b[1]), clampf((f - float(a[0])) / maxf(float(b[0]) - float(a[0]), 1e-6), 0.0, 1.0))
	return float(pts[pts.size() - 1][1])


## Abscisses (repère du chariot, m) des paires de galets d'une rangée : 6 paires, au pas de 0,84 m au Fornet,
## 0,74 m à la Grande Motte (VehiculeRemontee._cabine_tph).
func _z_paires() -> Array:
	if deux_etages():
		return CabineDeuxEtages.z_paires()
	if aiguille_rouge():
		return CabineAiguilleRouge.z_paires()
	var pas: float = float(reglage("pas_galets", 0.74))
	var o: Array = []
	var n: int = 6
	for k in range(n):
		o.append((k - (n - 1) * 0.5) * pas)
	return o


## Porteur TEL QU'IL EST DESSINÉ en d : segment droit entre deux sommets (tous les mètres, d entiers) ; les galets
## roulent sur ce segment-là.
func _y_porteur_dessine(d: float, montee: bool) -> float:
	var a: float = floorf(d)
	return lerpf(_y_chariot(a, montee), _y_chariot(a + 1.0, montee), d - a)


## Chaque balancier se pose sur le porteur dessiné, ses deux galets en appui (repère du chariot).
func _poser_paires(v: VehiculeRemontee, d: float, montee: bool, x0: float) -> void:
	if v._pince == null or v._paires_tph.is_empty() or not _corps_proche:
		return
	var inv: Transform3D = (v.transform * v._pince.transform).affine_inverse()
	var c0: float = _cos_voie(d, montee)
	var poses: Array = []
	for n in v._paires_tph:
		var nx: float = float((n as Node3D).get_meta("x"))
		var nz: float = float((n as Node3D).get_meta("z"))
		var e: float = float((n as Node3D).get_meta("e"))
		var dk: float = d - nz * c0
		var pa: Vector3 = inv * Vector3(x0, _y_porteur_dessine(dk + e * c0, montee), -(dk + e * c0))
		var pb: Vector3 = inv * Vector3(x0, _y_porteur_dessine(dk - e * c0, montee), -(dk - e * c0))
		var f: Vector3 = Vector3(0.0, pb.y - pa.y, pb.z - pa.z).normalized()     # vers +z (l'aval du chariot)
		var o: Vector3 = (pa + pb) * 0.5
		o.x = nx
		poses.append(Transform3D(Basis(Vector3.RIGHT, f.cross(Vector3.RIGHT), f), o))
	v.articuler_paires_tph(poses)


## Hauteur du chariot (le porteur, sous la charge) en d sur une voie.
func _y_chariot(d: float, montee: bool) -> float:
	var L: float = longueur_h()
	if d <= 0.0 or d >= L:
		return _y_porteur_gare(d, montee)
	return y_cable(d, montee) - _fleche(d, montee)


func _placer(i: int) -> void:
	var v: VehiculeRemontee = _vehicules[i][0]
	var d: float = _vehicules[i][1]
	var montee: bool = i == 0
	var x: float = _x_brin(montee)
	x += dx_voie(d, x)
	# chariot : sur ses balanciers, posés sur le porteur DESSINÉ (sommets tous les mètres) — hauteur moyenne des
	# paires, pente de la corde des paires de bout
	var zs: Array = _z_paires()
	var c0: float = _cos_voie(d, montee)
	var y_m: float = 0.0
	for z in zs:
		y_m += _y_porteur_dessine(d - float(z) * c0, montee)
	y_m /= float(zs.size())
	var z_bout: float = float(zs[zs.size() - 1])
	var ya: float = _y_porteur_dessine(d - z_bout * c0, montee)
	var yb: float = _y_porteur_dessine(d + z_bout * c0, montee)
	var p: Vector3 = Vector3(x, y_m, -d)
	var b: Basis = Basis.looking_at(Vector3.FORWARD, Vector3.UP)
	v.transform = Transform3D(b, p)
	var pente: float = atan2(yb - ya, 2.0 * z_bout * c0)
	v.inclinaison(pente)
	_chariots[i] = Vector2(y_m, pente)
	if _ronde():
		# (un tour complet du quai aval au quai amont : les portes retrouvent les quais aux deux bouts)
		v.tourner_caisse(TAU * clampf((d - _x_quai(true)) / maxf(_x_quai(false) - _x_quai(true), 1.0), 0.0, 1.0))
	_poser_paires(v, d, montee, x)
	# galets du chariot (la cabine 1 va en sens inverse) : du chemin réellement fait par le chariot depuis l'image
	# d'avant, pas de _v·dt (la voie descendante s'en écartait de 2 % : banc_chariot_midi du 19/12/2026)
	var p_avant: Vector3 = v.get_meta("p_roul", p)
	v.set_meta("p_roul", p)
	if _dt > 0.0 and _corps_proche and (p - p_avant).length() < 5.0:
		v.rouler((p - p_avant).length() * signf(_v) * (1.0 if montee else -1.0))
	if _dt > 0.0:
		var m0: float = v.masse
		v.masse = m0 + OccupationRemontees.PAX_KG * passagers_cabine(i)
		# (vent sur la benne, en ligne : avant le 27/12/2026 les téléphériques ne recevaient aucun vent)
		v.places_benne = places_cabine()
		v.poser_air(vent_en(v.position), _rho_air, 0, zone_vehicule(i) != "ligne")
		v.balancer(_dt, zone_vehicule(i) != "ligne")
		v.masse = m0
	var porte: float = 0.0
	if zone_vehicule(i) != "ligne":
		porte = ouverture_portes()
	v.portes(porte)
	_porte_i = porte
	if collisions_actives and i < _corps.size() and _corps[i] != null:
		var pv: Vector3 = v.pivot
		var bal: Transform3D = Transform3D(Basis.from_euler(Vector3(v.phi, 0.0, v.psi)), pv) * Transform3D(Basis.IDENTITY, -pv)
		(_corps[i][0] as Node3D).transform = Transform3D(b, p) * bal
		for cs in _corps[i][1]:
			(cs as CollisionShape3D).disabled = porte > 0.5
	_maj_portillons_tph(i, _porte_i)


## Portillons de quai (demande d'utilisateur du 07/11/2026, après la sonde des chutes) : on tombait de 5 à
## 10 m dans la baie vide de la Grande Motte, ou par l'avant du quai amont du Fornet. Barrière galvanisée à
## deux lisses le long de chaque bord de baie (Grande Motte) ou en travers de la baie au nez du quai
## (Fornet, amont) ; collision active cabine absente, ouverte (collision coupée, barrière effacée) quand la
## cabine de la voie est à moins de D_QUAI + 4 m de sa place à quai. Avant du quai amont du Fornet hors des
## baies : garde-corps fixe.
var _portillons_tph: Array = []          # [montée ?, aval ?, formes de collision, visuel, ouverture, coulissant ?]
var _porte_i: float = 0.0


func _portillons_quai() -> void:
	_portillons_tph.clear()
	var racine: Node3D = Node3D.new()
	racine.name = "Portillons"
	_enfant(racine)
	var corps: StaticBody3D = null
	if avec_collisions:
		corps = StaticBody3D.new()
		corps.name = "CollisionsPortillons"
		corps.collision_layer = CollisionsJeu.COUCHE_DECOR
		corps.collision_mask = 0
		_enfant(corps)
	var L: float = longueur_h()
	var h: float = 1.1
	for aval in [true, false]:
		var y_q: float = terrain(0.0 if aval else L)
		for montee in ([true] if voie_unique() else [true, false]):
			var xv: float = _x_brin(montee)
			xv += dx_voie(0.0 if aval else L, xv)
			var segs: Array = []            # [a, b] dans le repère de la ligne, au niveau du quai
			if deux_etages() and not porte_a_faux(aval):
				# deux niveaux : un portillon coulissant devant chaque porte, à chaque quai
				var z_c2: float = (D_QUAI) if aval else (-L - D_QUAI)
				for niv in [0, 1]:
					for sp2 in [-1.0, 1.0]:
						var xg2: float = xv + sp2 * (demi_baie() + TphGrandeMotte.RETRAIT_BARRIERE + 0.08)
						var yn2: float = y_q + CabineDeuxEtages.H_ETAGE * niv
						segs.append([Vector3(xg2, yn2, z_c2 - TphGrandeMotte.DEMI_PORTE), Vector3(xg2, yn2, z_c2 + TphGrandeMotte.DEMI_PORTE)])
			elif gare_aval_existante:
				# Grande Motte : portillon coulissant devant la porte de la cabine à quai (côté +x de la caisse) ;
				# les barrières fixes le long des baies sont du plan du quai (TphGrandeMotte.plan_quai)
				var z_g: float = TphGrandeMotte.Z_NEZ if aval else -L
				var z_c: float = ((-TphGrandeMotte.Z_NEZ + D_QUAI) if aval else -D_QUAI) + z_g
				for sp in [-1.0, 1.0]:          # (portes des deux côtés de la cabine)
					var xg: float = xv + sp * (demi_baie() + TphGrandeMotte.RETRAIT_BARRIERE + 0.08)   # (côté quai de la barrière fixe)
					segs.append([Vector3(xg, y_q, z_c - TphGrandeMotte.DEMI_PORTE), Vector3(xg, y_q, z_c + TphGrandeMotte.DEMI_PORTE)])
			elif porte_a_faux(aval):
				# porte-à-faux : portillon coulissant devant chaque porte, la cabine à quai au nez
				var z_p: float = 0.0 if aval else -L
				for spp in [-1.0, 1.0]:
					# (ancienne cabine du Sancy : un seul quai, au milieu ; rien devant le flanc fermé)
					if CabineMonoporteur.forme(String(DonneesStation.table("TEINTES_CABINES").get(String(name), ""))) == "rivetee" and spp == signf(xv):
						continue
					# (quai bâti : dans l'alignement de ses garde-corps, d'un poteau à l'autre)
					var xgp: float = xv + spp * (demi_baie() + TphGrandeMotte.RETRAIT_BARRIERE + (0.0 if quai_bati(aval) else 0.08))
					segs.append([Vector3(xgp, y_q, z_p - TphGrandeMotte.DEMI_PORTE), Vector3(xgp, y_q, z_p + TphGrandeMotte.DEMI_PORTE)])
			elif _modele_gares() == "fornet":
				# Fornet : portillon coulissant devant la porte, comme à la Grande Motte
				var z_cf: float = (D_QUAI) if aval else (-L - D_QUAI)
				for spf in [-1.0, 1.0]:
					var xgf: float = xv + spf * (demi_baie() + TphGrandeMotte.RETRAIT_BARRIERE + 0.08)
					segs.append([Vector3(xgf, y_q, z_cf - TphGrandeMotte.DEMI_PORTE), Vector3(xgf, y_q, z_cf + TphGrandeMotte.DEMI_PORTE)])
			if segs.is_empty():
				continue
			var vis: Node3D = Node3D.new()
			racine.add_child(vis)
			var formes: Array = []
			for sg in segs:
				var a: Vector3 = sg[0]
				var b: Vector3 = sg[1]
				if quai_bati(aval):
					# (deux chaînettes d'un poteau à l'autre, décrochées par l'agent quand la porte s'ouvre ; photos)
					for yc in [0.62, 1.0]:
						var m_c: String = "bordeaux_sancy" if String(DonneesStation.table("TEINTES_CABINES").get(String(name), "")).ends_with("/courte") else "acier"
						for kc in range(8):
							var u0: float = kc / 8.0
							var u1: float = (kc + 1) / 8.0
							RemonteeKit.barre(vis, a.lerp(b, u0) + Vector3(0, yc - 0.56 * u0 * (1.0 - u0), 0), a.lerp(b, u1) + Vector3(0, yc - 0.56 * u1 * (1.0 - u1), 0), 0.012, m_c, 4)
				for yy in ([] if quai_bati(aval) else [0.55, h]):
					RemonteeKit.barre(vis, a + Vector3(0, yy, 0), b + Vector3(0, yy, 0), 0.025, "galva", 6)
				var n: int = maxi(1, int(a.distance_to(b) / 2.5))
				for k in range(0 if quai_bati(aval) else n + 1):
					var q: Vector3 = a.lerp(b, float(k) / n)
					RemonteeKit.barre(vis, q, q + Vector3(0, h, 0), 0.03, "galva", 6)
				if corps != null:
					var cs: CollisionShape3D = CollisionShape3D.new()
					var bx: BoxShape3D = BoxShape3D.new()
					var lg2: float = a.distance_to(b)
					bx.size = Vector3(0.12, h + 0.6, lg2) if absf(b.z - a.z) > absf(b.x - a.x) else Vector3(lg2, h + 0.6, 0.12)
					cs.shape = bx
					cs.position = (a + b) * 0.5 + Vector3(0, (h + 0.6) * 0.5, 0)
					corps.add_child(cs)
					formes.append(cs)
			_portillons_tph.append([montee, aval, formes, vis, -1.0, gare_aval_existante or _modele_gares() == "fornet" or porte_a_faux(aval) or deux_etages()])


## Portillons de la voie de la cabine i. Grande Motte : ils coulissent avec les portes de la cabine (`porte`,
## 0 fermées → 1 ouvertes ; retour d'utilisateur du 11/11/2026 : « en face des portes des cabines, des barrières
## coulissantes qui se ferment et s'ouvrent avec les portes ») ; ailleurs, ouverts quand la cabine est à quai.
func _maj_portillons_tph(i: int, porte: float = 0.0) -> void:
	var montee: bool = i == 0
	var d: float = _vehicules[i][1]
	var zn: String = zone_vehicule(i)
	for p in _portillons_tph:
		if bool(p[0]) != montee or not is_instance_valid(p[3]):
			continue
		var t: float
		if bool(p[5]):
			var ici: bool = (zn == "gare_aval") == bool(p[1]) and zn != "ligne"
			t = porte if ici else 0.0
		else:
			t = 1.0 if absf(d - _x_quai(bool(p[1]))) < D_QUAI + 4.0 else 0.0
		if absf(t - float(p[4])) < 0.002:
			continue
		p[4] = t
		if quai_bati(bool(p[1])):
			(p[3] as Node3D).visible = t < 0.5          # (chaînettes décrochées)
		elif bool(p[5]):
			# le vantail glisse le long de la barrière fixe, vers l'avant du quai
			(p[3] as Node3D).position = Vector3(0, 0, -(2.0 * TphGrandeMotte.DEMI_PORTE - 0.1) * t * (1.0 if bool(p[1]) else -1.0))
		else:
			(p[3] as Node3D).visible = t < 0.5
		for cs in p[2]:
			(cs as CollisionShape3D).disabled = t > 0.5


## Fornet : câble tracteur inférieur (lest, 29 mm, fiche RM.net), du bout aval du chariot de chaque cabine à la
## poulie de tension de la gare aval ; peu tendu, il pend sous la ligne. Un tube léger par voie, refait quand
## la cabine a avancé de PAS_LEST.
## Forme (retour d'utilisateur du 28/11/2026 : « le câble tracteur en aval des cabines du TPH du Fornet prend des
## formes bizarres ») : une CHAÎNETTE à tension horizontale constante H_LEST (celle du contrepoids de tension de la
## gare aval), entre ses appuis. Avant, une corde à 2 % de flèche quelle que soit la portée : trop creusée quand la
## cabine arrive en gare (2 m sur 100 m au lieu de 0,4 m), pas assez à mi-ligne, et retracée d'un bloc tous les 4 m.
## Calcul (SageMath) : 29 mm → 3,28 kg/m, w = 32,2 N/m ; H = 100 kN (contrepoids ~10 t, environ 1/12 de la tension
## d'une voie de porteurs) : flèche 0,4 m sur 100 m, 10,1 m sur 500 m, 37,1 m sur 960 m (wL²/8H).
var _lest: Array = []                # [MeshInstance3D, montée ?, d au dernier tracé]
const R_LEST: float = 0.0145
const W_LEST: float = 0.0039 * 29.0 * 29.0 * 9.81     # N/m
const H_LEST: float = 100000.0                        # N
const PAS_LEST: float = 0.5


func _poser_lest() -> void:
	_lest.clear()
	if _modele_gares() != "fornet":
		return
	for montee in [true, false]:
		var mi: MeshInstance3D = MeshInstance3D.new()
		mi.name = "Lest"
		mi.mesh = ArrayMesh.new()
		mi.material_override = RemonteeKit.mat("cable")
		mi.set_meta(MeshMerge.SANS_FUSION, true)
		mi.set_meta("sans_collision", true)
		_enfant(mi)
		_lest.append([mi, montee, INF])


func _maj_lest() -> void:
	for e in _lest:
		var mi: MeshInstance3D = e[0]
		if not is_instance_valid(mi):
			continue
		var montee: bool = e[1]
		var d: float = _vehicules[0 if montee else 1][1]
		if absf(d - float(e[2])) < PAS_LEST:
			continue
		e[2] = d
		var m: ArrayMesh = mi.mesh
		m.clear_surfaces()
		var da: float = -D_QUAI - 4.0                 # poulie de tension, au fond de la gare aval
		var db: float = d - 2.6                       # bout aval du chariot
		if db - da < 2.0:
			continue
		var x: float = _x_porteur(montee)
		var y_gare: float = terrain(0.0) + H_CABLE_GARE - 1.3
		# appuis : la poulie de tension, les pylônes franchis (le lest y passe sur ses galets, sous le sabot), le bout
		# du chariot ; entre deux, une corde à 2 % de flèche (retour d'utilisateur du 26/11/2026 : « en aval d'une des
		# cabines, le câble tracteur descend trop bas » — il suivait point par point la hauteur du chariot, donc toute
		# la flèche du porteur, et sa propre flèche en plus)
		var ap: Array = [Vector2(da, y_gare)]
		for p in pylones:
			var dp: float = float(p["d"])
			if dp > maxf(da, 0.0) + 2.0 and dp < db - 2.0:
				ap.append(Vector2(dp, _y_chariot(dp, montee) - 1.25))
		ap.append(Vector2(db, _y_chariot(db, montee) - 1.25))
		var pts: PackedVector3Array = PackedVector3Array()
		for j in range(ap.size() - 1):
			var a0: Vector2 = ap[j]
			var a1: Vector2 = ap[j + 1]
			var span: float = a1.x - a0.x
			var n: int = clampi(int(span / 8.0), 2, 60)
			for k in range(0 if j == 0 else 1, n + 1):
				var u: float = float(k) / n
				var dd: float = lerpf(a0.x, a1.x, u)
				# chaînette de paramètre H/w (garde de 1,5 m au sol au plus bas, par sécurité)
				var y: float = LigneRemontee.chainette(dd, a0.x, a0.y, a1.x, a1.y, H_LEST / W_LEST)
				y = maxf(y, _sol(x, -dd) + 1.5)
				pts.append(Vector3(x, y, -dd))
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, _tube_lest(_ecarter(pts, x)))


## Tracteur libre (réglage « a_tracteur » = H/w, m ; porte.gd, complément « tracteur ») : un seul tracteur par voie,
## peu tendu, sans cavaliers, accroché aux deux bouts du chariot. Il pend en CHAÎNETTE entre ses appuis — poulies de
## renvoi des gares, galets des pylônes, chariot, rouleaux posés au sol (« rouleaux_tracteur » : [[d, h]…], appui
## seulement si le câble passerait dessous) — bien plus bas que le porteur, beaucoup plus tendu (Aiguille du Midi :
## « flèche très importante », portique à rouleaux sur la grande portée du 1er tronçon pour qu'il ne touche pas le sol,
## reportage RM.net 1000 ; « le tracteur n'est pas tendu », Le Dauphiné 2025). Le tube est posé une fois, droit
## (anneaux tous les PAS_TUBE_TRACTEUR m) ; le nuanceur tracteur_libre.gdshader le courbe à chaque image entre les
## appuis du moment, passés en uniformes (retour d'utilisateur du 11/12/2026, Aiguille du Midi : « tracteur visible
## partout, sans à-coups » — refait sur le processeur tous les 2 m de cabine, le bout du tracteur restait jusqu'à 2 m
## derrière le chariot puis le rattrapait d'un coup, six fois par seconde à 12,5 m/s ; le refaire à chaque image coûtait
## 1,4 ms par voie, banc_porte_a_faux du 12/12/2026). Plus de plancher au sol affiché : le tracteur suit sa chaînette.
## Hauteur et pente des deux chariots tels que posés (_placer).
var _chariots: Array = [Vector2(NAN, 0.0), Vector2(NAN, 0.0)]
## Attache du tracteur : au MILIEU du chariot, et chaque brin prend aussitôt sa chaînette (retour d'utilisateur du
## 23/12/2026 : « il part parallèle au chariot, puis prend sa forme une fois le chariot quitté : un angle fantôme ; lui
## faire prendre sa bonne forme tout de suite, au point d'attache ») — avant, deux attaches à ±1,95 m et un tronçon droit
## de 3,9 m à la pente du chariot entre les deux. Demi-écart des deux brins à l'attache (m).
const Z_ATTACHE_TR: float = 0.02
const N_APPUIS_TR: int = 32          # (uniforme « appuis » de tracteur_libre.gdshader)
var _tract: Array = []               # [MeshInstance3D, montée ?, d au dernier calcul, ShaderMaterial, appuis]
const PAS_TUBE_TRACTEUR: float = 1.0
## Calcul des appuis (bancs) : microsecondes cumulées, nombre de calculs, pire calcul.
static var tracteur_us: int = 0
static var tracteur_n: int = 0
static var tracteur_pire_us: int = 0


func tracteur_libre() -> bool:
	return float(reglage("a_tracteur", 0.0)) > 0.0


## Deux câbles tracteurs par voie, côte à côte sous le porteur (réglage « tracteurs » : 2 ; vieux va-et-vient à un
## porteur, photos du 25/12/2026). Demi-écart ESTIMÉ.
const E_TRACTEURS: float = 0.14


func deux_tracteurs() -> bool:
	return int(reglage("tracteurs", 1)) == 2


func _poser_tracteur() -> void:
	_tract.clear()
	if not tracteur_libre():
		return
	var L: float = longueur_h()
	var r: float = clampf(float(reglage("r_tracteur", 0.02)), 0.008, 0.04)
	# boîte de visibilité : du plus bas du relief sous la ligne (le tracteur ne descend pas sous les rouleaux) au-dessus
	# du plus haut porteur
	var y_lo: float = INF
	var y_hi: float = -INF
	var dd: float = 0.0
	while dd <= L:
		y_lo = minf(y_lo, terrain(dd))
		y_hi = maxf(y_hi, maxf(y_cable(dd, true), y_cable(dd, false)))
		dd += 10.0
	for vt in ([[true, 0.0], [false, 0.0]] if not deux_tracteurs() else [[true, -E_TRACTEURS], [true, E_TRACTEURS], [false, -E_TRACTEURS], [false, E_TRACTEURS]]):
		var montee: bool = vt[0]
		var x: float = _x_porteur(montee) + float(vt[1])
		var pts: PackedVector3Array = PackedVector3Array()
		var n: int = maxi(int(ceil(L / PAS_TUBE_TRACTEUR)), 2)
		for k in range(n + 1):
			pts.append(Vector3(x, 0.0, -L * float(k) / n))
		var am: ArrayMesh = ArrayMesh.new()
		am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, _tube_lest(_ecarter(pts, x), r))
		var a_ch: float = float(reglage("a_tracteur", 1000.0))
		var mat: ShaderMaterial = FilPrincipal.demander(func() -> ShaderMaterial:
			var mc: ShaderMaterial = ShaderMaterial.new()
			mc.shader = load("res://scripts/tracteur_libre.gdshader")
			mc.set_shader_parameter("a_chainette", a_ch)
			return mc)
		var mi: MeshInstance3D = MeshInstance3D.new()
		mi.name = "TracteurLibre"
		mi.mesh = am
		mi.material_override = mat
		mi.custom_aabb = AABB(Vector3(x - 1.0, y_lo - 20.0, -L - 1.0), Vector3(2.0, y_hi - y_lo + 30.0, L + 2.0))
		mi.set_meta(MeshMerge.SANS_FUSION, true)
		mi.set_meta("sans_collision", true)
		# (portée des câbles, pas celle des détails : comptée du centre de la boîte, le milieu de la ligne, la portée des
		# détails ne montrait le tracteur qu'aux abords du croisement des cabines — retour d'essai à l'écran du 13/12/2026,
		# « visible seulement quand les cabines se croisent » ; banc_porte_a_faux, tracteur vu de la cabine)
		mi.set_meta("portee_loin", true)
		_enfant(mi)
		_tract.append([mi, montee, INF, mat, PackedVector4Array()])


## Appuis du tracteur d'une voie, cabine en d (Vector2(d, y) croissants ; z : 0,5 attache aval du
## chariot, 1 attache amont, tronçon droit entre les deux).
## Le tracteur part des ATTACHES du chariot, dans son inclinaison, et suit aussitôt sa chaînette de chaque côté (il
## restait parallèle au porteur 0,7 m au-delà du chariot, puis cassait : « part à l'horizontale puis suit sa courbe »,
## retour d'utilisateur de la 0.2.24). Sur un sabot de pylône il court sur ses galets d'un bout à l'autre du sabot. Un appui
## compte dès que le chariot ne le couvre plus : pris 2 m après, le câble tombait de 0,8 m d'une image à l'autre.
func appuis_tracteur(d: float, montee: bool) -> Array:
	var L: float = longueur_h()
	var y_tr: float = Y_TRACTEUR_TPH
	var fixes: Array = [Vector3(0.0, _y_porteur_gare(0.0, montee) - y_tr, 0.0)]
	for p in pylones:
		for k in range(-2, 3):
			var dp: float = float(p["d"]) + k * sabot_vv() * 0.25
			if dp > 0.5 and dp < L - 0.5:
				fixes.append(Vector3(dp, y_cable(dp, montee) - y_tr, 0.0))
	fixes.append(Vector3(L, _y_porteur_gare(L, montee) - y_tr, 0.0))
	var ch: Vector2 = _chariots[0 if montee else 1]
	if is_nan(ch.x):
		ch = Vector2(_y_chariot(d, montee), atan(_y_chariot(d + 0.5, montee) - _y_chariot(d - 0.5, montee)))
	var c: float = cos(ch.y)
	var s: float = sin(ch.y)
	var a0: Vector3 = Vector3(d + y_tr * s - Z_ATTACHE_TR * c, ch.x - y_tr * c - Z_ATTACHE_TR * s, 0.5)
	var a1: Vector3 = Vector3(d + y_tr * s + Z_ATTACHE_TR * c, ch.x - y_tr * c + Z_ATTACHE_TR * s, 1.0)
	# (au passage du nez, le chariot rigide est à 14 cm du câble cintré sur le sabot : l'attache rejoint le câble de la gare
	# sur les deux derniers mètres, sinon tout le tracteur saute d'autant)
	if a1.x > 0.0 and a1.x < 2.0:
		a1.y = lerpf(y_cable(a1.x, montee) - y_tr, a1.y, a1.x * 0.5)
	if a0.x < L and a0.x > L - 2.0:
		a0.y = lerpf(y_cable(a0.x, montee) - y_tr, a0.y, (L - a0.x) * 0.5)
	var ap: Array = []
	for f in fixes:
		if f.x < a0.x - 0.01 or (a0.x <= 0.01 and f.x == 0.0):
			ap.append(f)
	if a0.x > 0.01 and a0.x < L - 0.01:
		ap.append(a0)
	if a1.x > 0.01 and a1.x < L - 0.01:
		ap.append(a1)
	for f2 in fixes:
		if (f2.x > a1.x + 0.01 and f2.x > 0.0) or (a1.x >= L - 0.01 and f2.x == L):
			ap.append(f2)
	return ap


## Appuis passés au nuanceur, rouleaux au sol compris (au plus un par portée, le plus enfoncé, s'il relève le câble) :
## (d, y, droit, 0).
func _appuis_nuanceur(d: float, montee: bool) -> PackedVector4Array:
	var a: float = float(reglage("a_tracteur", 0.0))
	var rouleaux: Array = reglage("rouleaux_tracteur", [])
	var ap: Array = appuis_tracteur(d, montee)
	var out: PackedVector4Array = PackedVector4Array([Vector4(ap[0].x, ap[0].y, 0.0, 0.0)])
	for j in range(ap.size() - 1):
		var a0: Vector3 = ap[j]
		var a1: Vector3 = ap[j + 1]
		if a1.z < 0.75:
			var pire: float = 0.0
			var rp: Vector2 = Vector2.ZERO
			for ro in rouleaux:
				var dr: float = float(ro[0])
				if dr > a0.x + 5.0 and dr < a1.x - 5.0:
					var yr: float = terrain(dr) + float(ro[1])
					var yc: float = LigneRemontee.chainette(dr, a0.x, a0.y, a1.x, a1.y, a)
					if yr - yc > pire:
						pire = yr - yc
						rp = Vector2(dr, yr)
			if pire > 0.0:
				out.append(Vector4(rp.x, rp.y, 0.0, 0.0))
		out.append(Vector4(a1.x, a1.y, 1.0 if a1.z > 0.75 else 0.0, 1.0 if a1.z > 0.25 else 0.0))
	return out.slice(0, N_APPUIS_TR)


## Hauteur du tracteur libre dessiné en d (repère de la ligne), d'après les derniers appuis passés au nuanceur.
func y_tracteur_libre(d: float, montee: bool) -> float:
	for e in _tract:
		if bool(e[1]) != montee:
			continue
		var ap: PackedVector4Array = e[4]
		if ap.size() < 2:
			return NAN
		if d <= ap[0].x:
			return ap[0].y
		for i in range(1, ap.size()):
			if d <= ap[i].x:
				var p0: Vector4 = ap[i - 1]
				var p1: Vector4 = ap[i]
				if p1.z > 0.5:
					return lerpf(p0.y, p1.y, (d - p0.x) / maxf(p1.x - p0.x, 0.01))
				return LigneRemontee.chainette(d, p0.x, p0.y, p1.x, p1.y, float(reglage("a_tracteur", 1000.0)))
		return ap[ap.size() - 1].y
	return NAN


func _maj_tracteur() -> void:
	for e in _tract:
		if not is_instance_valid(e[0]):
			continue
		var montee: bool = e[1]
		var d: float = _vehicules[0 if montee else 1][1]
		if absf(d - float(e[2])) < 0.002:
			continue
		e[2] = d
		var t0_us: int = Time.get_ticks_usec()
		var ap: PackedVector4Array = _appuis_nuanceur(d, montee)
		e[4] = ap
		var mat: ShaderMaterial = e[3]
		var buf: PackedVector4Array = ap.duplicate()
		buf.resize(N_APPUIS_TR)
		mat.set_shader_parameter("appuis", buf)
		mat.set_shader_parameter("n_appuis", ap.size())
		var dt_us: int = Time.get_ticks_usec() - t0_us
		tracteur_us += dt_us
		tracteur_n += 1
		tracteur_pire_us = maxi(tracteur_pire_us, dt_us)


## Tube à 6 pans le long de pts (tableaux d'une surface).
static func _tube_lest(pts: PackedVector3Array, rayon: float = R_LEST) -> Array:
	var v: PackedVector3Array = PackedVector3Array()
	var nv: PackedVector3Array = PackedVector3Array()
	var ix: PackedInt32Array = PackedInt32Array()
	var seg: int = 6
	for k in range(pts.size()):
		var t: Vector3 = (pts[mini(k + 1, pts.size() - 1)] - pts[maxi(k - 1, 0)]).normalized()
		var a: Vector3 = t.cross(Vector3.UP).normalized()
		if a.length_squared() < 0.5:
			a = Vector3.RIGHT
		var b: Vector3 = t.cross(a).normalized()
		for s in range(seg):
			var th: float = TAU * s / seg
			var n3: Vector3 = a * cos(th) + b * sin(th)
			v.append(pts[k] + n3 * rayon)
			nv.append(n3)
	for k2 in range(pts.size() - 1):
		for s2 in range(seg):
			var i0: int = k2 * seg + s2
			var i1: int = k2 * seg + (s2 + 1) % seg
			ix.append_array([i0, i0 + seg, i1, i1, i0 + seg, i1 + seg])
	var arr: Array = []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v
	arr[Mesh.ARRAY_NORMAL] = nv
	arr[Mesh.ARRAY_INDEX] = ix
	return arr


## Charges : une cabine par voie (60 % de passagers).
func _charges_ponctuelles() -> void:
	if _mat_cable == null or _n_appuis < 2:
		return
	var listes: Array = [[], []]
	var ancres: bool = porteurs_ancres()
	if ancres:
		_w_veh = [0.0, 0.0]
	for i in range(2):
		var d: float = _vehicules[i][1]
		# sur un sabot, la cabine est portée par le sabot : pas de flèche (ni pour le chariot ni pour le câble)
		if i == 1 and voie_unique():
			continue
		if d > 0.0 and d < longueur_h() and not portee_sur_sabot(_portee_de(d)):
			# le poids passe par les balanciers : une charge égale par paire de galets (isostatique), et non un
			# seul point au milieu du chariot — le porteur s'arrondit sous le chariot au lieu de casser en V
			var zs: Array = _z_paires()
			var c0: float = _cos_voie(d, i == 0)
			var h_c: float = _tension
			if ancres:
				# (tension du moment, et le poids du câble qui creuse d'autant moins : terme réparti négatif)
				var ipa: int = _portee_de(d)
				var q_c: float = _tension / maxf(_a_montee if i == 0 else _a_descente, 1.0)
				h_c = tension_ancree(poids_cabine(i), d - _appuis[ipa], _appuis[ipa + 1] - d, q_c, _tension)
				_w_veh[i] = q_c * (1.0 / _tension - 1.0 / h_c)
			for z in zs:
				listes[i].append(Vector2(d - float(z) * c0, poids_cabine(i) / h_c / float(zs.size())))
	_charges = listes
	# même flèche pour le chariot (_fleche) que pour le câble dessiné (nuanceur) : les cabines flottaient
	# jusqu'à 24 m au-dessus des porteurs à mi-portée (retour d'utilisateur, 11/11/2026)
	_charges_portee = [{}, {}]
	for k3 in range(2):
		for c in listes[k3]:
			var ip: int = _portee_de((c as Vector2).x)
			if ip < 0:
				continue
			if not _charges_portee[k3].has(ip):
				_charges_portee[k3][ip] = []
			_charges_portee[k3][ip].append(c)
	for k in range(2):
		var packs: Array = []
		var l2: Array = listes[k]
		for j in range(32):
			var q: Vector2 = l2[j * 2] if j * 2 < l2.size() else Vector2.ZERO
			var q2: Vector2 = l2[j * 2 + 1] if j * 2 + 1 < l2.size() else Vector2.ZERO
			packs.append(Vector4(q.x, q.y, q2.x, q2.y))
		for m in _mats_charges():
			m.set_shader_parameter("charges_m" if k == 0 else "charges_d", PackedVector4Array(packs))
			m.set_shader_parameter("n_charges_m" if k == 0 else "n_charges_d", l2.size())
			if ancres:
				m.set_shader_parameter("w_m" if k == 0 else "w_d", _w_veh[k])


func _mats_charges() -> Array:
	var r: Array = []
	for m in [_mat_cable, _mat_porteurs]:
		if m != null:
			r.append(m)
	return r


## Câbles (fiches RM.net) : DEUX porteurs lisses par voie (ancrés en gare ; Fornet 44 mm), le tracteur à
## torons 0,45 m sous eux, entre les deux, et des cavaliers qui le portent (Fornet 4 par voie, Grande
## Motte 8).
func _cables_tph() -> void:
	var c: Node3D = Node3D.new()
	c.name = "Cable"
	_enfant(c)
	var fornet: bool = _modele_gares() == "fornet"
	_mat_cable = RemonteeKit.materiau_cable_tracteur(30.0 if fornet else 40.0)
	_mat_porteurs = RemonteeKit.materiau_cable_tracteur(44.0 if fornet else 50.0)
	_mat_porteurs.set_shader_parameter("lisse", true)
	var r_por: float = r_porteur()
	var r_tra: float = 0.015 if fornet else 0.020
	if voie_unique():
		r_tra = clampf(diametre_cable, 20.0, 80.0) / 2000.0
	# (réglages « porteurs » : 1 pour un seul porteur par voie ; « cavaliers » : faux pour une ligne qui n'en a pas)
	var mono: bool = porteur_unique()
	var e2: float = 0.0 if mono else e_porteurs() * 0.5
	var n_cav: int = 0 if not bool(reglage("cavaliers", true)) or tracteur_libre() else (4 if fornet else 8)
	var L: float = longueur_h()
	for montee in ([true] if voie_unique() else [true, false]):
		var x0: float = _x_porteur(montee)
		var por: PackedVector3Array = PackedVector3Array()
		var tra: PackedVector3Array = PackedVector3Array()
		# (porte-à-faux : le porteur s'arrête dans son ancrage, PAF_ANCRAGE m derrière la cabine à quai)
		var d: float = -PAF_ANCRAGE if porte_a_faux(true) else -D_QUAI - 6.0
		var d_fin: float = L + PAF_ANCRAGE if porte_a_faux(false) else L + D_QUAI + 6.0
		while d <= d_fin:
			var y: float = _y_porteur_gare(d, montee)
			por.append(Vector3(0, y, -d))
			if d >= -_lq_tph(true) - R_RENVOI_TPH and d <= L + _lq_tph(false) + R_RENVOI_TPH:
				tra.append(Vector3(x0, y - Y_TRACTEUR_TPH, -d))
			# (un sommet par mètre sur toute la ligne : le porteur décrit sous le chariot un arc de 35 à 90 m de
			# rayon, 2 à 6 cm de flèche sur 4 m — tous les 5 m, la carte graphique le tirait en ligne droite et les
			# galets ne pouvaient pas le suivre ; écart de la corde au vrai câble < 5 mm, physique_cables.sage)
			d += 1.0
		# (bouts donnés par la station : le porteur va jusqu'à sa selle et son ancrage)
		for av in [true, false]:
			var pf: PackedVector3Array = _points_fond("porteur", av, montee, 0.0)
			if pf.is_empty():
				continue
			while por.size() > 2 and ((-por[0].z <= -pf[0].z) if av else (-por[por.size() - 1].z >= -pf[0].z)):
				por.remove_at(0 if av else por.size() - 1)
			for q_f in pf:
				if av:
					por.insert(0, q_f - Vector3(x0, 0, 0))
				else:
					por.append(q_f - Vector3(x0, 0, 0))
		# bouts du tracteur : posé sur la poulie de renvoi au fond du quai, il s'y enroule d'un quart de tour et
		# plonge sous le quai, vers la machinerie (il filait tout droit dans le fond de la gare)
		tra = _renvoi_tracteur(tra, x0)
		var morceaux: Array = [tra]
		if tracteur_libre():
			# (tracteur libre : en ligne, il est retracé à chaque pas de la cabine, _maj_tracteur ; ici les bouts en gare)
			var ga: PackedVector3Array = PackedVector3Array()
			var gb: PackedVector3Array = PackedVector3Array()
			for q in tra:
				if -q.z <= 0.0:
					ga.append(q)
				elif -q.z >= L:
					if gb.is_empty() and -q.z > L + 0.01:
						# (les sommets vont de mètre en mètre depuis l'aval : jusqu'à 1 m de vide au nez amont)
						gb.append(Vector3(x0, _y_porteur_gare(L, montee) - Y_TRACTEUR_TPH, -L))
					gb.append(q)
			morceaux = [ga, gb]
		for sx in ([0.0] if mono else [-1.0, 1.0]):
			var p2: PackedVector3Array = PackedVector3Array()
			for q in por:
				p2.append(Vector3(x0 + sx * e2, q.y, q.z))
			p2 = _ecarter(p2, x0)
			RemonteeKit.tube(c, p2, r_por, "cable", 8, _mat_porteurs)
		for mo in morceaux:
			if (mo as PackedVector3Array).size() >= 2:
				for dx_t in ([0.0] if not deux_tracteurs() else [-E_TRACTEURS, E_TRACTEURS]):
					var brin: PackedVector3Array = mo
					if dx_t != 0.0:
						brin = PackedVector3Array()
						for q_t in mo:
							brin.append((q_t as Vector3) + Vector3(dx_t, 0, 0))
					brin = _ecarter(brin, x0)
					RemonteeKit.tube(c, brin, r_tra, "cable", 8, _mat_cable)
		# (une tranche pour les câbles d'un brin, une pour ses cavaliers : 11 ms d'un bloc, relevé du 07/11/2026)
		await _pause("téléphérique : câbles")
		# cavaliers
		for k in range(n_cav):
			var dc: float = L * (k + 0.5) / float(n_cav)
			var ok: bool = true
			for p in pylones:
				if absf(dc - float(p["d"])) < 30.0:
					ok = false
			if not ok:
				dc += 40.0
			# cavalier du 3S (demande d'utilisateur du 12/11/2026), recalé à chaque image sur les porteurs fléchis
			# sous la cabine (il restait à la hauteur du câble à vide : « dans l'hyperespace »)
			_cavalier(c, x0 + dx_voie(dc, x0), dc, montee, e2, -Y_TRACTEUR_TPH)
		await _pause("téléphérique : câbles")
	if voie_unique():
		_brin_retour(c)
	_preparer_charges()


## Voie unique : le tracteur fait une boucle — de la cabine à la poulie motrice, puis retour d'une gare à l'autre À
## CÔTÉ de la voie, jusqu'à l'autre bout de la cabine. Ce brin de retour ne porte rien : il est suspendu à deux câbles
## porteurs plus fins par des cavaliers. Chaînette VRAIE (cosh) de l'ensemble sous son seul poids, entre les deux
## gares : y(x) = y_a + a·(cosh((x − x0)/a) − cosh(x0/a)), a = H/w, x0 = L/2 − a·asinh(h / (2a·sinh(L/2a))).
## Diamètres : tracteur de la ligne, porteurs du brin de retour 42 mm (fiche de l'appareil qui a ce montage).
## ESTIMÉS : masses linéiques (0,0039·d² le tracteur, 0,0056·d² les porteurs), tension horizontale H_RETOUR (un tiers
## de la charge de rupture de deux câbles de 42 mm), position X_RETOUR à côté de la voie, pas des cavaliers.
const X_RETOUR: float = 2.7
const D_PORTE_RETOUR: float = 42.0
const H_RETOUR: float = 1.1e6
const PAS_CAVALIERS_RETOUR: float = 60.0


var _mat_retour: ShaderMaterial = null
var _phase_retour: float = 0.0


## Hauteur du brin de retour (ses deux porteurs) en d, gares comprises (à plat derrière les nez).
func y_retour(d: float) -> float:
	var L: float = longueur_h()
	var ya: float = terrain(0.0) + H_CABLE_GARE
	var yb: float = terrain(L) + H_CABLE_GARE
	if d <= 0.0:
		return ya
	if d >= L:
		return yb
	var w: float = (0.0039 * diametre_cable * diametre_cable + 2.0 * 0.0056 * D_PORTE_RETOUR * D_PORTE_RETOUR) * 9.81
	var a: float = H_RETOUR / w
	var x0: float = L * 0.5 - a * asinh((yb - ya) / (2.0 * a * sinh(L / (2.0 * a))))
	return ya + a * (cosh((d - x0) / a) - cosh(x0 / a))


func _brin_retour(c: Node3D) -> void:
	var L: float = longueur_h()
	var x: float = cote_unique() * X_RETOUR
	var d0: float = -(D_QUAI + 6.0)
	var d1: float = L + D_QUAI + 6.0
	var haut: PackedVector3Array = PackedVector3Array()
	var d: float = d0
	while d < d1:
		haut.append(Vector3(0.0, y_retour(d), -d))
		# (sommets resserrés près des nez, où la chaînette quitte l'horizontale de la gare sur sa selle)
		d = minf(d + (1.0 if absf(d) < 12.0 or absf(d - L) < 12.0 else 6.0), d1)
	haut.append(Vector3(0.0, y_retour(d1), -d1))
	var e: float = 0.25
	var dy: float = 0.30
	for sx in [-1.0, 1.0]:
		var p: PackedVector3Array = PackedVector3Array()
		for q in haut:
			p.append(Vector3(x + sx * e, q.y, q.z))
		RemonteeKit.tube(c, p, D_PORTE_RETOUR / 2000.0, "cable", 6)
	var tr: PackedVector3Array = PackedVector3Array()
	for q2 in haut:
		tr.append(Vector3(x, q2.y - dy, q2.z))
	# (le tracteur montre ses torons, comme celui de la voie, et défile en sens inverse ; les deux porteurs, clos, restent lisses)
	_mat_retour = RemonteeKit.materiau_cable_tracteur(clampf(diametre_cable, 20.0, 80.0))
	RemonteeKit.tube(c, tr, clampf(diametre_cable, 20.0, 80.0) / 2000.0, "cable", 8, _mat_retour)
	# cavaliers : une traverse sur les deux porteurs, un étrier qui tient le tracteur
	var n: int = maxi(int(L / PAS_CAVALIERS_RETOUR), 1)
	for k in range(n):
		var dc: float = L * (float(k) + 0.5) / float(n)
		var y: float = y_retour(dc)
		RemonteeKit.boite_en(c, Vector3(2.0 * e + 0.16, 0.06, 0.12), Vector3(x, y + 0.04, -dc), "galva_pylone")
		RemonteeKit.boite_en(c, Vector3(0.05, dy + 0.10, 0.10), Vector3(x + 0.07, y - dy * 0.5, -dc), "galva_pylone")
		RemonteeKit.boite_en(c, Vector3(0.20, 0.05, 0.10), Vector3(x, y - dy - 0.06, -dc), "galva_pylone")


## Ajoute aux deux bouts du tracteur `tra` (d croissants, z = −d) le quart de tour sur la poulie de renvoi et la
## descente sous le quai.
func _renvoi_tracteur(tra: PackedVector3Array, x0: float) -> PackedVector3Array:
	var L: float = longueur_h()
	var r: float = R_RENVOI_TPH + 0.02
	var bouts: Array = []
	for aval in [true, false]:
		var sens: float = -1.0 if aval else 1.0                 # vers le fond de la gare, en d
		var dc: float = (-_lq_tph(true) - R_RENVOI_TPH) if aval else (L + _lq_tph(false) + R_RENVOI_TPH)
		var y_st: float = terrain(0.0 if aval else L)
		# (réglage « renvoi_tracteur_aval / _amont » : hauteur où file le tracteur, depuis le quai ; au-dessus du câble,
		# la poulie de renvoi est sur lui et il monte vers la machinerie de l'étage)
		var h_bout: float = float(reglage("renvoi_tracteur_aval" if aval else "renvoi_tracteur_amont", -1.5))
		var sv: float = 1.0 if y_st + h_bout > _y_porteur_gare(dc - sens * r, true) else -1.0
		var yc: float = _y_porteur_gare(dc - sens * r, true) - Y_TRACTEUR_TPH + sv * r
		var b: PackedVector3Array = PackedVector3Array()
		for k in range(9):
			var a: float = PI * 0.5 * (1.0 - float(k) / 8.0)
			b.append(Vector3(x0, yc - sv * r * sin(a), -(dc + sens * r * cos(a))))
		if not _fond("tracteur", aval).is_empty():
			b = _points_fond("tracteur", aval, signf(x0) == signf(_x_porteur(true)), Y_TRACTEUR_TPH)
		elif not aval and _modele_gares() == "grande_motte" and not porte_a_faux(false):
			# gare amont : roue de tête au bout du support, descente presque d'aplomb le long de la tour jusqu'à la roue
			# du bas, demi-tour en travers vers l'autre voie (renvoi_gm, photos de l'utilisateur du 01/12/2026)
			b = renvoi_gm(x0)["pts"]
		else:
			b.append(Vector3(x0, y_st + h_bout, -(dc + sens * r)))
		bouts.append(b)
	var out: PackedVector3Array = PackedVector3Array()
	var b0: PackedVector3Array = bouts[0]
	for k2 in range(b0.size() - 1, -1, -1):
		out.append(b0[k2])
	for q in tra:
		if -q.z > (bouts[0] as PackedVector3Array)[0].z * -1.0 + 0.05 and -q.z < -(bouts[1] as PackedVector3Array)[0].z - 0.05:
			out.append(q)
	out.append_array(bouts[1])
	return out


## Sabot de nez d'une gare générique ou bâtie par la station (_preparer_nez : dans la gare si la ligne monte en la quittant,
## en avant du nez si elle descend) : garniture sous chaque porteur, deux joues entre lesquelles le tracteur court sur ses
## galets, consoles vers une poutre du côté intérieur (le bras de suspente passe dehors), deux portiques au-dessus du
## chariot. Cotes ESTIMÉES.
func _sabots_nez(g: Node3D, aval: bool) -> void:
	var i: int = 0 if aval else 1
	var long_int: float = (_arc_nez[i] as Vector2).x
	if long_int <= 0.0 and float(_h_nez[i]) <= 0.0:
		return
	var t0: float = -(long_int + 0.8) if long_int > 0.0 else -2.4
	var t1: float = 0.2 if long_int > 0.0 else bout_sabot_nez(aval)
	var L: float = longueur_h()
	var y0: float = g.position.y
	var mono: bool = porteur_unique()
	var e2: float = 0.0 if mono else e_porteurs() * 0.5
	var xj: float = 0.12 if mono else e2 + 0.10
	var n: int = maxi(int(ceil((t1 - t0) / 0.5)), 4)
	for montee in ([true] if voie_unique() else [true, false]):
		var x0: float = _x_porteur(montee)
		var dedans: float = -signf(x0)
		var d_in: float = minf(2.15, absf(x0))              # (voies serrées de la nacelle de service : poteau au milieu)
		if voie_unique():
			dedans = -cote_unique()            # (consoles du côté opposé à la suspente)
			d_in = 2.15
		var axe: Array = []
		for k in range(n + 1):
			var d: float = lerpf(t0, t1, float(k) / n)
			if not aval:
				d = L - d
			axe.append(Vector3(x0, _y_porteur_gare(d, montee) - y0, -d))
		for k in range(n):
			var pa: Vector3 = axe[k]
			var pb: Vector3 = axe[k + 1]
			for sx in ([0.0] if mono else [-1.0, 1.0]):
				var og: Vector3 = Vector3(sx * e2, -0.075, 0)
				RemonteeKit.poutre(g, pa + og, pb + og, 0.09, 0.09, "orange_sabot")
			for sj in [-1.0, 1.0]:
				var oj: Vector3 = Vector3(sj * xj, -0.44, 0)
				RemonteeKit.poutre(g, pa + oj, pb + oj, 0.04, 0.64, "peinture_anthracite")
			var ob: Vector3 = Vector3(dedans * (d_in - 0.25), -0.86, 0)
			RemonteeKit.poutre(g, pa + ob, pb + ob, 0.22, 0.30, "peinture_anthracite")
			if k % 3 == 1:
				var q: Vector3 = pa.lerp(pb, 0.5)
				RemonteeKit.galet(g, q + Vector3(0, -Y_TRACTEUR_TPH - 0.02 - 0.10, 0), 0.10)
				RemonteeKit.boite_en(g, Vector3(d_in - 0.25 + xj, 0.16, 0.20), q + Vector3(dedans * (d_in - 0.25 - xj) * 0.5, -0.84, 0), "peinture_anthracite")
		for kp in [0, int(round(n * (0.7 if long_int > 0.0 else 1.7 / (t1 - t0))))]:
			var c: Vector3 = axe[kp]
			var y_t: float = c.y + 1.9
			for dx in [-dedans * 2.15, dedans * d_in]:
				RemonteeKit.boite_en(g, Vector3(0.28, y_t, 0.28), Vector3(x0 + dx, y_t * 0.5, c.z), "peinture_anthracite")
			RemonteeKit.boite_en(g, Vector3(2.15 + d_in + 0.28, 0.30, 0.28), Vector3(x0 + dedans * (d_in - 2.15) * 0.5, y_t, c.z), "peinture_anthracite")


## Dessus des dalles de quai au-dessus du sol affiché : au même niveau, les deux surfaces clignotaient (banc_sols_gares).
const DESSUS_DALLE: float = 0.04


## Gares : quai de béton à hauteur du plancher des cabines, deux baies.
## Aval (photos) : bâtiment à bardage gris, passerelle et escalier, grand
## portique en A au-dessus des baies ; amont : quai ouvert, portique en
## treillis, tambours d'ancrage des porteurs inclinés, poste de vigie.
func _gare_tph(aval: bool) -> void:
	var g: Node3D = Node3D.new()
	g.name = "GareAval" if aval else "GareAmont"
	var L: float = longueur_h()
	g.position = Vector3(0, terrain(0.0 if aval else L), 0)
	_enfant(g)
	if quai_bati(aval):
		return                       # (tout est dans l'édifice de la station)
	if porte_a_faux(aval):
		_gare_porte_a_faux(g, aval)
		return
	if deux_etages():
		GareDeuxEtages.construire(self, g, aval)
		_sabots_nez(g, aval)
		MeshMerge.merge(g, [], "Gare")
		return
	var sg: float = 1.0 if aval else -1.0               # vers le fond de la gare
	var z0: float = 0.0 if aval else -L
	var hx: float = voie * 0.5 + 3.0
	var lq: float = 2.0 * D_QUAI + 2.0
	# quai : dalle de béton sur un remblai de neige damée jusqu'au terrain le
	# plus bas sous elle (il flottait sur la pente)
	var prof: float = _profondeur_quai(aval) + 0.6
	RemonteeKit.boite_en(g, Vector3(2.0 * hx, 0.5 + DESSUS_DALLE, lq), Vector3(0, -0.25 + DESSUS_DALLE * 0.5, z0 + sg * lq * 0.5), "beton")
	RemonteeKit.boite_en(g, Vector3(2.0 * hx + 1.0, prof, lq + 1.0), Vector3(0, -0.5 - prof * 0.5, z0 + sg * lq * 0.5), "neige_damee")
	for sx in [-1.0, 1.0]:
		RemonteeKit.boite_en(g, Vector3(0.06, 1.0, lq), Vector3(sx * hx, 0.5, z0 + sg * lq * 0.5), "galva_pylone")
	# gare déjà bâtie par la station (édifice : Aiguille du Midi…) : le quai seul, sans portique ni bâtiment en doublon
	var batie: String = String(reglage("gare_batie", ""))
	_sabots_nez(g, aval)
	if batie == "les_deux" or batie == ("aval" if aval else "amont"):
		MeshMerge.merge(g, [], "Gare")
		return
	# portique en A au-dessus des baies (il dévie porteurs et tracteur) ; ligne de service (nacelle) : gare réduite —
	# portique bas, petit local, tambours réduits (retour d'essai du 15/12/2026 « trop gros » ; cotes ESTIMÉES)
	var petit: bool = places_cabine() <= 6
	var kb: float = 0.4 if petit else 1.0
	var hp: float = H_CABLE_GARE + (2.5 if petit else 6.0)
	for sx in [-1.0, 1.0]:
		var xb: float = sx * voie * 0.5
		for sz in [-1.0, 1.0]:
			RemonteeKit.poutre(g, Vector3(xb + sx * 1.8, 0, z0 + sg * D_QUAI + sz * 3.5), Vector3(xb, hp, z0 + sg * D_QUAI), 0.30, 0.30, "galva_pylone")
		RemonteeKit.boite_en(g, Vector3(0.9, 0.9, 2.4), Vector3(xb, hp + 0.3, z0 + sg * D_QUAI), "galva_pylone")
		RemonteeKit.galet(g, Vector3(xb, H_CABLE_GARE - 0.45 - 0.25, z0 + sg * 1.0), 0.25)
	RemonteeKit.poutre(g, Vector3(-voie * 0.5, hp, z0 + sg * D_QUAI), Vector3(voie * 0.5, hp, z0 + sg * D_QUAI), 0.6, 0.5, "galva_pylone")
	if aval:
		# bâtiment à bardage gris derrière le quai, bandeau vitré, enseigne
		var zb: float = z0 + sg * (lq + 9.0)
		if petit:
			zb = z0 + sg * (lq + 3.0)
		RemonteeKit.boite_en(g, Vector3(2.0 * hx + 4.0 * kb, 12.0 * kb, 18.0 * kb), Vector3(0, (6.0 - 3.0) * kb, zb), "galva_pylone")
		RemonteeKit.boite_en(g, Vector3(2.0 * hx + 4.1 * kb, 1.6 * kb, 18.1 * kb), Vector3(0, 6.5 * kb, zb), "vitre_teintee")
		RemonteeKit.boite_en(g, Vector3(2.0 * hx + 4.6 * kb, 0.4, 18.6 * kb), Vector3(0, 9.2 * kb, zb), "peinture_anthracite")
		var lab: Label3D = Label3D.new()
		lab.text = nom_ligne.to_upper()        # (gare générique : celle du Fornet portait le nom de la Grande Motte)
		lab.font_size = 120
		lab.pixel_size = 0.004
		lab.modulate = Color(0.1, 0.12, 0.16)
		RemonteeKit.etiquette_peinte(lab)
		lab.outline_size = 0
		lab.position = Vector3(0, 8.4 * kb, zb + 9.06 * kb)
		if petit:
			lab.font_size = 60
		g.add_child(lab)
		# escalier d'accès sur le côté
		for k in range(10):
			RemonteeKit.boite_en(g, Vector3(2.0, 0.18, 0.35), Vector3(-hx - 1.2, -2.8 + k * 0.3, z0 + sg * (4.0 + k * 0.35)), "galva_pylone")
	else:
		# tambours d'ancrage des porteurs, inclinés, et poste de vigie
		var za: float = z0 + sg * (lq + 6.0)
		for sx in [-1.0, 1.0]:
			RemonteeKit.cylindre(g, 2.2 * kb, 2.2 * kb, 0.9 * kb, Transform3D(Basis(Vector3.RIGHT, 0.5), Vector3(sx * voie * 0.5, 1.6 * kb, za)), "peinture_anthracite", 32)
			RemonteeKit.cylindre(g, 0.4 * kb, 0.4 * kb, 1.0 * kb, Transform3D(Basis(Vector3.RIGHT, 0.5), Vector3(sx * voie * 0.5, 1.6 * kb, za)), "acier", 16)
		RemonteeKit.boite_en(g, Vector3(2.0 * hx, 1.2 + DESSUS_DALLE, 8.0), Vector3(0, -0.6 + DESSUS_DALLE * 0.5, za), "beton")
		RemonteeKit.boite_en(g, Vector3(3.0, 2.6, 3.0), Vector3(hx - 1.5, 1.3, z0 + sg * (lq - 2.0)), "galva_pylone")
		RemonteeKit.boite_en(g, Vector3(3.05, 0.8, 3.05), Vector3(hx - 1.5, 2.0, z0 + sg * (lq - 2.0)), "vitre_teintee")
	MeshMerge.merge(g, [], "Gare")


## Gare en porte-à-faux (porte_a_faux) : quais de béton de part et d'autre des deux baies, débordant de PAF_AVANCEE
## devant le nez au-dessus du vide, sur des consoles d'acier ; rien sous les baies (la cabine y monte dans la pente du
## câble) ; garde-corps au bord du vide et le long des baies, portillons devant les portes (_portillons_quai) ; massifs
## d'ancrage des porteurs et poulies de renvoi du tracteur derrière les cabines à quai. Ni remblai ni bâtiment : la
## gare elle-même est un édifice de la station (réglage « gare_batie »). Cotes ESTIMÉES.
const PAF_AVANCEE: float = 4.0


## Plan du quai en porte-à-faux, repère de la ligne (x, z = −d) : "dalles" (Rect2), "garde_corps" ([a, b] Vector2),
## "portes" ([x, z] des portillons).
func _plan_quai_paf(aval: bool) -> Dictionary:
	var L: float = longueur_h()
	var sg: float = 1.0 if aval else -1.0                  # vers le fond de la gare
	var z0: float = 0.0 if aval else -L
	var hx: float = voie * 0.5 + 3.0
	var lq: float = 2.0 * D_QUAI + 2.0
	var t_baie: float = _demi_caisse().y + 0.7             # fond des baies, derrière la cabine à quai
	var bw: float = demi_baie()
	var rg: float = bw + TphGrandeMotte.RETRAIT_BARRIERE
	var xb: Array = [minf(_x_brin(true), _x_brin(false)), maxf(_x_brin(true), _x_brin(false))]
	var z_av: float = z0 - sg * PAF_AVANCEE
	var z_fb: float = z0 + sg * t_baie
	var z_fd: float = z0 + sg * lq
	var rz := func(za: float, zb: float) -> Vector2:
		return Vector2(minf(za, zb), absf(zb - za))
	var dalles: Array = []
	var xs: Array = [-hx, float(xb[0]) - bw, float(xb[0]) + bw, float(xb[1]) - bw, float(xb[1]) + bw, hx]
	for k in range(0, xs.size(), 2):
		var r: Vector2 = rz.call(z_av, z_fb)
		dalles.append(Rect2(float(xs[k]), r.x, float(xs[k + 1]) - float(xs[k]), r.y))
	var r2: Vector2 = rz.call(z_fb, z_fd)
	dalles.append(Rect2(-hx, r2.x, 2.0 * hx, r2.y))
	var gc: Array = []
	var dp: float = TphGrandeMotte.DEMI_PORTE
	# bord du vide devant chaque dalle, côtés du quai
	for k2 in range(0, xs.size(), 2):
		gc.append([Vector2(float(xs[k2]), z_av), Vector2(float(xs[k2 + 1]), z_av)])
	# (réglage « quai_ouvert_amont » : quai qui communique avec celui de la gare voisine, pas de garde-corps de ce côté,
	# gauche ou droite en montant — les deux téléphériques du Sancy arrivent dans la même gare)
	var ouvert: String = "" if aval else String(reglage("quai_ouvert_amont", ""))
	for sx in [-1.0, 1.0]:
		if ouvert == ("gauche" if sx < 0.0 else "droite"):
			continue
		gc.append([Vector2(sx * hx, z_av), Vector2(sx * hx, z_fd)])
	var portes: Array = []
	for x in xb:
		# le long des baies (ouvertes devant les portes : portillons), et au fond des baies
		for s2 in [-1.0, 1.0]:
			var xg: float = float(x) + s2 * rg
			gc.append([Vector2(xg, z_av), Vector2(xg, z0 - sg * dp)])
			gc.append([Vector2(xg, z0 + sg * dp), Vector2(xg, z_fb)])
			portes.append([xg, z0])
		gc.append([Vector2(float(x) - bw, z_fb), Vector2(float(x) + bw, z_fb)])
	return {"dalles": dalles, "garde_corps": gc, "portes": portes, "z_avancee": z_av}


func _gare_porte_a_faux(g: Node3D, aval: bool) -> void:
	var L: float = longueur_h()
	var z_g: float = 0.0
	var PQ: Dictionary = _plan_quai_paf(aval)
	var sg: float = 1.0 if aval else -1.0
	for r in PQ["dalles"]:
		var rc: Rect2 = r
		RemonteeKit.boite_en(g, Vector3(rc.size.x, 0.5 + DESSUS_DALLE, rc.size.y), Vector3(rc.get_center().x, -0.25 + DESSUS_DALLE * 0.5, rc.get_center().y - z_g), "beton")
		# consoles d'acier sous la dalle, dans le sens de la ligne, plus hautes au fond qu'au bord du vide
		var n: int = maxi(2, int(rc.size.x / 3.0) + 1)
		for k in range(n):
			var x: float = rc.position.x + 0.3 + (rc.size.x - 0.6) * float(k) / float(n - 1)
			var za: float = rc.position.y
			var zb: float = rc.end.y
			var z_bord: float = za if sg > 0.0 else zb             # (bord côté ligne)
			var z_fond: float = zb if sg > 0.0 else za
			RemonteeKit.poutre(g, Vector3(x, -0.85, z_bord), Vector3(x, -1.9, z_fond), 0.25, 0.7, "peinture_anthracite")
	for e in PQ["garde_corps"]:
		var a: Vector2 = e[0]
		var b: Vector2 = e[1]
		if a.distance_to(b) < 0.05:
			continue
		for yy in [0.55, 1.1]:
			RemonteeKit.barre(g, Vector3(a.x, yy, a.y), Vector3(b.x, yy, b.y), 0.025, "galva", 6)
		var m: int = maxi(1, int(a.distance_to(b) / 2.0))
		for k2 in range(m + 1):
			var q: Vector2 = a.lerp(b, float(k2) / m)
			RemonteeKit.barre(g, Vector3(q.x, 0.0, q.y), Vector3(q.x, 1.1, q.y), 0.03, "galva", 6)
	# massifs d'ancrage des porteurs et poulies de renvoi du tracteur, dans la pente du câble
	var y0: float = terrain(0.0 if aval else L)
	for montee in [true, false]:
		var x0: float = _x_porteur(montee)
		var da: float = (-PAF_ANCRAGE) if aval else L + PAF_ANCRAGE
		var ya: float = _y_porteur_gare(da, montee) - y0
		if porteur_unique() and String(reglage("gare_batie", "")) != "":
			# (un seul porteur, qui continue hors de la gare vers sa tomme : un simple sabot d'acier, pas un massif de
			# béton pendu au-dessus du quai — retour d'utilisateur du 27/12/2026, Sancy)
			RemonteeKit.boite_en(g, Vector3(0.34, 0.45, 1.7), Vector3(x0, ya - 0.22, -(da - sg * 0.6)), "peinture_anthracite")
		else:
			RemonteeKit.boite_en(g, Vector3(1.6, 2.4, 3.0), Vector3(x0, ya - 1.2, -(da - sg * 1.5)), "beton")
		var dr: float = (-PAF_RENVOI - R_RENVOI_TPH) if aval else L + PAF_RENVOI + R_RENVOI_TPH
		var yr: float = _y_porteur_gare(dr, montee) - y0 - Y_TRACTEUR_TPH - 0.02 - R_RENVOI_TPH
		RemonteeKit.galet(g, Vector3(x0, yr, -dr), R_RENVOI_TPH)
	MeshMerge.merge(g, [], "Gare")


## Gares du Fornet (reportage RM.net, photos de 2017 ; cotes estimées d'après la voie de 8 m).
## Aval (1944 m, motrice et tensions) : quai à l'étage, au-dessus d'un rez-de-chaussée vitré à poteaux
## blancs sur socle de pierre (bar-restaurant) ; par voie, un portique de deux grands piliers gris reliés
## en tête, plate-forme et garde-corps au sommet ; une charpente noire inclinée ramène les porteurs vers
## les contrepoids ; grands tubes cintrés de part et d'autre ; balcons latéraux ; derrière, le bâtiment
## bardé anthracite de la machinerie, enseigne blanche côté route.
## Amont (2327 m, sur un éperon rocheux) : quai en porte-à-faux sur une structure de béton, tour de béton
## clair au fond, bâtiment bas bardé à côté (accolé à la gare du Vallon).
func _gare_fornet(aval: bool) -> void:
	var g: Node3D = Node3D.new()
	g.name = "GareAval" if aval else "GareAmont"
	var L: float = longueur_h()
	var y0: float = terrain(0.0 if aval else L)
	g.position = Vector3(0, y0, 0)
	_enfant(g)
	var sg: float = 1.0 if aval else -1.0               # vers le fond de la gare
	var z0: float = 0.0 if aval else -L
	var hx: float = voie * 0.5 + 3.0
	var lq: float = 2.0 * D_QUAI + 2.0
	var zq: float = z0 + sg * lq * 0.5
	var sol := func(x: float, z: float) -> float:
		return _sol(x, z) - y0
	# sol le plus bas sous l'emprise du quai (rez-de-chaussée ou voiles jusque-là)
	var bas: float = 0.0
	for xi in [-hx, 0.0, hx]:
		for k in range(5):
			bas = minf(bas, float(sol.call(float(xi), z0 + sg * lq * float(k) / 4.0)))
	bas = maxf(bas, -30.0) - 0.5
	var PQ: Dictionary = _plan_quai_fornet(aval)
	for r in PQ["dalles"]:
		var rc: Rect2 = r
		RemonteeKit.boite_en(g, Vector3(rc.size.x, 0.5 + DESSUS_DALLE, rc.size.y), Vector3(rc.get_center().x, -0.25 + DESSUS_DALLE * 0.5, rc.get_center().y), "beton")
	for e in PQ["garde_corps"]:
		_dessin_gc(g, e[0], e[1], 1.1, "peinture_gris")
	for e2 in PQ["barrieres"]:
		_dessin_gc(g, e2[0], e2[1], 1.2, "galva")
	if aval:
		# rez-de-chaussée : socle de pierre, poteaux blancs, vitrages, bandeau de bois sous le quai
		var h_rdc: float = maxf(-bas - 0.5, 3.2)
		var y_rdc: float = -0.5 - h_rdc
		RemonteeKit.boite_en(g, Vector3(2.0 * hx, 1.2, lq), Vector3(0, y_rdc + 0.6, zq), "pierre")
		RemonteeKit.boite_en(g, Vector3(2.0 * hx - 0.6, h_rdc - 1.4, lq - 0.6), Vector3(0, y_rdc + 1.2 + (h_rdc - 1.4) * 0.5, zq), "vitrage_sombre")
		for xp in [-hx + 0.3, -hx * 0.33, hx * 0.33, hx - 0.3]:
			# (tête des poteaux 6 cm sous le dessus du bandeau de bois : au même niveau dans les baies, les deux clignotaient)
			RemonteeKit.boite_en(g, Vector3(0.6, h_rdc - 0.065, 0.6), Vector3(xp, y_rdc + (h_rdc - 0.065) * 0.5, z0 + 0.3), "blanc_plaque")
		RemonteeKit.boite_en(g, Vector3(2.0 * hx + 0.4, 0.35, lq + 0.4), Vector3(0, -0.68, zq), "bois_fonce")
		# sabots des porteurs sur poteaux noirs à consoles grises (photos de la gare actuelle)
		await _sabots_fornet(g, true, y0, "peinture_gris", "peinture_anthracite")
		# (balcons latéraux et garde-corps : plan du quai)
		# bâtiment de la machinerie, bardé anthracite, derrière le quai
		var lb: float = 20.0
		var zb: float = z0 + lq + lb * 0.5
		var hb: float = 11.0
		# (traversé par le hall d'entrée, au droit de la porte de la façade arrière — _facade_fornet —, jusqu'au fond du
		# quai : retour d'utilisateur du 26/11/2026 : « pour rentrer prendre le TPH Fornet, il faut passer à travers les
		# murs du bâtiment » — le bâtiment plein fermait le fond du quai, les côtés ont leurs garde-corps)
		var wb: float = 2.0 * hx + 6.0
		var xe: float = wb * ENTREE_FORNET[0]
		var le: float = ENTREE_FORNET[1]
		var he: float = ENTREE_FORNET[2]
		var xa: float = xe - le * 0.5
		var xc: float = xe + le * 0.5
		RemonteeKit.boite_en(g, Vector3(xa + wb * 0.5, hb - bas, lb), Vector3((xa - wb * 0.5) * 0.5, bas + (hb - bas) * 0.5, zb), "peinture_anthracite")
		RemonteeKit.boite_en(g, Vector3(wb * 0.5 - xc, hb - bas, lb), Vector3((xc + wb * 0.5) * 0.5, bas + (hb - bas) * 0.5, zb), "peinture_anthracite")
		RemonteeKit.boite_en(g, Vector3(le, hb - he, lb), Vector3(xe, he + (hb - he) * 0.5, zb), "peinture_anthracite")
		RemonteeKit.boite_en(g, Vector3(le, -bas, lb), Vector3(xe, bas * 0.5, zb), "beton")
		# hall : plafond clair
		RemonteeKit.boite_en(g, Vector3(le - 0.02, 0.04, lb), Vector3(xe, he - 0.02, zb), "blanc_plaque")
		RemonteeKit.boite_en(g, Vector3(2.0 * hx + 6.2, 1.2, lb + 0.2), Vector3(0, bas + 0.6, zb), "pierre")
		RemonteeKit.boite_en(g, Vector3(2.0 * hx + 6.4, 0.3, lb + 0.4), Vector3(0, hb + 0.15, zb), "noir_mat")
		await _pause("téléphérique : gare")
		_facade_fornet(g, z0 + lq + lb, 2.0 * hx + 6.0, hb, float(sol.call(0.0, z0 + lq + lb + 3.0)))
		await _pause("téléphérique : façade")
	else:
		# quai en porte-à-faux : voiles de béton jusqu'au rocher, sous le fond du quai seulement
		for sx4 in [-1.0, 1.0]:
			var xv: float = sx4 * (hx - 0.4)
			var zf: float = z0 + sg * (lq - 2.0)
			var yb: float = float(sol.call(xv, zf)) - 0.5
			RemonteeKit.boite_en(g, Vector3(0.6, maxf(-yb, 0.5), 5.0), Vector3(xv, yb * 0.5 - 0.5, zf), "beton")
			# (rocher plus haut que le quai : la console reste sous la dalle, elle la traversait en biais)
			RemonteeKit.poutre(g, Vector3(xv, -0.6, z0 + sg * 1.0), Vector3(xv, minf(yb * 0.6, -0.6), zf - sg * 2.5), 0.5, 0.7, "beton")
		RemonteeKit.boite_en(g, Vector3(2.0 * hx, 1.2, lq), Vector3(0, -1.1, zq), "beton")
		# sabots des porteurs : poutres-caissons gris-bleu cintrées en porte-à-faux au-delà du quai (photos)
		await _sabots_fornet(g, false, y0, "bleu_ardoise", "bleu_ardoise")
		# tour de béton clair au fond, bâtiment bas bardé à côté
		var zt: float = z0 + sg * (lq + 4.0)
		var yt: float = minf(float(sol.call(0.0, zt)), 0.0) - 0.5
		RemonteeKit.boite_en(g, Vector3(9.0, 15.0 - yt, 8.0), Vector3(-2.0, yt + (15.0 - yt) * 0.5, zt), "crepi")
		RemonteeKit.boite_en(g, Vector3(9.2, 0.4, 8.2), Vector3(-2.0, 15.2, zt), "noir_mat")
		RemonteeKit.boite_en(g, Vector3(6.0, 1.6, 0.1), Vector3(-2.0, 11.0, zt - sg * 4.02), "vitrage_sombre")
		# bâtiment accolé (photos) : bardage de bois gris sur trois niveaux, fenêtres carrées à cadre clair,
		# toit plat à garde-corps rouges ; bande vitrée verticale sur la tour
		var hn: float = 10.0
		RemonteeKit.boite_en(g, Vector3(14.0, hn - yt, 10.0), Vector3(10.0, yt + (hn - yt) * 0.5, zt + sg * 1.0), "bois_grise")
		RemonteeKit.boite_en(g, Vector3(14.4, 0.3, 10.4), Vector3(10.0, hn + 0.15, zt + sg * 1.0), "noir_mat")
		var zfa: float = zt + sg * 1.0 - sg * 5.03
		for niv in range(3):
			var yn: float = 1.6 + niv * 3.0
			if yn < yt + 0.8:
				continue
			for kf in range(5):
				var xf2: float = 4.6 + kf * 2.7
				RemonteeKit.boite_en(g, Vector3(1.25, 1.35, 0.06), Vector3(xf2, yn, zfa), "blanc_plaque")
				RemonteeKit.boite_en(g, Vector3(1.0, 1.1, 0.08), Vector3(xf2, yn, zfa - sg * 0.01), "vitrage_sombre")
		for kr in range(8):
			var xr: float = 3.2 + kr * 1.95
			RemonteeKit.barre(g, Vector3(xr, hn + 0.3, zfa), Vector3(xr, hn + 1.3, zfa), 0.03, "cabine_rouge", 6)
		RemonteeKit.barre(g, Vector3(3.2, hn + 1.3, zfa), Vector3(16.8, hn + 1.3, zfa), 0.035, "cabine_rouge", 6)
		RemonteeKit.boite_en(g, Vector3(1.4, 12.0, 0.1), Vector3(-4.6, 7.0, zt - sg * 4.03), "vitrage_sombre")
		RemonteeKit.boite_en(g, Vector3(2.6, 0.9, 0.1), Vector3(-0.2, 13.2, zt - sg * 4.05), "noir_mat")
	MeshMerge.merge(g, [], "Gare")


## Plan du quai du Fornet, repère de la ligne (même règle que TphGrandeMotte.plan_quai ; retours d'utilisateur
## du 11/11/2026 sur les quais : trous, barrières des baies, portillons coulissants, pas de jour quai / cabine).
## u : distance au nez, vers le fond de la gare ; baies ajustées à la caisse depuis le nez jusque derrière la
## cabine à quai ; aval : balcons latéraux sur les 60 % avant ; le fond du quai reste ouvert (accès).
const SORTIE_FORNET_AMONT: float = 3.0


func _plan_quai_fornet(aval: bool) -> Dictionary:
	var L: float = longueur_h()
	var sg: float = 1.0 if aval else -1.0
	var z0: float = 0.0 if aval else -L
	var x0: float = absf(_x_brin(true))
	var W: float = voie * 0.5 + 3.0
	var lq: float = 2.0 * D_QUAI + 2.0
	var db: float = demi_baie()
	var bi: float = x0 - db
	var be: float = x0 + db
	var u_ar: float = D_QUAI + TphGrandeMotte.DEMI_CAISSE_LONG + 0.05
	var R := func(xa: float, xb: float, ua: float, ub: float) -> Rect2:
		var za: float = z0 + sg * ua
		var zb: float = z0 + sg * ub
		return Rect2(minf(xa, xb), minf(za, zb), absf(xb - xa), absf(zb - za))
	var V := func(x: float, u: float) -> Vector2:
		return Vector2(x, z0 + sg * u)
	var dalles: Array = [R.call(-W, W, u_ar, lq), R.call(-bi, bi, 0.0, u_ar)]
	var gc: Array = [[V.call(-bi, 0.0), V.call(bi, 0.0)]]
	var lbal: float = lq * 0.6
	for sx in [-1.0, 1.0]:
		dalles.append(R.call(sx * be, sx * W, 0.0, u_ar))
		if aval:
			dalles.append(R.call(sx * W, sx * (W + 2.4), 0.0, lbal))
			gc.append([V.call(sx * be, 0.0), V.call(sx * (W + 2.4), 0.0)])
			gc.append([V.call(sx * (W + 2.4), 0.0), V.call(sx * (W + 2.4), lbal)])
			gc.append([V.call(sx * W, lbal), V.call(sx * (W + 2.4), lbal)])
			gc.append([V.call(sx * W, lbal), V.call(sx * W, lq)])
		else:
			gc.append([V.call(sx * be, 0.0), V.call(sx * W, 0.0)])
			# sortie sur la neige des deux côtés, au fond du quai, vers la TCD du Vallon (retour d'utilisateur du
			# 12/11/2026 : « quand on arrive en haut, impossible d'aller au TCD Vallon »)
			gc.append([V.call(sx * W, 0.0), V.call(sx * W, lq - SORTIE_FORNET_AMONT)])
	var bar: Array = []
	var port: Array = []
	var dp: float = TphGrandeMotte.DEMI_PORTE
	for montee in [true, false]:
		var xv: float = _x_brin(montee)
		for sb in [-1.0, 1.0]:
			var xb: float = xv + sb * (db + TphGrandeMotte.RETRAIT_BARRIERE)
			# (portes des deux côtés de la cabine, 16/11/2026)
			bar.append([V.call(xb, 0.0), V.call(xb, D_QUAI - dp)])
			bar.append([V.call(xb, D_QUAI + dp), V.call(xb, u_ar)])
			port.append([xb, z0 + sg * D_QUAI])
		var ur: float = u_ar + TphGrandeMotte.RETRAIT_BARRIERE
		bar.append([V.call(xv - db - TphGrandeMotte.RETRAIT_BARRIERE, ur), V.call(xv + db + TphGrandeMotte.RETRAIT_BARRIERE, ur)])
	return {"dalles": dalles, "garde_corps": gc, "barrieres": bar, "portillons": port, "W": W, "lq": lq}


## Garde-corps d'un plan de quai (dessin) : deux lisses et des potelets, ou trois lisses (barrières de baie).
func _dessin_gc(g: Node3D, a: Vector2, b: Vector2, h: float, m: String) -> void:
	var pa: Vector3 = Vector3(a.x, 0, a.y)
	var pb: Vector3 = Vector3(b.x, 0, b.y)
	for yy in [h * 0.5, h]:
		RemonteeKit.barre(g, pa + Vector3(0, yy, 0), pb + Vector3(0, yy, 0), 0.03, m, 6)
	var n: int = maxi(1, int(pa.distance_to(pb) / 1.2))
	for k in range(n + 1):
		var q: Vector3 = pa.lerp(pb, float(k) / n)
		RemonteeKit.barre(g, q, q + Vector3(0, h, 0), 0.025, m, 6)


## Sabots de gare du Fornet (photos Commons ; retour d'utilisateur du 11/11/2026 : « design des supports de
## câble en gare pas bon ») : sous CHAQUE porteur, une poutre-caisson garnie d'un sabot orange où il repose ;
## plate dans la gare, elle se cintre au nez et suit les porteurs jusqu'au bout de l'arc (R_SABOT_GARE),
## en porte-à-faux au-dessus du vide. Les deux poutres d'une voie restent séparées par le vide où passe la
## tête de la suspente : chacune est tenue par l'extérieur, par des consoles sur deux poteaux, au nez et au
## fond du quai, que relie une traverse haute au-dessus du chariot.
func _sabots_fornet(g: Node3D, aval: bool, y0: float, m_poutre: String, m_poteau: String) -> void:
	await _sabots_tph(g, aval, y0, 0.0, _lq_tph(aval), m_poutre, m_poteau, true)


## Tracteur : 0,32 m sous les porteurs ; poulie de renvoi au fond du quai (rayon).
const Y_TRACTEUR_TPH: float = 0.32         # (0,45 avant le 19/11/2026 : « un peu plus haut », pris par l'attache du milieu)
const R_RENVOI_TPH: float = 0.30


## Du nez de gare au fond des rails des sabots.
func _lq_tph(aval: bool) -> float:
	if porte_a_faux(aval):
		return PAF_RENVOI
	if _modele_gares() == "grande_motte":
		return (TphGrandeMotte.Z_NEZ - 0.6) if aval else (TphGrandeMotte.L_BAIE + 1.0)
	return 2.0 * D_QUAI + 2.0


## Sabots des porteurs en gare (retours d'utilisateur du 11/11/2026 : « design des supports de câble en gare
## pas bon » ; « le support se fixe au droit du chariot […] sinon ça ne passe pas le pylône ») : sous chaque
## porteur une garniture (le porteur y repose) qui suit le câble du fond du quai au bout du sabot cintré, sur
## un caisson unique sous la paire de porteurs ; le côté EXTÉRIEUR reste libre pour le bras de suspente, le
## caisson est tenu par des consoles du côté intérieur, sur des poteaux reliés en tête au-dessus du chariot (au
## fond du quai, au nez, et au bout du sabot quand il s'avance hors de la gare). `z_g` : z de g dans le repère
## de la ligne ; `lq` : du nez au fond des rails ; `galet` : poulie de renvoi du tracteur au fond du quai.
func _sabots_tph(g: Node3D, aval: bool, y0: float, z_g: float, lq: float, m_poutre: String, m_poteau: String,
		galet: bool) -> void:
	var L: float = longueur_h()
	var e2: float = 0.0 if porteur_unique() else e_porteurs() * 0.5
	var hn: float = float(_h_nez[0 if aval else 1])
	var t_bout: float = 2.0 * hn + 0.3
	var h_p: float = 0.75                                   # hauteur du caisson
	var y_rail := func(t: float, montee: bool) -> float:
		var d: float = t if aval else L - t
		return (y_cable(clampf(d, 0.0, L), montee) if t > 0.0 else terrain(0.0 if aval else L) + H_CABLE_GARE) - y0
	var z_loc := func(t: float) -> float:
		return -(t if aval else L - t) - z_g
	for montee in [true, false]:
		var x0: float = _x_porteur(montee)
		var dedans: float = -signf(x0)                          # côté intérieur de la ligne
		var pts: Array = []
		for k in range(25):
			var t: float = lerpf(-lq, t_bout, float(k) / 24.0)
			pts.append(Vector3(x0, float(y_rail.call(t, montee)), float(z_loc.call(t))))
		for i in range(pts.size() - 1):
			var pa: Vector3 = pts[i]
			var pb: Vector3 = pts[i + 1]
			for side in [-1.0, 1.0]:
				var o: Vector3 = Vector3(side * e2, -0.10, 0)
				RemonteeKit.poutre(g, pa + o, pb + o, 0.13, 0.10, "orange_sabot")
			# deux joues, une sous chaque porteur : le tracteur file dans la fente entre elles, sur ses galets
			# (retour d'utilisateur du 12/11/2026 : un caisson plein l'avalait, « il passe au plafond »)
			for side3 in [-1.0, 1.0]:
				var oc: Vector3 = Vector3(side3 * e2, -0.15 - h_p * 0.5, 0)
				RemonteeKit.poutre(g, pa + oc, pb + oc, 0.24, h_p, m_poutre)
		# galets du tracteur dans la fente, axe d'une joue à l'autre ; entretoises dessous
		var t_g: float = -lq + 1.5
		while t_g < t_bout - 0.5:
			var yg: float = float(y_rail.call(t_g, montee)) - Y_TRACTEUR_TPH - 0.02 - 0.15
			var zg: float = float(z_loc.call(t_g))
			RemonteeKit.galet(g, Vector3(x0, yg, zg), 0.15)
			RemonteeKit.cylindre(g, 0.02, 0.02, 2.0 * e2, Transform3D(Basis(Vector3.FORWARD, PI * 0.5), Vector3(x0, yg, zg)), "acier_noir", 8)
			RemonteeKit.boite_en(g, Vector3(2.0 * e2 + 0.24, 0.10, 0.20), Vector3(x0, float(y_rail.call(t_g + 1.5, montee)) - 0.15 - h_p + 0.05, float(z_loc.call(t_g + 1.5))), m_poutre)
			t_g += 3.0
		# portiques : fond du quai, nez, bout du sabot s'il s'avance de plus de 4 m
		var ts: Array = [-(lq - 0.6), -0.6]
		if t_bout > 4.0:
			ts.append(t_bout - 0.4)
		for t2 in ts:
			var z: float = float(z_loc.call(t2))
			var yr: float = float(y_rail.call(t2, montee))
			var y_t: float = yr + 1.9                              # traverse haute, au-dessus du chariot
			for side2 in [-1.0, 1.0]:
				var xp: float = x0 + side2 * 2.15
				var yb: float = minf(0.0, _sol(xp, z + z_g) - y0) if t2 > 0.0 else 0.0
				RemonteeKit.boite_en(g, Vector3(0.55, y_t + 0.3 - yb, 0.55), Vector3(xp, (y_t + 0.3 + yb) * 0.5, z), m_poteau)
				if yb < -0.5:
					RemonteeKit.boite_en(g, Vector3(1.1, 0.5, 1.1), Vector3(xp, yb - 0.1, z), "beton")
			# console : du poteau intérieur au caisson
			var xpi: float = x0 + dedans * 2.15
			var xci: float = x0 + dedans * (e2 + 0.12)
			RemonteeKit.boite_en(g, Vector3(absf(xpi - xci), 0.45, 0.40), Vector3((xpi + xci) * 0.5, yr - 0.15 - h_p * 0.5, z), m_poutre)
			RemonteeKit.boite_en(g, Vector3(4.85, 0.50, 0.50), Vector3(x0, y_t, z), m_poutre)
		# poulie de renvoi du tracteur au fond du quai, derrière le chariot à quai : le tracteur arrive dessus et
		# plonge sous le quai (_cables_tph), elle est à sa hauteur (elle était au niveau du quai, sous lui)
		if galet and not (not aval and _modele_gares() == "grande_motte"):
			var yr2: float = float(y_rail.call(-lq, montee))
			RemonteeKit.galet(g, Vector3(x0, yr2 - Y_TRACTEUR_TPH - 0.02 - R_RENVOI_TPH, float(z_loc.call(-(lq + R_RENVOI_TPH)))), R_RENVOI_TPH)
		await _pause("téléphérique : sabots")


## Façade côté route de la gare aval du Fornet (photos de la gare actuelle, Wikimedia Commons) :
## bardage de planches noires, socle de pierre, grand vitrage derrière un treillis de mélèze en
## branches d'arbres, entrée en retrait à cadre de bois, enseigne blanche, pastille rouge de la
## station ; devant, barrières de rondins, lampadaire et mât.
## Entrée de la gare aval du Fornet : [centre en x (fraction de la largeur du bâtiment), largeur, hauteur] (m).
const ENTREE_FORNET: Array = [0.18, 5.6, 3.2]


func _facade_fornet(g: Node3D, zf: float, wf: float, hb: float, yr: float) -> void:
	var z: float = zf + 0.02
	var y0: float = yr + 1.2                       # au-dessus du socle de pierre
	var hv: float = 4.6
	var xg: float = -wf * 0.5 + 0.8
	var xd: float = wf * 0.5 - 0.8
	# planches horizontales du bardage, au-dessus du vitrage
	var yb: float = y0 + hv + 0.2
	while yb < hb - 0.2:
		RemonteeKit.boite_en(g, Vector3(wf + 0.02, 0.025, 0.04), Vector3(0, yb, z + 0.01), "noir_mat")
		yb += 0.32
	# entrée en retrait, cadre de bois doré : ouverte sur le hall qui traverse le bâtiment jusqu'au quai
	var xe: float = wf * ENTREE_FORNET[0]
	var le: float = ENTREE_FORNET[1]
	var he: float = ENTREE_FORNET[2]
	# vitrage de part et d'autre de l'entrée, et au-dessus
	var xa: float = xe - le * 0.5 - 0.35
	var xc: float = xe + le * 0.5 + 0.35
	RemonteeKit.boite_en(g, Vector3(xa - xg, hv, 0.08), Vector3((xg + xa) * 0.5, y0 + hv * 0.5, z + 0.02), "vitrage_sombre")
	RemonteeKit.boite_en(g, Vector3(xd - xc, hv, 0.08), Vector3((xc + xd) * 0.5, y0 + hv * 0.5, z + 0.02), "vitrage_sombre")
	var yh: float = maxf(yr, 0.0) + he + 0.35
	if y0 + hv > yh:
		RemonteeKit.boite_en(g, Vector3(xc - xa, y0 + hv - yh, 0.08), Vector3(xe, (yh + y0 + hv) * 0.5, z + 0.02), "vitrage_sombre")
	for sxe in [-1.0, 1.0]:
		RemonteeKit.boite_en(g, Vector3(0.35, he + 0.35, 0.9), Vector3(xe + sxe * (le * 0.5 + 0.17), yr + (he + 0.35) * 0.5, z + 0.45), "bois_meleze")
	RemonteeKit.boite_en(g, Vector3(le + 0.7, 0.35, 0.9), Vector3(xe, yr + he + 0.17, z + 0.45), "bois_meleze")
	# treillis : meneaux de mélèze et branches (motif fixe, tiré du sinus pour rester stable)
	var n_b: int = int((xd - xg) / 1.15)
	for k in range(n_b + 1):
		var x: float = xg + k * (xd - xg) / float(n_b)
		if absf(x - xe) < le * 0.5 + 0.3:
			continue
		RemonteeKit.boite_en(g, Vector3(0.10, hv, 0.10), Vector3(x, y0 + hv * 0.5, z + 0.10), "bois_meleze")
		if k == n_b:
			continue
		var xm: float = x + (xd - xg) / float(n_b) * 0.5
		if absf(xm - xe) < le * 0.5 + 0.5:
			continue
		var r1: float = sin(k * 12.9898) * 0.5
		var tronc_h: float = y0 + 1.2 + absf(r1)
		RemonteeKit.barre(g, Vector3(xm + r1 * 0.2, y0, z + 0.12), Vector3(xm, tronc_h, z + 0.12), 0.05, "bois_fonce", 5)
		for sb in [-1.0, 1.0]:
			var bx: float = xm + sb * (0.40 + 0.1 * r1)
			RemonteeKit.barre(g, Vector3(xm, tronc_h, z + 0.12), Vector3(bx, y0 + hv - 0.3 - 0.6 * absf(r1 + sb * 0.3), z + 0.12), 0.03, "bois_fonce", 5)
			RemonteeKit.barre(g, Vector3(xm + sb * 0.18, tronc_h + 0.9, z + 0.12), Vector3(xm + sb * 0.05, y0 + hv - 0.15, z + 0.12), 0.02, "bois_fonce", 5)
	# enseigne : texte blanc, pastille blanche à gauche, plaque rouge de la station à droite
	var ye: float = minf(y0 + hv + 1.4, hb - 1.0)
	var ens: MeshInstance3D = RemonteeKit.texte_fige(g, "Téléphérique du Fornet", 120, 0.0105, Color(0.96, 0.96, 0.96))
	ens.position = Vector3(0.6, ye, z + 0.08)
	ens.visibility_range_end = 300.0
	RemonteeKit.cylindre(g, 0.55, 0.55, 0.05, Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(-wf * 0.5 + 1.5, ye, z + 0.06)), "blanc_plaque", 20)
	RemonteeKit.boite_en(g, Vector3(1.3, 1.9, 0.08), Vector3(wf * 0.5 - 1.4, ye - 0.1, z + 0.06), "cabine_rouge")
	var vi: MeshInstance3D = RemonteeKit.texte_fige(g, "Val d'Isère", 60, 0.006, Color(0.97, 0.97, 0.97))
	vi.position = Vector3(wf * 0.5 - 1.4, ye - 0.5, z + 0.11)
	vi.visibility_range_end = 120.0
	# devant : barrières de rondins (deux rondins sur deux poteaux), lampadaire noir, mât blanc
	for kb in range(4):
		var xb: float = -wf * 0.5 + 2.5 + kb * (wf - 5.0) / 3.0
		var zb: float = z + 7.5 + 1.5 * sin(kb * 3.7)
		var yg: float = _sol(xb, zb) - g.position.y
		for yl in [0.25, 0.62]:
			RemonteeKit.cylindre(g, 0.17, 0.17, 2.6, Transform3D(Basis(Vector3.BACK, PI * 0.5), Vector3(xb, yg + yl, zb)), "bois_grise", 10)
		for sp in [-1.0, 1.0]:
			RemonteeKit.boite_en(g, Vector3(0.16, 0.95, 0.16), Vector3(xb + sp * 0.95, yg + 0.47, zb), "bois_fonce")
	var xl: float = wf * 0.5 + 1.5
	var yl2: float = _sol(xl, z + 2.0) - g.position.y
	RemonteeKit.barre(g, Vector3(xl, yl2, z + 2.0), Vector3(xl, yl2 + 5.0, z + 2.0), 0.07, "noir_mat", 8)
	RemonteeKit.boite_en(g, Vector3(0.40, 0.55, 0.40), Vector3(xl - 0.45, yl2 + 4.7, z + 2.0), "noir_mat")
	RemonteeKit.barre(g, Vector3(xl, yl2 + 5.0, z + 2.0), Vector3(xl - 0.45, yl2 + 5.0, z + 2.0), 0.03, "noir_mat", 6)
	var xm2: float = -wf * 0.1
	var ym: float = _sol(xm2, z + 3.0) - g.position.y
	RemonteeKit.barre(g, Vector3(xm2, ym, z + 3.0), Vector3(xm2, ym + 9.0, z + 3.0), 0.06, "blanc_plaque", 8)


## Gares de la Grande Motte (TphGrandeMotte, d'après les photos) : à l'aval,
## la tête en acier contre le bâtiment existant, le plancher de l'étage et
## l'escalier extérieur côté funiculaire ; à l'amont, la gare ouverte.
## Le profil place le quai (terrain(0), terrain(L)) à son niveau réel.
var emprise_batiment: PackedVector2Array = PackedVector2Array()   # coins (x, z) du bâtiment, repère de la ligne


## Bâtiment de la gare aval des téléphériques déduits, derrière la tête de la Grande Motte (à Tignes, celui de la
## gare du funiculaire) : bardage gris, bandeau vitré à hauteur du quai, toit plat sombre. Cotes ESTIMÉES.
func _batiment_aval_gm() -> void:
	# (pendant la construction, les pièces sont dans le chantier de la ligne)
	var parent: Node = _chantier if _chantier != null else self
	var g: Node3D = parent.get_node_or_null("GareAval") as Node3D
	if g == null:
		return
	var y_q: float = terrain(0.0)
	var hx: float = voie * 0.5 + 5.0
	var prof: float = 16.0
	var z_g: float = TphGrandeMotte.Z_NEZ
	# pied du bardage : sous le sol le plus bas de l'emprise, coins du fond compris (gare accrochée au bord d'un ressaut,
	# Planpraz : pris au milieu seulement, le fond du bâtiment restait en l'air au-dessus de la pente)
	var y_bas: float = INF
	for zb in [0.3, prof * 0.5, prof + 0.3]:
		y_bas = minf(y_bas, minf(_sol(-hx, z_g + zb), _sol(hx, z_g + zb)))
	y_bas -= y_q + 1.0
	var h: float = 5.0 - y_bas
	var bat: Node3D = Node3D.new()
	bat.name = "Batiment"
	g.add_child(bat)
	if GareTreillis.batiment(self, bat, GareTreillis.fiche(self, true), hx, prof, y_bas):
		MeshMerge.merge(bat, [], "Batiment")
		return
	RemonteeKit.boite_en(bat, Vector3(2.0 * hx, h, prof), Vector3(0.0, y_bas + h * 0.5, prof * 0.5 + 0.3), "peinture_gris")
	RemonteeKit.boite_en(bat, Vector3(2.0 * hx + 0.05, 1.6, prof + 0.05), Vector3(0.0, 1.6, prof * 0.5 + 0.3), "vitrage_sombre")
	RemonteeKit.boite_en(bat, Vector3(2.0 * hx + 0.6, 0.35, prof + 0.6), Vector3(0.0, 5.15, prof * 0.5 + 0.3), "peinture_anthracite")
	MeshMerge.merge(bat, [], "Batiment")


func _gares_grande_motte(aval: bool) -> void:
	var L: float = longueur_h()
	var g: Node3D = Node3D.new()
	g.name = "GareAval" if aval else "GareAmont"
	var y_q: float = terrain(0.0 if aval else L)
	# repère de la gare : z = 0 à la façade du bâtiment (aval), au nez (amont)
	var z_g: float = TphGrandeMotte.Z_NEZ if aval else -L
	g.position = Vector3(0, y_q, z_g)
	_enfant(g)
	var sol := func(x: float, z: float) -> float:
		return _sol(x, z + z_g) - y_q
	if aval:
		TphGrandeMotte.tete_aval(self, g, H_CABLE_GARE, sol)
		await _pause("téléphérique : gare")
		# plancher de l'étage dans le bâtiment, au niveau du quai
		if emprise_batiment.size() == 4:
			var c: Vector2 = Vector2.ZERO
			var emp: PackedVector2Array = PackedVector2Array()
			for v0 in emprise_batiment:
				emp.append(v0 - Vector2(0.0, z_g))      # repère de la gare
			for v in emp:
				c += v
			c /= 4.0
			var poly: PackedVector2Array = PackedVector2Array()
			for v2 in emp:
				poly.append(c + (v2 - c) * 0.96)
			var idx: PackedInt32Array = Geometry2D.triangulate_polygon(poly)
			var st: SurfaceTool = SurfaceTool.new()
			st.begin(Mesh.PRIMITIVE_TRIANGLES)
			for k in range(idx.size()):
				var q: Vector2 = poly[idx[k]]
				st.set_normal(Vector3.UP)
				st.add_vertex(Vector3(q.x, -0.02, q.y))
			var mi: MeshInstance3D = MeshInstance3D.new()
			mi.mesh = MeshMerge.valider(st)
			mi.material_override = RemonteeKit.mat("beton")
			g.add_child(mi)
			# (escalier d'entrée : grand escalier central de la façade, posé avec le bâtiment par GareAmont)
	else:
		_roues_renvoi = TphGrandeMotte.gare_amont(self, g, H_CABLE_GARE, sol, Y_TRACTEUR_TPH, R_RENVOI_TPH, _lq_tph(false))
	var bf: Dictionary = GareTreillis.fiche(self, aval)
	var m_sup: String = bf.get("matiere", "galva_pylone")
	await _sabots_tph(g, aval, y_q, z_g, _lq_tph(aval), m_sup, m_sup, true)
	if not bf.is_empty():
		GareTreillis.construire(self, g, bf, -TphGrandeMotte.Z_NEZ if aval else 0.0, 1.0 if aval else -1.0, H_CABLE_GARE, _lq_tph(aval), sol)
	# (en tranches : la gare d'un bloc, fusion comprise, faisait 13,5 ms sans fil, relevé du 10/11/2026)
	await _pause("téléphérique : gare")
	var tournent: Array = []
	for rw in _roues_renvoi:
		tournent.append(rw[0])
	await MeshMerge.merge_par_tranches(g, tournent, "Gare", false, _pause.bind("téléphérique : gare, fusion"))


## Roues de renvoi du tracteur en gare amont de la Grande Motte : [nœud, sens, x de la voie] ; elles tournent avec le
## tracteur (retour d'essai PC/PWA du 01/12/2026 : « les poulies de renvoi du câble tracteur en haut, il faut qu'elles
## tournent »).
var _roues_renvoi: Array = []


## Renvoi du tracteur de la voie x0 en gare amont de la Grande Motte (repère de la ligne) : TphGrandeMotte.renvoi_amont
## depuis le bout du support ; commun au câble (_renvoi_tracteur) et au dessin de la gare (roues).
func renvoi_gm(x0: float) -> Dictionary:
	var L: float = longueur_h()
	var lq: float = _lq_tph(false)
	var y_st: float = terrain(L)
	var p_arr: Vector3 = Vector3(x0, y_st + H_CABLE_GARE - Y_TRACTEUR_TPH, -(L + lq))
	var zb: float = p_arr.z - 2.0 * TphGrandeMotte.R_ROUE_RENVOI - 0.6
	# (sol le plus haut sous les DEUX roues du bas : chacune calée sur le sien, elles étaient à 25 cm d'écart et le
	# brin de retour en travers, entre elles, cassait au milieu — retour d'essai PWA du 03/12/2026, « pas dans l'axe »)
	return TphGrandeMotte.renvoi_amont(p_arr, maxf(_sol(x0, zb), _sol(-x0, zb)), -1.0, y_st)


## Profondeur du terrain le plus bas sous le quai (m sous la dalle).
func _profondeur_quai(aval: bool) -> float:
	var L: float = longueur_h()
	var y0: float = terrain(0.0 if aval else L)
	var sg: float = 1.0 if aval else -1.0
	var z0: float = 0.0 if aval else -L
	var hx: float = voie * 0.5 + 3.0
	var lq: float = 2.0 * D_QUAI + 2.0
	var bas: float = 0.0
	for xi in [-hx, 0.0, hx]:
		for k in range(5):
			var z: float = z0 + sg * lq * float(k) / 4.0
			bas = maxf(bas, y0 - _sol(float(xi), z))
	return clampf(bas, 1.0, 40.0)


func _collisions_tph() -> void:
	var corps: StaticBody3D = StaticBody3D.new()
	corps.name = "CollisionsLigne"
	corps.collision_layer = CollisionsJeu.COUCHE_DECOR
	corps.collision_mask = 0
	_enfant(corps)
	var L: float = longueur_h()
	var boite := func(taille: Vector3, centre: Vector3) -> void:
		var cs: CollisionShape3D = CollisionShape3D.new()
		var bx: BoxShape3D = BoxShape3D.new()
		bx.size = taille
		cs.shape = bx
		cs.position = centre
		corps.add_child(cs)
	var hx: float = voie * 0.5 + 3.0
	var lq: float = 2.0 * D_QUAI + 2.0
	for aval in [true, false]:
		var sg: float = 1.0 if aval else -1.0
		var z0: float = 0.0 if aval else -L
		var y0: float = terrain(0.0 if aval else L)
		if quai_bati(aval):
			continue
		if gare_aval_existante:
			_collisions_grande_motte(corps, aval)
			continue
		if deux_etages() and not porte_a_faux(aval):
			GareDeuxEtages.collisions(self, corps, aval)
			continue
		if porte_a_faux(aval) and not gare_aval_existante:
			var PP: Dictionary = _plan_quai_paf(aval)
			for r3 in PP["dalles"]:
				var rc3: Rect2 = r3
				boite.call(Vector3(rc3.size.x, 0.5, rc3.size.y), Vector3(rc3.get_center().x, y0 - 0.25, rc3.get_center().y))
			for e3 in PP["garde_corps"]:
				var a3: Vector2 = e3[0]
				var b3: Vector2 = e3[1]
				var u3: Vector2 = b3 - a3
				if u3.length() < 0.05:
					continue
				var cs3: CollisionShape3D = CollisionShape3D.new()
				var bx3: BoxShape3D = BoxShape3D.new()
				bx3.size = Vector3(0.12, 1.3, u3.length() + 0.1)
				cs3.shape = bx3
				cs3.transform = Transform3D(Basis(Vector3.UP, atan2(u3.x, u3.y)), Vector3((a3.x + b3.x) * 0.5, y0 + 0.65, (a3.y + b3.y) * 0.5))
				corps.add_child(cs3)
			continue
		if _modele_gares() == "fornet":
			var PQ: Dictionary = _plan_quai_fornet(aval)
			for r in PQ["dalles"]:
				var rc: Rect2 = r
				boite.call(Vector3(rc.size.x, 0.4, rc.size.y), Vector3(rc.get_center().x, y0 - 0.2, rc.get_center().y))
			# (pas de sol sous les baies — retour d'utilisateur du 16/11/2026 : « il n'y a pas de sol sous la baie où est la
			# cabine en gare, sinon ça va toucher quand elle va rentrer » : le vide est gardé par les barrières et les
			# portillons, comme à la Grande Motte)
			for e in PQ["garde_corps"] + PQ["barrieres"]:
				var a2: Vector2 = e[0]
				var b2: Vector2 = e[1]
				var u2: Vector2 = b2 - a2
				if u2.length() < 0.05:
					continue
				var cs2: CollisionShape3D = CollisionShape3D.new()
				var bx2: BoxShape3D = BoxShape3D.new()
				bx2.size = Vector3(0.12, 1.3, u2.length() + 0.1)
				cs2.shape = bx2
				cs2.transform = Transform3D(Basis(Vector3.UP, atan2(u2.x, u2.y)), Vector3((a2.x + b2.x) * 0.5, y0 + 0.65, (a2.y + b2.y) * 0.5))
				corps.add_child(cs2)
			continue
		boite.call(Vector3(2.0 * hx, 6.0, lq), Vector3(0, y0 - 3.0, z0 + sg * lq * 0.5))
	for i in range(pylones.size()):
		var d: float = float(pylones[i]["d"])
		if String(reglage("pylones", "")) == "portiques":
			# portique bas (PyloneTreillis._construire_portique) : ses deux poteaux et leurs massifs, au sol de chacun ; rien
			# au milieu, où passent les nacelles (un bloc plein de 4 m y arrêtait le marcheur sans rien de visible)
			for sx in [-1.0, 1.0]:
				var xp: float = sx * (voie * 0.5 + 1.8)
				var y_p: float = _sol(xp, -d)
				var y_h: float = maxf(y_cable(d) + 1.1, y_p + 1.0)
				boite.call(Vector3(0.4, y_h - y_p, 0.4), Vector3(xp, (y_h + y_p) * 0.5, -d))
				boite.call(Vector3(1.2, 1.0, 1.2), Vector3(xp, y_p - 0.2, -d))
			continue
		var t: float = terrain(d)
		var h: float = _tetes[i] - t - 3.0
		boite.call(Vector3(clampf(h * 0.22, 4.0, 12.0), h, clampf(h * 0.22, 4.0, 12.0) * 0.6), Vector3(0, t + h * 0.5, -d))


## Collisions des gares de la Grande Motte : quais (bandes), plancher de
## l'étage, rampes à la place des escaliers.
func _collisions_grande_motte(corps: StaticBody3D, aval: bool) -> void:
	var L: float = longueur_h()
	var y_q: float = terrain(0.0 if aval else L)
	var z_g: float = TphGrandeMotte.Z_NEZ if aval else -L
	var boite := func(taille: Vector3, centre: Vector3, b: Basis = Basis.IDENTITY) -> void:
		var cs: CollisionShape3D = CollisionShape3D.new()
		var bx: BoxShape3D = BoxShape3D.new()
		bx.size = taille
		cs.shape = bx
		cs.transform = Transform3D(b, centre + Vector3(0, y_q, z_g))
		corps.add_child(cs)
	# quai d'après son plan (TphGrandeMotte.plan_quai, le même que le dessin) : dalles, garde-corps et
	# barrières de baie en murs de 1,3 m, rampes des escaliers avec leur garde-corps extérieur
	var P: Dictionary = TphGrandeMotte.plan_quai(aval, [_x_brin(true), _x_brin(false)] if _x_brin(true) < 0.0 else [_x_brin(false), _x_brin(true)],
		(-TphGrandeMotte.Z_NEZ + D_QUAI) if aval else -D_QUAI, demi_baie())
	for r in P["dalles"]:
		var rc: Rect2 = r
		boite.call(Vector3(rc.size.x, 0.4, rc.size.y), Vector3(rc.get_center().x, -0.2, rc.get_center().y))
	for e in P["garde_corps"] + P["barrieres"]:
		var a2: Vector2 = e[0]
		var b2: Vector2 = e[1]
		var u2: Vector2 = b2 - a2
		if u2.length() < 0.05:
			continue
		var m2: Vector2 = (a2 + b2) * 0.5
		boite.call(Vector3(0.12, 1.3, u2.length() + 0.1), Vector3(m2.x, 0.65, m2.y), Basis(Vector3.UP, atan2(u2.x, u2.y)))
	for es in P["escaliers"]:
		var x_e: float = es[0]
		var z_h: float = es[1]
		var sens: float = es[2]
		var z_b: float = z_h + sens * 9.0
		var y_b: float = _sol(x_e, z_b + z_g) - y_q
		var pente: float = atan2(-y_b, 9.0)
		var b_r: Basis = Basis(Vector3.RIGHT, pente * sens)     # (+z vers le bas si l'escalier descend vers +z)
		boite.call(Vector3(1.4, 0.2, sqrt(81.0 + y_b * y_b)), Vector3(x_e, y_b * 0.5 - 0.1, (z_h + z_b) * 0.5), b_r)
		var x_ext: float = x_e + signf(x_e) * 0.75
		boite.call(Vector3(0.12, 1.3, sqrt(81.0 + y_b * y_b)), Vector3(x_ext, y_b * 0.5 + 0.55, (z_h + z_b) * 0.5), b_r)
		# garde-corps côté quai aussi (retour d'utilisateur du 16/11/2026 : « des rambardes et des garde-fous un peu partout » —
		# sous le niveau du quai, ce côté de l'escalier était ouvert : on glissait sous le plancher)
		var x_int: float = x_e - signf(x_e) * 0.75
		boite.call(Vector3(0.12, 1.3, sqrt(81.0 + y_b * y_b)), Vector3(x_int, y_b * 0.5 + 0.55, (z_h + z_b) * 0.5), b_r)
	if aval:
		if emprise_batiment.size() == 4:
			var emp: PackedVector2Array = PackedVector2Array()
			for v0 in emprise_batiment:
				emp.append(v0 - Vector2(0.0, z_g))
			var c: Vector2 = Vector2.ZERO
			for v in emp:
				c += v
			c /= 4.0
			var a: Vector2 = emp[2]
			var b2: Vector2 = emp[3]
			var m: Vector2 = (a + b2) * 0.5
			var dehors: Vector2 = (m - c).normalized()
			var long_b: float = (emp[1] - emp[2]).length()
			var larg_b: float = (emp[0] - emp[1]).length()
			var rot: Basis = Basis(Vector3.UP, atan2(dehors.x, dehors.y))
			boite.call(Vector3(larg_b + 0.2, 0.4, long_b + 0.2), Vector3(c.x, -0.2, c.y), rot)
			# murs du bâtiment : les deux côtés, et la façade de la porte hors de son ouverture (on sortait du
			# plancher par le côté et l'on tombait de 9 m)
			var mur := func(a3: Vector2, b3: Vector2) -> void:
				var u3: Vector2 = b3 - a3
				var r3: Basis = Basis(Vector3.UP, atan2(u3.x, u3.y))
				var m3: Vector2 = (a3 + b3) * 0.5
				boite.call(Vector3(0.25, 2.6, u3.length()), Vector3(m3.x, 1.3, m3.y), r3)
			mur.call(emp[1], emp[2])
			mur.call(emp[3], emp[0])
			var dir_p: Vector2 = (emp[3] - emp[2]).normalized()
			mur.call(emp[2], m - dir_p * 0.9)
			mur.call(m + dir_p * 0.9, emp[3])
			# grand escalier central de la façade d'entrée (GareAmont._telepherique) : palier de 2 m devant la
			# porte, puis 31 marches de 0,178 × 0,29 m jusqu'au sol du bâtiment
			var rot_e: Basis = Basis(Vector3.UP, atan2(dehors.x, dehors.y))
			var palier: Vector2 = m + dehors * 1.0
			boite.call(Vector3(4.2, 0.2, 2.0), Vector3(palier.x, -0.1, palier.y), rot_e)
			var h_e: float = TphGrandeMotte.H_QUAI_AVAL
			var run: float = 0.29 * ceilf(h_e / 0.178)
			var cen: Vector2 = m + dehors * (2.0 + run * 0.5)
			var pente: float = atan2(h_e, run)
			boite.call(Vector3(4.0, 0.2, sqrt(run * run + h_e * h_e)), Vector3(cen.x, -h_e * 0.5 - 0.1, cen.y), rot_e * Basis(Vector3.RIGHT, pente))



## Forces du moment (LigneRemontee.puissance_kw) : chaque cabine, avec ses passagers, sur la pente du câble où elle est
## (l'une retient, l'autre pousse) ; frottements des chariots, des cavaliers et des poulies : 15 % de la retenue d'une
## cabine pleine (ESTIMÉ, comme avant) ; masse : cabines et câble tracteur (2,5 kg/m ESTIMÉ, une boucle).
func forces_ligne() -> Array:
	var L: float = longueur_h()
	var dh: float = absf(terrain(L) - terrain(0.0))
	var f_g: float = 0.0
	var m: float = 2.0 * L * 2.5
	for i in range(mini(_vehicules.size(), 2)):
		var d: float = clampf(float(_vehicules[i][1]), 2.0, L - 2.0)
		var montee: bool = i == 0
		var p: float = (y_cable(d + 2.0, montee) - y_cable(d - 2.0, montee)) * 0.25
		var va: float = _sens if montee else -_sens
		f_g += masse_cabine(i) * 9.81 * p / sqrt(1.0 + p * p) * va
		m += masse_cabine(i)
	return [f_g, 0.15 * (masse_vehicule() + OccupationRemontees.PAX_KG * places_vehicule()) * 9.81 * dh / sqrt(L * L + dh * dh), m]


func pente_locale(i: int, _p: Vector3) -> float:
	if i < 0 or i >= _vehicules.size():
		return NAN
	var d: float = clampf(float(_vehicules[i][1]), 2.0, longueur_h() - 2.0)
	return (y_cable(d + 2.0, i == 0) - y_cable(d - 2.0, i == 0)) * 0.25


## INVERSER du pupitre (demande du 01/01/2027) : cabines arrêtées en ligne, elles repartent d'où elles viennent.
## Refus, "" si fait.
func inverser_sens() -> String:
	var en: bool = ExploitationRemontee.lang_pc == "en"
	if absf(_v) > 0.01:
		return "Stop first" if en else "Inverser : à l'arrêt seulement"
	if _phase == "quai":
		return "Already at the platform" if en else "Inverser : en ligne seulement (à quai, le sens est imposé)"
	_sens = -_sens
	return ""


## Vitesse du câble tracteur (m/s) vers l'amont, sur le brin du côté `cote` (signe de x dans le repère de la ligne ;
## 0 : la voie de la cabine 0) : > 0 quand la cabine de cette voie monte, l'autre brin va à −v (machinerie des gares
## bâties, machinerie_gare.gd : ω d'une poulie = v / rayon).
func vitesse_cable(cote: float = 0.0) -> float:
	return _v if cote == 0.0 or signf(cote) == signf(_x_brin(true)) else -_v


## Longueur de câble (m) que la ligne appelle à l'instant, comptée depuis le repos (cabines à quai) — ce que rend ou
## reprend un contrepoids (machinerie_gare.gd).
##   « porteur » (voie du côté `cote`, signe de x dans le repère de la ligne ; 0 : celle de la cabine 0) : il est tenu à tension horizontale constante H
##   (tension_h : c'est la loi du câble dessiné, _fleche) ; la cabine, charge ponctuelle P en a de sa portée l (b = l − a,
##   corde inclinée de β), creuse le câble, qui s'allonge dans la portée de
##       ΔL = cos³β · P · a · b · (P + q·l) / (2 · l · H²),  q = w / cos β poids du câble par mètre horizontal
##   (longueur ∫√(1 + y'²) au second ordre de la flèche, effort tranchant de la poutre équivalente : terme propre
##   P²ab/l et terme croisé avec le poids réparti q·P·a·b) ; nulle cabine à quai ou sur un appui.
##   « tracteur » : allongement élastique des deux brins moteurs (_rebond : écarts _u des cabines à leur place rigide).
func appel_cable(brin: String, cote: float = 0.0) -> float:
	if brin == "tracteur":
		var s_m: float = -1.0 if _motrice_amont() else 1.0
		return s_m * (float(_u[0]) + float(_u[1]))
	var montee: bool = cote == 0.0 or signf(cote) == signf(_x_brin(true))
	var i: int = 0 if montee else 1
	if i >= _vehicules.size() or _n_appuis < 2 or porteurs_ancres():
		return 0.0                          # (porteurs ancrés : aucun contrepoids ne bouge)
	var d: float = _vehicules[i][1]
	if d <= _appuis[0] or d >= _appuis[_n_appuis - 1]:
		return 0.0
	var ip: int = _portee_de(d)
	if ip < 0:
		return 0.0
	var x1: float = _appuis[ip]
	var x2: float = _appuis[ip + 1]
	var l: float = maxf(x2 - x1, 1.0)
	var dy: float = y_cable(x2, montee) - y_cable(x1, montee)
	var cb: float = l / sqrt(l * l + dy * dy)
	var h_t: float = maxf(tension_h(), 1.0)
	var q: float = h_t / maxf(_a_montee if montee else _a_descente, 1.0) / cb
	var p: float = poids_cabine(i)
	return cb * cb * cb * p * (d - x1) * (x2 - d) * (p + q * l) / (2.0 * l * h_t * h_t)


## Pupitre (ExploitationRemontee) : positions relatives des deux cabines, vitesses, à quai, sens, portes.
func etat_va_et_vient() -> Dictionary:
	var L: float = maxf(longueur_h(), 1.0)
	var aq: bool = _phase == "quai"
	var po: String = "ouvertes" if has_method("portes_ouvertes") and bool(call("portes_ouvertes")) else "fermees"
	return {"pos": [snappedf(clampf(_s / L, 0.0, 1.0), 0.001), snappedf(clampf(_s_cab1 / L, 0.0, 1.0), 0.001) if is_finite(_s_cab1) else 0.0],
		"v": [snappedf(_v, 0.01), snappedf(-_v, 0.01)], "quai": [aq, aq], "sens": int(_sens), "portes": [po, po]}
