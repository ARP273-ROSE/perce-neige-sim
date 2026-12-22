class_name DepartTeleski
extends RefCounted
## Gare de départ d'un téléski débrayable, côté piste, d'après des photos d'une gare réelle (21/12/2026) : poutre haute
## parallèle au magasin sur deux poteaux caissons, poulie de déviation au bout, jambe de force, garde-corps en bois au
## pied des perches, lâcheur au bout du rail, bâche du moteur. Proportions relevées sur les photos de profil (ESTIMÉES à
## 10 % près) ; tout est calé sur le rail du jeu (TeleskiGare.rail_local) : la perche prise par le skieur en sort.

const X_POTEAU: float = 0.62            # du brin de montée, vers la piste
const Z_AVANT: float = 2.9
const RECUL_ARRIERE: float = 1.75       # du second poteau à l'axe de la roue motrice (devant les tubes de guidage)
const COTE_POTEAU: float = 0.18


## Poteaux : [x, z] dans le repère de la gare.
static func poteaux(lg: LigneRemontee, zc: float) -> Array:
	var xm: float = lg._x_brin(true)
	var x: float = xm + signf(xm) * X_POTEAU
	return [Vector2(x, Z_AVANT), Vector2(x, zc - RECUL_ARRIERE)]


## `pv` : axe de la poulie de déviation.
static func charpente(tg: TeleskiGare, g: Node3D, zc: float, pv: Vector3) -> void:
	var lg: LigneRemontee = tg.lg
	var xm: float = lg._x_brin(true)
	var sm: float = signf(xm)
	var x: float = xm + sm * X_POTEAU
	var m: String = "galva_pylone"
	var p: Array = poteaux(lg, zc)
	var z2: float = (p[1] as Vector2).y
	var bout: Vector3 = Vector3(x, pv.y, -0.12)
	var arr: Vector3 = Vector3(x, lg.H_CABLE_GARE + LigneRemontee.PENTE_TKD * z2 + 0.95, z2 + 0.10)
	var sur := func(z: float) -> Vector3: return bout.lerp(arr, (z - bout.z) / (arr.z - bout.z))
	RemonteeKit.poutre(g, bout, arr, 0.16, 0.26, m)
	RemonteeKit.cylindre(g, 0.04, 0.04, X_POTEAU, Transform3D(Basis(Vector3.BACK, PI * 0.5), Vector3((x + xm) * 0.5, pv.y, 0.0)), "acier", 8)
	RemonteeKit.boite_en(g, Vector3(0.05, 0.24, 0.24), Vector3(x - sm * 0.10, pv.y, 0.0), m)
	for q in p:
		var z: float = (q as Vector2).y
		var y0: float = tg._gy(g, x, z)
		var yt: float = (sur.call(z) as Vector3).y + 0.30
		RemonteeKit.boite_en(g, Vector3(0.6, 0.30, 0.6), Vector3(x, y0 + 0.02, z), "beton")
		RemonteeKit.boite_en(g, Vector3(COTE_POTEAU, yt - y0, COTE_POTEAU + 0.04), Vector3(x, (yt + y0) * 0.5, z), m)
		RemonteeKit.boite_en(g, Vector3(0.24, 0.40, 0.02), Vector3(x, yt - 0.30, z - 0.12), m)
		# chemin de câbles au dos du poteau
		RemonteeKit.boite_en(g, Vector3(0.03, yt - y0 - 0.8, 0.07), Vector3(x + sm * (COTE_POTEAU * 0.5 + 0.015), (yt + y0) * 0.5, z), "galva_sombre")
	# jambe de force, du bout de la poutre au milieu du premier poteau
	var yp: float = tg._gy(g, x, Z_AVANT)
	var y1: float = (sur.call(Z_AVANT) as Vector3).y
	RemonteeKit.barre(g, (sur.call(0.25) as Vector3) - Vector3(0, 0.12, 0), Vector3(x, lerpf(yp, y1, 0.52), Z_AVANT - 0.08), 0.055, m, 10)
	# contrefiche entre les deux poteaux
	RemonteeKit.barre(g, Vector3(x, tg._gy(g, x, z2) + 0.25 * (arr.y - yp) + 1.2, z2), Vector3(x, yp + 0.35, Z_AVANT), 0.045, m, 8)
	# garde-corps en bois au pied des perches, entre la file et le magasin
	var xb: float = xm + sm * 0.47
	var n: int = maxi(int(round((z2 - Z_AVANT) / 1.2)), 1)
	for k in range(n + 1):
		var zk: float = lerpf(Z_AVANT, z2, float(k) / n)
		var yk: float = tg._gy(g, xb, zk)
		RemonteeKit.boite_en(g, Vector3(0.04, 0.85, 0.05), Vector3(xb, yk + 0.40, zk), m)
		if k < n:
			var zn: float = lerpf(Z_AVANT, z2, float(k + 1) / n)
			var yn: float = tg._gy(g, xb, zn)
			for h in [0.18, 0.40, 0.62]:
				RemonteeKit.poutre(g, Vector3(xb + sm * 0.03, yk + h, zk), Vector3(xb + sm * 0.03, yn + h, zn), 0.035, 0.20, "bois_grise")
	# gaine souple tendue du lâcheur au premier poteau, puis le long du poteau
	var gaine: PackedVector3Array = PackedVector3Array()
	var ga: Vector3 = sur.call(1.35)
	var gb: Vector3 = Vector3(x + sm * 0.13, yp + (y1 - yp) * 0.70, Z_AVANT)
	for k2 in range(9):
		var t: float = k2 / 8.0
		gaine.append(ga.lerp(gb, t) + Vector3(sm * 0.10 * sin(PI * t), -0.16 - 0.22 * sin(PI * t) + 0.16 * t, 0))
	gaine.append(Vector3(gb.x, yp + 0.4, gb.z))
	RemonteeKit.tube(g, gaine, 0.022, "noir_mat", 6)


