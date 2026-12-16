## Dameuse articulée (chantier « mécanismes réels », 16/12/2026) : modèle 3D à pièces séparées (hors dépôt public,
## res://modeles_prives/{complet,leger}/dameuse_articulee.glb ; sans lui, la caisse découpée de DameusePilote reste le repli).
## Chaque pièce mobile du modèle source est un nœud, origine au pivot, axe et amplitude en extras glTF :
##   lame : bâti de levée (axe X), lame (attaque X, dévers Z, orientation Y), ailes sur charnières (repliées en U) ;
##   fraise : bâti de levée et de pivot (X, Y), fraise (dévers Z), volets latéraux, arbre (tourne, 1100 tr/min ESTIMÉ) ;
##   vérins : corps et tige, chacun accroché à sa pièce et pointé à chaque image sur la tête de l'autre (la tige coulisse) ;
##   roues (poulie, galets, barbotin) : ω = v / r de chaque chenille, rayon mesuré ;
##   chenilles : 33 crampons par côté (pas 0,287 m, boucle de 9,47 m mesurés) qui avancent le long du trajet à la vitesse
##   vraie ; au-delà de la limite d'échantillonnage (plus d'un demi-pas par image) le pas apparent est plafonné et les
##   crampons s'allongent en bande floue, sans effet stroboscopique ;
##   treuil : tambour (tourne selon le câble filé ; la flèche reste celle du modèle public) ; portes de la cabine (80°).
## Amplitudes ESTIMÉES (l'animation du modèle source ne les donne pas).
class_name DameuseArticulee
extends RefCounted

const NOM: String = "dameuse_articulee"
const LAME_HAUT: float = 0.35             # rad (20°) : lame levée ESTIMÉ (≈ 0,45 m au bas de la lame)
const LAME_BAS: float = -0.07             # rad : la lame suit un creux du relief
const LAME_BRAS: float = 1.2              # m : du pivot du bâti au bas de la lame
const LAME_ATTAQUE: float = -0.6          # attaque de la lame par radian de levée (lame tenue droite) ESTIMÉ
const FRAISE_HAUT: float = 0.30           # rad (17°) : fraise levée ESTIMÉ
const FRAISE_BAS: float = -0.07
const FRAISE_BRAS: float = 1.9
const DEVERS_MAX: float = 0.17            # rad (10°) : dévers de la lame et de la fraise
const PIVOT_FRAISE_MAX: float = 0.26      # rad (15°) : pivot de la fraise en virage
const AILES: float = 1.2                  # rad : ailes repliées (transport, lame levée) ESTIMÉ
const AILES_TRAVAIL: float = 0.35         # rad : ailes légèrement en U, lame baissée en marche
const VOLETS: float = 1.4                 # rad : volets de la fraise repliés (fraise levée) ESTIMÉ
const PORTE: float = deg_to_rad(80.0)
const R_TAMBOUR: float = 0.42             # m, rayon d'enroulement du câble ESTIMÉ
const ARBRE_TR_MIN: float = 1100.0        # ESTIMÉ (pas de donnée publique)
const PAS_APPARENT: float = 0.4           # au plus 0,4 pas de crampon par image (sous la limite de Nyquist)

static var _mailles: Dictionary = {}      # maillages habillés, partagés


static func disponible() -> bool:
	if Dameuses.procedurale or not Modeles3D.existe(NOM):
		return false
	var p: Dictionary = Modeles3D.pieces(NOM)
	return p.has("corps") and p["corps"][0] != null and p.has("crampon_g")


static func _habille(nom: String, m: Mesh) -> Mesh:
	if not _mailles.has(nom):
		var mats: Dictionary = Dameuses.mats_modele
		_mailles[nom] = Modeles3D.habiller(m, func(n: String) -> Material: return mats.get(n, mats.get("noir")))
	return _mailles[nom]


