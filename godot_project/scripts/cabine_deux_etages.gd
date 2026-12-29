class_name CabineDeuxEtages
extends RefCounted
## Cabine de téléphérique à deux niveaux (réglage de ligne « cabine » : "deux_etages") : deux planchers superposés
## dans une même caisse haute, vitrée aux deux niveaux, une porte coulissante par niveau et par côté, le tout sous le
## chariot et la suspente d'un grand va-et-vient.
##
## Cotes : aucune cote publiée de ces caisses n'a été trouvée (fiche du constructeur et encyclopédie lues le
## 24/12/2026). ESTIMÉ : chaque niveau reprend l'emprise de la caisse de 115 places du moteur (3,04 × 5,60 m, soit
## 17 m² ; 100 personnes par niveau à 0,17 m² par personne, la densité de cette caisse) ; les deux niveaux sont à
## H_ETAGE l'un de l'autre (2,47 m sous plafond en bas, 2,50 m en haut), caisse de 5,32 m de haut hors tout.
## Masse : le poids d'une cabine en charge est donné à 29 000 daN (fiche citée par un moteur de recherche, page non
## lue à la source) ; 200 personnes de 80 kg retirées, il reste 13 600 kg pour la caisse, la suspente et le chariot.

## Du plancher bas au plancher haut (m). ESTIMÉ.
const H_ETAGE: float = 2.62
## Caisse, suspente et chariot à vide (kg) : voir l'en-tête.
const MASSE_VIDE: float = 13600.0
## Galets par porteur : 29 t sur 40 galets, 0,72 t par galet (0,57 t pour la caisse de 115 places sur ses 24 galets).
## ESTIMÉ.
const GALETS_PAR_PORTEUR: int = 20


## Plancher d'un niveau (0 : bas, 1 : haut) dans le repère du véhicule (origine sur le porteur).
static func y_plancher(niveau: int) -> float:
	var y_haut: float = -VehiculeRemontee.H_SUSP_TPH - 0.08 - 2.70 + 0.12
	return y_haut if niveau >= 1 else y_haut - H_ETAGE


## Hauteur du porteur au-dessus du quai bas, la cabine à quai.
static func h_cable_gare() -> float:
	return -y_plancher(0)


## Niveau dont le plancher est le plus proche de la hauteur `y` (repère du véhicule) d'un marcheur.
static func niveau_de(y: float) -> int:
	return 1 if y > y_plancher(0) + H_ETAGE * 0.6 else 0