## Lâcheur au bout du rail (pl) : bâti, levier à deux doigts (l'un retient la file, l'autre laisse partir une seule
## perche), ressort de rappel, vérin et capteur bleu de passage.
static func lacheur(g: Node3D, pl: Vector3, sm: float) -> void:
	var x: float = pl.x + sm * 0.14
	RemonteeKit.boite_en(g, Vector3(0.03, 0.14, 0.62), Vector3(x, pl.y + 0.05, pl.z + 0.18), "galva_pylone")
	RemonteeKit.boite_en(g, Vector3(0.05, 0.34, 0.05), Vector3(x, pl.y + 0.24, pl.z + 0.30), "galva_pylone")
	var pivot: Vector3 = Vector3(x, pl.y + 0.20, pl.z + 0.10)
	RemonteeKit.cylindre(g, 0.022, 0.022, 0.12, Transform3D(Basis(Vector3.BACK, PI * 0.5), pivot), "acier", 8)
	RemonteeKit.poutre(g, pivot + Vector3(-sm * 0.05, 0.02, -0.16), pivot + Vector3(-sm * 0.05, 0.02, 0.26), 0.014, 0.045, "fonte_noire")
	for dz in [-0.16, 0.26]:
		RemonteeKit.barre(g, pivot + Vector3(-sm * 0.05, 0.02, dz), Vector3(pl.x + sm * 0.05, pl.y + 0.03, pivot.z + dz), 0.011, "acier_noir", 5)
	# ressort de rappel à spires, du levier au bâti
	var r: PackedVector3Array = PackedVector3Array()
	var a: Vector3 = pivot + Vector3(0.0, 0.05, 0.22)
	var b: Vector3 = Vector3(x, pl.y + 0.40, pl.z + 0.30)
	var d: Vector3 = (b - a).normalized()
	var u: Vector3 = d.cross(Vector3.RIGHT).normalized()
	var w: Vector3 = d.cross(u)
	for k in range(41):
		var t: float = k / 40.0
		r.append(a.lerp(b, t) + (u * cos(TAU * 7.0 * t) + w * sin(TAU * 7.0 * t)) * 0.018)
	RemonteeKit.tube(g, r, 0.004, "ressort_gris", 4)
	RemonteeKit.boite_en(g, Vector3(0.05, 0.10, 0.045), Vector3(x + sm * 0.05, pl.y + 0.10, pl.z - 0.06), "plaque_bleue")
	RemonteeKit.boite_en(g, Vector3(0.05, 0.08, 0.20), Vector3(x + sm * 0.02, pl.y + 0.30, pl.z + 0.02), "acier_noir")