## Construit les pièces sous `racine` (la caisse : `corps`, MeshInstance3D existant, reçoit le corps articulé).
## Renvoie l'état de l'engin articulé.
static func construire(racine: Node3D, corps: MeshInstance3D) -> Dictionary:
	var p: Dictionary = Modeles3D.pieces(NOM)
	corps.mesh = _habille("corps", p["corps"][0])
	var base := Node3D.new()
	base.name = "Articulee"
	racine.add_child(base)
	var art: Dictionary = {"base": base, "n": {}, "repos": {}, "ex": {}, "mis": [], "roues": [], "verins": [],
		"av": [0.0, 0.0], "vis": [0.0, 0.0], "prec": [INF, INF], "arbre": 0.0, "w_arbre": 0.0, "porte": 0.0,
		"cable0": INF, "flou": 0.0}
	# pièces par profondeur (parent d'abord)
	var noms: Array = []
	for k in p:
		if k != "corps" and String((p[k][2] as Dictionary).get("sorte", "")) != "crampon":
			noms.append(k)
	var prof: Callable = func(k: String) -> int:
		var d: int = 0
		var q: String = p[k][3]
		while q != "" and q != "corps" and p.has(q):
			d += 1
			q = p[q][3]
		return d
	noms.sort_custom(func(a: String, b: String) -> bool: return prof.call(a) < prof.call(b))
	for k in noms:
		var q: Array = p[k]
		var par: String = q[3]
		var xf: Transform3D = q[1]
		var pn: Node3D = base
		if par != "" and par != "corps" and art["n"].has(par):
			pn = art["n"][par]
			xf = (p[par][1] as Transform3D).affine_inverse() * xf
		var nd := Node3D.new()
		nd.name = k
		nd.transform = xf
		pn.add_child(nd)
		art["n"][k] = nd
		art["repos"][k] = xf
		art["ex"][k] = q[2]
		if q[0] != null:
			var mi := MeshInstance3D.new()
			mi.mesh = _habille(k, q[0])
			mi.layers = corps.layers
			mi.cast_shadow = corps.cast_shadow
			nd.add_child(mi)
			art["mis"].append(mi)
		var so: String = (q[2] as Dictionary).get("sorte", "")
		if so == "roue":
			art["roues"].append(k)
		elif so == "verin":
			art["verins"].append(k)
	# chenilles : crampons en MultiMesh le long du trajet mesuré
	for c in range(2):
		var cn: String = ["crampon_g", "crampon_d"][c]
		var ex: Dictionary = p[cn][2]
		var fl: Array = ex.get("chemin", [])
		var pts := PackedVector2Array()
		var ls := PackedFloat32Array()
		for i in range(0, fl.size() - 1, 2):
			pts.append(Vector2(float(fl[i]), float(fl[i + 1])))
		var l: float = 0.0
		for i in range(pts.size()):
			ls.append(l)
			l += pts[i].distance_to(pts[(i + 1) % pts.size()])
		ls.append(l)
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = _habille(cn, p[cn][0])
		mm.instance_count = int(ex.get("n", 33))
		var mmi := MultiMeshInstance3D.new()
		mmi.name = cn
		mmi.multimesh = mm
		mmi.layers = corps.layers
		mmi.cast_shadow = corps.cast_shadow
		base.add_child(mmi)
		art[cn] = {"mm": mm, "pts": pts, "ls": ls, "L": l, "pas": float(ex.get("pas", l / mm.instance_count)),
			"phase": float(ex.get("phase", 0.0)), "x": float(ex.get("x", 0.0)), "xf": []}
		(art[cn]["xf"] as Array).resize(mm.instance_count)
	_chenilles(art, 0.0)
	return art


## Position et repère (travers, intérieur, tangente) au point d'abscisse s du trajet.
static func _sur_trajet(ch: Dictionary, s: float) -> Transform3D:
	var pts: PackedVector2Array = ch["pts"]
	var ls: PackedFloat32Array = ch["ls"]
	var l: float = ch["L"]
	s = fposmod(s, l)
	var i: int = clampi(ls.bsearch(s, true) - 1, 0, pts.size() - 1)
	var a: Vector2 = pts[i]
	var b: Vector2 = pts[(i + 1) % pts.size()]
	var seg: float = maxf(ls[i + 1] - ls[i], 1e-6)
	var t: float = (s - ls[i]) / seg
	var q: Vector2 = a.lerp(b, t)
	# tangente interpolée entre celles des deux sommets (pas de cassure aux sommets du trajet)
	var nb: int = pts.size()
	var ta: Vector2 = (b - pts[(i - 1 + nb) % nb]).normalized()
	var tb: Vector2 = (pts[(i + 2) % nb] - a).normalized()
	var tg: Vector2 = ta.lerp(tb, t).normalized()
	var T := Vector3(0.0, tg.x, tg.y)
	var X := Vector3.RIGHT
	var U: Vector3 = T.cross(X)
	return Transform3D(Basis(X, U, T), Vector3(float(ch["x"]), q.x, q.y))