## Niveau bas, sous la caisse `cab` déjà dessinée (le niveau haut) : même coque et même vitrage (`mailles` de
## VehiculeRemontee._maillage_cabine), ses deux portes coulissantes de chaque côté, son aménagement.
static func ajouter_niveau_bas(v: VehiculeRemontee, cab: Node3D, mailles: Dictionary) -> void:
	var bas: Node3D = Node3D.new()
	bas.name = "NiveauBas"
	bas.position = Vector3(0, -H_ETAGE, 0)
	cab.add_child(bas)
	for cle in ["coque", "vitres"]:
		var mc: MeshInstance3D = MeshInstance3D.new()
		mc.mesh = mailles[cle]
		bas.add_child(mc)
	var p0: Vector3 = Vector3(0, -H_ETAGE, 0)
	for sz in [-1.0, 1.0]:
		for sx in [1.0, -1.0]:
			var vt: Node3D = Node3D.new()
			vt.name = "VantailBas"
			vt.transform = Transform3D(Basis.IDENTITY.scaled(Vector3(sx, 1, 1)), p0)
			cab.add_child(vt)
			for cle2 in ["porte_coque", "porte_vitre"]:
				var m2: MeshInstance3D = MeshInstance3D.new()
				m2.mesh = mailles[cle2 + ("_p" if sz > 0 else "_m")]
				vt.add_child(m2)
			v._portes.append([vt, p0, Vector3(sx * 0.06, 0, sz * 0.75)])
	# (entre les deux niveaux, la jupe du niveau haut se resserre sur le toit du niveau bas : joint creux tout autour ;
	# une ceinture pleine à cet endroit faisait un plafond noir au niveau bas, capture du 24/12/2026)
	# aménagement du niveau bas (celui du niveau haut, sans le pupitre du cabinier ni la trappe de toit) : tapis,
	# mains courantes sous les vitres, plinthes, plafonnier, barres de maintien au plafond et colonnes
	var H: float = 2.70
	var yp: float = -H + 0.12
	RemonteeKit.boite_en(bas, Vector3(2.85, 0.05, 5.4), Vector3(0, yp + 0.01, 0), "tapis_fonce")
	var xi: float = 1.38
	var zi: float = 2.62
	var yh: float = yp + 1.0
	var zb: float = 0.95
	for s in [-1.0, 1.0]:
		for tr in [[-zi + 0.45, -zb], [zb, zi - 0.45]]:
			RemonteeKit.barre(bas, Vector3(s * xi, yh, tr[0]), Vector3(s * xi, yh, tr[1]), 0.022, "acier", 6)
			var zp0: float = -zi + 0.05 if float(tr[0]) < -zi + 1.0 else float(tr[0])
			var zp1: float = zi - 0.05 if float(tr[1]) > zi - 1.0 else float(tr[1])
			RemonteeKit.boite_en(bas, Vector3(0.03, 0.16, zp1 - zp0), Vector3(s * (xi + 0.06), yp + 0.09, (zp0 + zp1) * 0.5), "peinture_anthracite")
		RemonteeKit.barre(bas, Vector3(-xi + 0.45, yh, s * zi), Vector3(xi - 0.45, yh, s * zi), 0.022, "acier", 6)
		RemonteeKit.boite_en(bas, Vector3(2.8, 0.16, 0.03), Vector3(0, yp + 0.09, s * (zi + 0.10)), "peinture_anthracite")
		# montants du vitrage, comme au niveau haut
		for xm in [-0.5, 0.5]:
			RemonteeKit.boite_en(bas, Vector3(0.06, 1.35, 0.04), Vector3(xm, -0.95, s * 2.80), "cabine_blanche")
		for k2 in [-2, -1, 1, 2]:
			RemonteeKit.boite_en(bas, Vector3(0.04, 1.35, 0.06), Vector3(s * 1.52, -0.95, k2 * 0.95), "cabine_blanche")
	RemonteeKit.boite_en(bas, Vector3(0.25, 0.04, 4.6), Vector3(0, -0.30, 0), "blanc_plaque")
	for k in range(5):
		var z: float = -1.8 + k * 0.9
		RemonteeKit.barre(bas, Vector3(-1.2, -0.45, z), Vector3(1.2, -0.45, z), 0.02, "acier", 6)
	for z_col in [-1.9, -1.25, 1.25, 1.9]:
		RemonteeKit.barre(bas, Vector3(0, yp, z_col), Vector3(0, -0.45, z_col), 0.025, "acier", 6)


## Places debout des deux niveaux, d'après celles du niveau haut (`haut` : [[transformée, assis]…]) : un passager en
## haut, un en bas, tour à tour — la cabine se remplit aux deux niveaux à la fois.
static func places(haut: Array) -> Array:
	var out: Array = []
	for e in haut:
		var t: Transform3D = e[0]
		out.append([t, false])
		out.append([Transform3D(t.basis, t.origin - Vector3(0, H_ETAGE, 0)), false])
	return out


## Formes de collision du niveau bas, ajoutées à celles de la caisse (le niveau haut) : plancher, parois de bout,
## parois des portes (coupées portes ouvertes). `lx`, `lz` : emprise ; `dl` : demi-largeur aux parois.
static func formes_bas(lx: float, lz: float, dl: float) -> Array:
	var yb: float = y_plancher(0)
	return [
		[Vector3(lx, 0.15, lz), Vector3(0, yb - 0.075, 0), false],
		[Vector3(lx, 2.47, 0.06), Vector3(0, yb + 1.235, -lz * 0.5 + 0.01), false],
		[Vector3(lx, 2.47, 0.06), Vector3(0, yb + 1.235, lz * 0.5 - 0.01), false],
		[Vector3(0.06, 2.47, lz), Vector3(-dl, yb + 1.235, 0), true],
		[Vector3(0.06, 2.47, lz), Vector3(dl, yb + 1.235, 0), true],
	]
