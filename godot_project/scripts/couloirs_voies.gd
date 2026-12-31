## Voies à l'air libre (funiculaires, trains, crémaillères, tramways) : l'emprise tenue sans arbre, en capsules
## [ax, az, bx, bz, rayon des troncs, passage du véhicule] pour ReliefHD.foret, comme les couloirs des remontées ; et les
## layons des téléskis. Le module de calcul tient le houppier dessiné de chaque arbre hors du passage (second rayon, plus
## petit que le premier) ; un module plus ancien n'écarte que les troncs, au premier rayon. Rien au-dessus d'un tunnel.
## La vraie forêt reste dense dès le bord : le rayon est celui du passage, houppier compris, pas une tranchée large.
## (Avant le 30/12/2026 : un funiculaire, sans pylône, passait pour une ligne à très longue portée — ses deux gares
## seules étaient dégagées ; et les trains ne l'étaient nulle part.)
extends RefCounted

const JEU: float = 1.0                     # m : entre le flanc de la voiture et le feuillage (ESTIMÉ)
const HOUPPIER: float = 3.0                # m : houppier médian des arbres du relevé (ancien module de calcul seulement)
const DEMI_FUNI: float = 1.5               # m : demi-voiture d'un funiculaire (3 m au plus)
const DEMI_SKIEUR: float = 1.0             # m : de part et d'autre de chaque brin d'un téléski (ESTIMÉ)
const QUAI: float = 3.0                    # m : quai et son bord, à côté de la voiture
const ECART_DROITE: float = 0.4            # m : points de la voie remplacés par une corde à moins de cela


static func capsules() -> PackedFloat32Array:
	var res: PackedFloat32Array = PackedFloat32Array()
	for D in RemonteesDonnees.LIGNES:
		if String(D["famille"]) == "cabine_funi":
			_funiculaire(D, res)
		elif String(D["famille"]).begins_with("perche"):
			_teleski(D, res)
	if ResourceLoader.exists("res://cimes/trains_donnees.gd"):
		_trains(res)
	return res


## Axe d'un funiculaire à l'air libre : le « trace » de la ligne ramené sur ses deux gares (FuniAirLibre._preparer_voie),
## droit sans lui ; l'évitement s'élargit de son entraxe. Souterrain : rien ; ligne à tunnel : jusqu'à son portail.
static func _funiculaire(D: Dictionary, res: PackedFloat32Array) -> void:
	var regl: Dictionary = LigneRemontee.reglages_de(String(D["cle"]))
	if bool(regl.get("souterrain", false)):
		return
	var a: Vector2 = RemonteesDomaine.monde(float(D["aval"][0]), float(D["aval"][1]))
	var b: Vector2 = RemonteesDomaine.monde(float(D["amont"][0]), float(D["amont"][1]))
	var pts: PackedVector2Array = PackedVector2Array([a, b])
	if not bool(regl.get("air_libre", false)):
		pts[1] = a + (b - a).limit_length(float(D.get("portail_d", 496.2)))
	elif regl.get("trace") is Array and (regl["trace"] as Array).size() > 2:
		var t: PackedVector2Array = PackedVector2Array()
		for q in regl["trace"]:
			t.append(Vector2(float(q[0]), float(q[1])))
		var corde: Vector2 = t[t.size() - 1] - t[0]
		if corde.length() >= 10.0:
			var sim: Transform2D = Transform2D((b - a).angle() - corde.angle(), Vector2.ONE * ((b - a).length() / corde.length()), 0.0, Vector2.ZERO)
			pts = PackedVector2Array()
			for q in t:
				pts.append(a + sim * (q - t[0]))
	var ev: Variant = regl.get("evitement", [])
	var ouvert: Vector2 = Vector2(float(ev[0]), float(ev[1])) if ev is Array and (ev as Array).size() == 2 else Vector2(INF, -INF)
	var rac: float = float(regl.get("raccord", 45.0))
	var r: float = DEMI_FUNI + JEU
	var u: float = 0.0
	for k in range(pts.size() - 1):
		var l: float = pts[k].distance_to(pts[k + 1])
		var n: int = maxi(int(ceil(l / 20.0)), 1)
		for j in range(n):
			var u0: float = u + l * j / n
			var u1: float = u + l * (j + 1) / n
			var large: float = float(regl.get("entraxe", 3.8)) * 0.5 if u1 > ouvert.x - rac and u0 < ouvert.y + rac else 0.0
			_ajouter(res, pts[k].lerp(pts[k + 1], float(j) / n), pts[k].lerp(pts[k + 1], float(j + 1) / n), r + large)
		u += l


