class_name DegagementLignes
extends RefCounted
## Arbres relevés (ReliefForet) et passage des véhicules : la hauteur de végétation est mesurée, celle de nos câbles est
## calculée (flèche, pylônes estimés), et un second arbre est semé près de chaque grand. Aucun ne doit entrer dans le
## volume balayé par les véhicules : bande de la voie plus le véhicule et sa marge, au-dessus du plancher moins une garde.
## Et le lidar prend les CÂBLES pour de la végétation : rangées de sapins de 20 à 40 m tout le long des voies d'une ligne
## haute (Prodains, 28/12/2026 : 1 222 mètres de câble lus ainsi, outils/cables_lidar.py). Un arbre sous une voie dont la
## cime est à la hauteur du câble — ou du tracteur, plus bas — est un câble : ôté, avec son second.

const GARDE: float = 1.0                   # m sous le véhicule (ESTIMÉ)
const BALANCE: float = 0.20                # rad : balancement en travers admis dans le gabarit (ESTIMÉ)
const PRES: float = 6.0                    # m : cime et câble confondus (ESTIMÉ)
const TRACTEUR: float = 25.0               # m : le tracteur pend jusque-là sous les porteurs (3S, téléphérique — ESTIMÉ)
const FANTOME_MINI: float = 12.0           # m : plus bas, on ne distingue pas un câble d'un arbre
const PAS: float = 10.0                    # m : câble échantillonné le long de la ligne


## Demi-largeur balayée de part et d'autre de chaque brin.
static func demi_vehicule(fam: String) -> float:
	if fam.begins_with("perche"):
		return 0.8
	return {"cabine_3s": 2.0, "cabine_tph": 2.2, "cabine_funitel": 1.6}.get(fam, 1.3)


## Câble (ou porteur) sous un véhicule chargé, le plus bas des deux voies, en d.
static func _y_charge(lg: Node3D, d: float, poids: float) -> float:
	if lg.has_method("_y_chariot"):
		return minf(lg._y_chariot(d, true), lg._y_chariot(d, false))
	if poids <= 0.0:
		return minf(lg._y_chainette(d, true), lg._y_chainette(d, false))
	# (3S : porteur nu moins la flèche d'une cabine pleine posée là, comme banc_garde_3s)
	var f: float = 0.0
	for k in range(int(lg.get("_n_appuis")) - 1):
		var a: float = lg._appuis[k]
		var b: float = lg._appuis[k + 1]
		if d > a and d < b:
			f = poids * (d - a) * (b - d) / (lg.tension_h() * (b - a))
	return minf(lg.y_cable(d, true), lg.y_cable(d, false)) - f


## Gabarit d'une ligne : repère inverse, longueur, demi-voie, demi-véhicule, dessous des véhicules tous les PAS m (le plus
## bas des deux brins, chargés), centre et rayon en plan.
static func gabarit(lg: Node3D) -> Dictionary:
	var fam: String = String(lg.get("famille"))
	var L: float = lg.longueur_h()
	var dessous: float = VehiculeRemontee.hauteur_cable_gare(fam)
	var poids: float = 0.0
	if fam == "cabine_3s":
		dessous = float(lg.get("H_CABLE_GARE"))
		poids = (lg.masse_vehicule() + 80.0 * int(VehiculeRemontee.DESCRIPTIONS.get(fam, ["", 26, ""])[1])) * 9.81
	if fam.begins_with("cabine") and fam not in ["cabine_3s", "cabine_tph", "cabine_funitel"]:
		dessous += VehiculeRemontee.h_susp_cabine_ligne(String(lg.name), fam, lg.call("places_tc")) - VehiculeRemontee.H_SUSP_CABINE
	var ys: PackedFloat32Array = PackedFloat32Array()
	var xs: PackedFloat32Array = PackedFloat32Array()
	var d: float = 0.0
	while d <= L + PAS:
		var q: float = minf(d, L)
		ys.append(_y_charge(lg, q, poids) - dessous - GARDE)
		xs.append(float(lg.decalage_axe(q)))
		d += PAS
	var m: Vector3 = lg.global_transform * Vector3(0, 0, -L * 0.5)
	return {"inv": lg.global_transform.affine_inverse(), "L": L, "voie": float(lg.get("voie")) * 0.5, "demi": demi_vehicule(fam) + BALANCE * dessous,
		"dessous": dessous + GARDE, "bas": TRACTEUR if fam in ["cabine_3s", "cabine_tph"] else PRES, "ys": ys, "xs": xs, "c": Vector2(m.x, m.z), "r": L * 0.5 + 60.0}