## Crampons : avance vraie de chaque chenille ; pas apparent plafonné et flou au-delà de la limite d'échantillonnage.
static func _chenilles(art: Dictionary, dt: float) -> void:
	var flou: float = 0.0
	for c in range(2):
		var ch: Dictionary = art[["crampon_g", "crampon_d"][c]]
		var pas: float = ch["pas"]
		var av: float = art["av"][c]
		var prec: float = art["prec"][c]
		var d: float = 0.0 if prec == INF else av - prec
		if absf(d) > 1.0:
			d = 0.0                 # (plus d'un mètre en une image : nouvelle origine de l'avance, pas un déplacement)
		art["prec"][c] = av
		var cap: float = PAS_APPARENT * pas
		art["vis"][c] = float(art["vis"][c]) + clampf(d, -cap, cap)
		var f: float = smoothstep(0.3, 0.5, absf(d) / pas)
		if dt > 0.0:
			f = maxf(f, smoothstep(15.0, 25.0, absf(d) / dt / pas))
		flou = maxf(flou, f)
		var mm: MultiMesh = ch["mm"]
		var n: int = mm.instance_count
		var s0: float = float(ch["phase"]) + float(art["vis"][c])
		for k in range(n):
			var xf: Transform3D = _sur_trajet(ch, s0 + k * float(ch["L"]) / n)
			if f > 0.0:
				xf.basis = xf.basis * Basis.from_scale(Vector3(1.0, 1.0 - 0.3 * f, 1.0 + 1.6 * f))
			mm.set_instance_transform(k, xf)
			(ch["xf"] as Array)[k] = xf
	art["flou"] = flou


## Une image : `etat` = {av_g, av_d (m, avance cumulée de chaque chenille), lame_h, fraise_h (0 baissée … 1 levée),
## lame_sol, fraise_sol (m : relief au bas de l'outil au-dessus du plan des chenilles), lame_devers, fraise_devers (rad),
## lacet (rad/s), en_marche, porte (0..1), cable (m filés), dt}. Clés absentes : repos.
static func animer(art: Dictionary, etat: Dictionary) -> void:
	var dt: float = float(etat.get("dt", 0.0))
	var n: Dictionary = art["n"]
	var rp: Dictionary = art["repos"]
	var ex: Dictionary = art["ex"]
	var lh: float = clampf(float(etat.get("lame_h", 1.0)), 0.0, 1.0)
	var fh: float = clampf(float(etat.get("fraise_h", 1.0)), 0.0, 1.0)
	# lame : posée sur le relief, levée par le bâti, tenue droite, dévers au relief, ailes en U en marche
	var a_sol: float = clampf(asin(clampf(float(etat.get("lame_sol", 0.0)) / LAME_BRAS, -0.5, 0.5)), LAME_BAS, LAME_HAUT)
	var lev: float = lerpf(a_sol, LAME_HAUT, lh)
	_rot(n, rp, "lame_bati", Basis(Vector3.RIGHT, lev))
	var dv: float = clampf(float(etat.get("lame_devers", 0.0)), -DEVERS_MAX, DEVERS_MAX) * (1.0 - lh)
	_rot(n, rp, "lame", Basis(Vector3.BACK, dv) * Basis(Vector3.RIGHT, LAME_ATTAQUE * lev))
	var u: float = lerpf(AILES_TRAVAIL if bool(etat.get("en_marche", false)) else 0.0, AILES, lh)
	art["ailes"] = move_toward(float(art.get("ailes", u)), u, dt * 0.8) if dt > 0.0 else u
	for c in [["aile_g", -1.0], ["aile_d", 1.0]]:
		if n.has(c[0]):
			_rot(n, rp, c[0], Basis(_axe(ex, c[0]), float(c[1]) * float(art["ailes"])))
	# fraise : posée, levée, pivot en virage, dévers, volets repliés levée, arbre qui tourne baissée en marche
	var f_sol: float = clampf(asin(clampf(float(etat.get("fraise_sol", 0.0)) / FRAISE_BRAS, -0.5, 0.5)), FRAISE_BAS, FRAISE_HAUT)
	var flev: float = lerpf(f_sol, FRAISE_HAUT, fh)
	var piv: float = clampf(-float(etat.get("lacet", 0.0)) * 0.5, -PIVOT_FRAISE_MAX, PIVOT_FRAISE_MAX) * (1.0 - fh)
	_rot(n, rp, "fraise_bati", Basis(Vector3.UP, piv) * Basis(Vector3.RIGHT, -flev))
	var fdv: float = clampf(float(etat.get("fraise_devers", 0.0)), -DEVERS_MAX, DEVERS_MAX) * (1.0 - fh)
	_rot(n, rp, "fraise", Basis(Vector3.BACK, fdv))
	for c2 in [["volet_g", 1.0], ["volet_d", -1.0]]:
		if n.has(c2[0]):
			_rot(n, rp, c2[0], Basis(_axe(ex, c2[0]), float(c2[1]) * VOLETS * fh))
	var w_cible: float = ARBRE_TR_MIN * TAU / 60.0 if fh < 0.15 and bool(etat.get("en_marche", false)) else 0.0
	art["w_arbre"] = move_toward(float(art["w_arbre"]), w_cible, dt * 60.0)
	# (arbre : 18 tr/s, bien au-delà de l'image ; pas apparent plafonné à 0,35 rad par image)
	art["arbre"] = fmod(float(art["arbre"]) + clampf(float(art["w_arbre"]) * dt, 0.0, 0.35), TAU)
	if n.has("arbre_fraise"):
		_rot(n, rp, "arbre_fraise", Basis(Vector3.RIGHT, -float(art["arbre"])))
	# portes, tambour
	var po: float = clampf(float(etat.get("porte", 0.0)), 0.0, 1.0)
	for c3 in [["porte_g", 1.0], ["porte_d", -1.0]]:
		if n.has(c3[0]):
			_rot(n, rp, c3[0], Basis(_axe(ex, c3[0]), float(c3[1]) * PORTE * po))
	if etat.has("cable") and n.has("tambour"):
		var cl: float = float(etat["cable"])
		if float(art["cable0"]) == INF:
			art["cable0"] = cl
		_rot(n, rp, "tambour", Basis(Vector3.RIGHT, (cl - float(art["cable0"])) / R_TAMBOUR))
	# chenilles et roues : avance vraie (pas apparent plafonné, comme les crampons)
	art["av"][0] = float(etat.get("av_g", art["av"][0]))
	art["av"][1] = float(etat.get("av_d", art["av"][1]))
	_chenilles(art, dt)
	for k in art["roues"]:
		var c4: int = 0 if String((ex[k] as Dictionary).get("cote", "g")) == "g" else 1
		_rot(n, rp, k, Basis(Vector3.RIGHT, -float(art["vis"][c4]) / maxf(float((ex[k] as Dictionary).get("rayon", 0.32)), 0.05)))
	_verins(art)