## Layon d'un téléski : les deux brins et le skieur, virages compris (RemonteesDomaine).
static func _teleski(D: Dictionary, res: PackedFloat32Array) -> void:
	var a: Vector2 = RemonteesDomaine.monde(float(D["aval"][0]), float(D["aval"][1]))
	var b: Vector2 = RemonteesDomaine.monde(float(D["amont"][0]), float(D["amont"][1]))
	var l: float = a.distance_to(b)
	if l < 1.0:
		return
	var u: Vector2 = (b - a) / l
	var coude: Array = RemonteesDomaine.coude_de(D)
	var n: int = maxi(int(ceil(l / 20.0)), 1)
	var avant: Vector2 = a
	for k in range(1, n + 1):
		var s: float = l * k / n
		var q: Vector2 = a + u * s + Vector2(-u.y, u.x) * RemonteesDomaine._x_coude(coude, s)
		_ajouter(res, avant, q, float(D["voie"]) * 0.5 + DEMI_SKIEUR)
		avant = q


## Lignes de trains : la voie que TrainsDomaine dessinera (même tracé lissé, mêmes têtes de tunnel et évitements, à
## ceci près que le relief n'y entre pas : la seconde voie est dégagée des deux côtés), quais compris.
static func _trains(res: PackedFloat32Array) -> void:
	var lues: Array = load("res://cimes/trains_donnees.gd").lire()
	if lues.is_empty():
		return
	var dom: Node3D = load("res://cimes/trains_domaine.gd").new()
	for d in lues:
		var l: Dictionary = dom._tracer(d)
		if l.is_empty():
			continue
		for st in l["stops"]:
			st.erase("caverne")          # (choix du côté de l'évitement d'après la paroi : le relief n'est pas là, et les deux côtés sont dégagés)
		dom._horaire(l)
		dom._evitements(l)
		var P: PackedVector3Array = l["P"]
		var ouvr: PackedByteArray = l["ouvr"]
		var pas: float = dom.PAS
		var demi: float = float(l["cotes"]["largeur"]) * 0.5 if (l["cotes"] as Dictionary).has("largeur") else float((l["desc"] as Dictionary)["largeur"]) * 0.5
		var r: float = demi + JEU
		# (rayon point par point : gares, évitements ; puis des cordes tant que le rayon et l'écart tiennent)
		var large: PackedFloat32Array = PackedFloat32Array()
		large.resize(P.size())
		for st in l["stops"]:
			_elargir(large, float(st["s"]), float(l["demi_rame"]) + 9.0, pas, QUAI)
		for bo in l["boucles"]:
			_elargir(large, float(bo[0]), float(bo[2]) + dom.RACCORD, pas, dom.ECART_VOIES)
		var i: int = 0
		while i < P.size() - 1:
			if ouvr[i] == 1:
				i += 1
				continue
			var j: int = i + 1
			var p0: Vector2 = Vector2(P[i].x, P[i].z)
			while j < P.size() - 1 and j - i < 40 and ouvr[j] != 1 and large[j] == large[i]:
				var m: Vector3 = P[(i + j + 1) >> 1]
				if Vector2(m.x, m.z).distance_to((p0 + Vector2(P[j + 1].x, P[j + 1].z)) * 0.5) > ECART_DROITE:
					break
				j += 1
			_ajouter(res, p0, Vector2(P[j].x, P[j].z), r + maxf(large[i], large[j]))
			i = j
	dom.free()


static func _elargir(large: PackedFloat32Array, s: float, demi: float, pas: float, de: float) -> void:
	for i in range(maxi(int((s - demi) / pas), 0), mini(int((s + demi) / pas) + 2, large.size())):
		large[i] = maxf(large[i], de)


static func _ajouter(res: PackedFloat32Array, a: Vector2, b: Vector2, r: float) -> void:
	res.append_array(PackedFloat32Array([a.x, a.y, b.x, b.y, r + HOUPPIER, r]))