## Rangs des arbres du tampon (16 réels par arbre, ReliefForet) qui entrent dans le gabarit. `prof` : de combien (m), au pire.
static func touches(g: Dictionary, t: PackedFloat32Array, prof: Array = []) -> PackedInt32Array:
	var o: PackedInt32Array = PackedInt32Array()
	var inv: Transform3D = g["inv"]
	# (d et x au sol : la ligne est debout, y n'entre pas dans le plan)
	var ax: float = inv.basis.x.x
	var az: float = inv.basis.z.x
	var bx: float = -inv.basis.x.z
	var bz: float = -inv.basis.z.z
	var a0: float = inv.origin.x
	var b0: float = -inv.origin.z
	var L: float = g["L"]
	var ys: PackedFloat32Array = g["ys"]
	var xs: PackedFloat32Array = g["xs"]
	var voie: float = g["voie"]
	var demi: float = g["demi"]
	var dessous: float = g["dessous"]
	var bas: float = g["bas"]
	var second: int = -1                   # rang attendu du second arbre d'un câble
	for i in range(0, t.size() - 15, 16):
		var wx: float = t[i + 3]
		var wz: float = t[i + 11]
		if i == second and t[i + 5] < 0.76 * t[i - 11] and Vector2(wx - t[i - 13], wz - t[i - 5]).length() < 3.0 * Vector2(t[i - 16], t[i - 8]).length():
			o.append(i / 16)
			prof.append([0.0, 0.0, 0.0])
			continue
		var d: float = bx * wx + bz * wz + b0
		if d < 0.0 or d > L:
			continue
		var k: int = int(d / PAS)
		var f: float = d / PAS - k
		var x: float = absf(ax * wx + az * wz + a0 - lerpf(xs[k], xs[k + 1], f))
		# (couronne : pleine largeur au pied, une pointe à la cime — la largeur à la hauteur du plancher)
		var e: float = absf(x - voie) - demi
		var r: float = 0.62 * Vector2(t[i], t[i + 8]).length()
		if e > r:
			continue
		var h: float = t[i + 5]
		if h >= FANTOME_MINI and e <= 1.0:
			var au_cable: float = t[i + 7] + h + inv.origin.y - lerpf(ys[k], ys[k + 1], f) - dessous
			if (au_cable > -bas and au_cable < PRES) or h > 39.9:      # (40 m : plafond du moteur, « erreurs » au-delà)
				o.append(i / 16)
				prof.append([au_cable + dessous, d, x])
				second = i + 16
				continue
		var cime: float = t[i + 7] + h * (1.0 if e <= 0.0 else 1.0 - e / maxf(r, 0.01)) + inv.origin.y
		var y: float = lerpf(ys[k], ys[k + 1], f)
		if cime > y:
			o.append(i / 16)
			prof.append([cime - y, d, x])
	return o


## Bâtiments de la carte (DecorPC) dont les murs entrent dans le gabarit : [hauteur du bâtiment, enfoncement (m, GARDE
## comprise), d]. Pour les bancs (banc_degagement, banc_audit_pylones).
static func batiments(g: Dictionary, racine: Node) -> Array:
	var o: Array = []
	var dec: Array = racine.find_children("*", "DecorPC", true, false)
	if dec.is_empty():
		return o
	var inv: Transform3D = g["inv"]
	var y0: float = inv.affine_inverse().origin.y
	var cases: Dictionary = dec[0].get("_cases_det")
	for k in cases:
		for b in cases[k]:
			var pts: PackedVector2Array = b[0]
			if pts[0].distance_to(g["c"]) > float(g["r"]) + 60.0:
				continue
			var y: float = float(b[5]) + float(b[2]) - y0
			var pire: float = 0.0
			var ou: float = 0.0
			for i in range(pts.size()):
				var a: Vector2 = pts[i]
				var e: Vector2 = pts[(i + 1) % pts.size()]
				var n: int = maxi(1, int(a.distance_to(e) / 1.0))
				for j in range(n):
					var q: Vector2 = a.lerp(e, float(j) / n)
					var l: Vector3 = inv * Vector3(q.x, y0, q.y)
					var d: float = -l.z
					if d < 0.0 or d > float(g["L"]):
						continue
					var c: int = int(d / PAS)
					var x: float = absf(l.x - float(g["xs"][c]))
					if absf(x - float(g["voie"])) < float(g["demi"]) and y - float(g["ys"][c]) > pire:
						pire = y - float(g["ys"][c])
						ou = d
			if pire > 0.0:
				o.append([float(b[2]), pire, ou])
	return o
