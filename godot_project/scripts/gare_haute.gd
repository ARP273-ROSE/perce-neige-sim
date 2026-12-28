class_name GareHaute
extends RefCounted
## Gare d'angle portée au-dessus du terrain (réglage « gare_haute » d'une ligne : "aval", "amont" ou "les_deux"). Personne
## n'y monte ni n'en descend : pas de quai ni de remblai de neige sous les sièges. La couverture tient sur ses colonnes,
## prolongées jusqu'au sol naturel par des piles de béton ; d'un côté, une plateforme de service en caillebotis, sur
## poteaux d'acier, avec garde-corps. D'après photos (Grand Paradis, gare d'angle) ; cotes de la plateforme ESTIMÉES.

const L_PLATEFORME: float = 9.0
const X0: float = -7.2                 # bord extérieur (à gauche en montant : photos)
const X1: float = -0.8


static func voulue(lg: LigneRemontee, aval: bool) -> bool:
	var v: String = String(lg.reglage("gare_haute", ""))
	return v == "les_deux" or v == ("aval" if aval else "amont")


## [z côté ligne, z côté poulie] de la plateforme, repère de la ligne.
static func _z(lg: LigneRemontee, aval: bool) -> Vector2:
	var sg: float = 1.0 if aval else -1.0
	var zc: float = lg.z_poulie(aval)
	return Vector2(zc - sg * L_PLATEFORME, zc)


## Ce qui remplace le terrassement : le dessus de la plateforme, rien d'autre.
static func plancher(lg: LigneRemontee, aval: bool) -> PackedVector3Array:
	var y: float = lg.terrain(0.0 if aval else lg.longueur_h())
	var z: Vector2 = _z(lg, aval)
	var a: Vector3 = Vector3(X0, y, z.x)
	var b: Vector3 = Vector3(X1, y, z.x)
	var c: Vector3 = Vector3(X1, y, z.y)
	var d: Vector3 = Vector3(X0, y, z.y)
	return PackedVector3Array([a, b, c, a, c, d])


static func construire(lg: LigneRemontee, g: Node3D, aval: bool) -> void:
	var n: Node3D = Node3D.new()
	n.name = "Piles"
	g.add_child(n)
	var y0: float = lg.terrain(0.0 if aval else lg.longueur_h())
	var znez: float = 0.0 if aval else -lg.longueur_h()
	var zc: float = lg.z_poulie(aval)
	# sol sous un point, au-dessous du quai (repère de la gare)
	var sol := func(x: float, z: float) -> float:
		return minf(lg._sol(x, z) - y0, -0.4)
	for z in [zc, GareCarenage.z_colonne(znez, zc)]:
		var bas: float = float(sol.call(0.0, z)) - 1.0
		RemonteeKit.boite_en(n, Vector3(1.45, 0.25 - bas, 1.45), Vector3(0, (0.25 + bas) * 0.5, z), "beton")
	# plateforme : caillebotis, longerons, poteaux et contreventement
	var z2: Vector2 = _z(lg, aval)
	var zm: float = (z2.x + z2.y) * 0.5
	var l: float = absf(z2.y - z2.x)
	RemonteeKit.boite_en(n, Vector3(X1 - X0, 0.08, l), Vector3((X0 + X1) * 0.5, 0.0, zm), "tapis_fonce")
	for x in [X0 + 0.1, (X0 + X1) * 0.5, X1 - 0.1]:
		RemonteeKit.boite_en(n, Vector3(0.16, 0.26, l), Vector3(x, -0.24, zm), "galva_pylone")
	var np: int = 3
	for i in range(np):
		var z: float = lerpf(z2.x, z2.y, (i + 0.08) / (np - 0.84))
		RemonteeKit.boite_en(n, Vector3(X1 - X0, 0.22, 0.14), Vector3((X0 + X1) * 0.5, -0.46, z), "galva_pylone")
		var y1: float = sol.call(X0 + 0.3, z)
		RemonteeKit.barre(n, Vector3(X0 + 0.3, y1 - 0.8, z), Vector3(X0 + 0.3, -0.4, z), 0.10, "galva_pylone", 8)
		RemonteeKit.boite_en(n, Vector3(0.7, 1.0, 0.7), Vector3(X0 + 0.3, y1 - 0.35, z), "beton")
		RemonteeKit.barre(n, Vector3(-0.7, maxf(y1 * 0.7, -2.6), z), Vector3((X0 + X1) * 0.5 - 0.6, -0.4, z), 0.07, "galva_pylone", 6)
	# garde-corps : bord extérieur et les deux bouts
	for s in [[Vector2(X0, z2.x), Vector2(X0, z2.y)], [Vector2(X0, z2.x), Vector2(X1, z2.x)], [Vector2(X0, z2.y), Vector2(X1, z2.y)]]:
		var a: Vector2 = s[0]
		var b: Vector2 = s[1]
		# (les sièges passent au-dessus des bouts : garde-corps bas sur le chemin, coupé sous la voie)
		if absf(a.x - b.x) > 0.1:
			b = Vector2(X0 + 1.0, b.y)
		var k: int = maxi(1, int(round(a.distance_to(b) / 1.5)))
		for i in range(k + 1):
			var p: Vector2 = a.lerp(b, float(i) / k)
			RemonteeKit.boite_en(n, Vector3(0.05, 1.1, 0.05), Vector3(p.x, 0.55, p.y), "galva_pylone")
		for h in [0.55, 1.08]:
			RemonteeKit.poutre(n, Vector3(a.x, h, a.y), Vector3(b.x, h, b.y), 0.05, 0.05, "galva_pylone")
	MeshMerge.merge(n, [], "Piles")