static func _axe(ex: Dictionary, k: String) -> Vector3:
	var a: Array = (ex[k] as Dictionary).get("axe", [0.0, 1.0, 0.0])
	return Vector3(float(a[0]), float(a[1]), float(a[2])).normalized()


static func _rot(n: Dictionary, rp: Dictionary, k: String, b: Basis) -> void:
	if n.has(k):
		var r: Transform3D = rp[k]
		(n[k] as Node3D).transform = Transform3D(b * r.basis, r.origin)


## Repère d'une pièce dans celui du modèle (chaîne des parents).
static func _dans_modele(art: Dictionary, nd: Node3D) -> Transform3D:
	var xf: Transform3D = nd.transform
	var p: Node = nd.get_parent()
	var base: Node3D = art["base"]
	while p != null and p != base and p is Node3D:
		xf = (p as Node3D).transform * xf
		p = p.get_parent()
	return xf


## Vérins : chaque moitié (corps, tige) pointée sur la tête de l'autre ; la tige coulisse dans le corps.
static func _verins(art: Dictionary) -> void:
	var n: Dictionary = art["n"]
	for k in art["verins"]:
		var ex: Dictionary = art["ex"][k]
		var vise: String = String(ex.get("vise", "")).validate_node_name()
		if not n.has(vise):
			continue
		var nd: Node3D = n[k]
		var r: Transform3D = art["repos"][k]
		var q: Array = ex.get("queue", [0.0, 0.0, 1.0])
		var d0 := Vector3(float(q[0]), float(q[1]), float(q[2]))
		var par: Node3D = nd.get_parent()
		var xp: Transform3D = Transform3D.IDENTITY if par == art["base"] else _dans_modele(art, par)
		var cible: Vector3 = xp.affine_inverse() * _dans_modele(art, n[vise]).origin
		var d: Vector3 = cible - r.origin
		if d.length() < 1e-4 or d0.length() < 1e-4:
			continue
		nd.transform = Transform3D(Basis(Quaternion(d0.normalized(), d.normalized())) * r.basis, r.origin)


## (bancs) Bas de la lame et de la fraise dans le repère du modèle : [lame, fraise] (centre du bord bas).
static func bas_outils(art: Dictionary) -> Array:
	var n: Dictionary = art["n"]
	var r: Array = []
	for c in [["lame", Vector3(0.0, -0.15, -0.1)], ["fraise", Vector3(0.0, -0.55, 0.4)]]:
		r.append(_dans_modele(art, n[c[0]]) * (c[1] as Vector3) if n.has(c[0]) else Vector3.INF)
	return r


## Triangles du modèle articulé (crampons comptés à chaque instance).
static func triangles(art: Dictionary) -> int:
	var t: int = 0
	for mi in art["mis"]:
		t += _tri((mi as MeshInstance3D).mesh)
	for cn in ["crampon_g", "crampon_d"]:
		var mm: MultiMesh = art[cn]["mm"]
		t += _tri(mm.mesh) * mm.instance_count
	return t


static func _tri(m: Mesh) -> int:
	var t: int = 0
	for s in range(m.get_surface_count()):
		var a: Array = m.surface_get_arrays(s)
		t += ((a[Mesh.ARRAY_INDEX] as PackedInt32Array).size() if a[Mesh.ARRAY_INDEX] != null else (a[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()) / 3
	return t
