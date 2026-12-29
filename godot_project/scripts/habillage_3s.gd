class_name Habillage3S
extends RefCounted
## Habillage des gares de 3S, ligne par ligne (réglage « style_gare » de la ligne, posé par les compléments de la
## station). La salle (murs, piliers, verrières, quais, fosses, portes) reste celle de LigneRemontee._gare_3s : ici,
## seulement le toit, les parements et les teintes. Formes et proportions relevées sur les reportages de chaque ligne ;
## toutes les cotes sont ESTIMÉES (aucun plan). Rien n'entre dans le gabarit des cabines ni dans les baies de porte,
## et rien ne porte de collision.
##   (vide)       chalet à deux pignons en bas, volume sombre à panneaux solaires en haut (ligne d'origine)
##   beton_verre  béton brut et verre, toit à une pente montant vers la ligne, parement de cubes en trompe-l'œil à
##                trois teintes ; en haut, portique de béton et toit-terrasse à garde-corps
##   lames_bois   halle enveloppée de lames de bois claires verticales en bas ; coque de béton en haut
##   solaire      boîte noire aux arêtes vives couverte de petits panneaux photovoltaïques, en bas comme en haut
##   voute_bois   voûte de bois lamellé-collé posée au-dessus de la salle, pignon vitré à résille de bois en bas ;
##                boîte de bardage sombre encastrée dans le rocher en haut
##   halle_verre  halle légère : portiques d'acier, toit cintré mince, bandeau vitré (ESTIMÉ, sans reportage)

const STYLES: Array = ["beton_verre", "lames_bois", "solaire", "voute_bois", "halle_verre"]


## Matières de la salle : [piliers et soubassement, parois pleines].
static func matieres(style: String, aval: bool) -> Array:
	if style == "":
		return ["pierre", "cabine_noire"]
	if style == "solaire" or (style == "voute_bois" and not aval):
		return ["beton", "peinture_anthracite"]
	if style == "halle_verre":
		return ["beton", "blanc_plaque"]
	return ["beton", "beton"]


## Teinte de la charpente qui porte les rails autour du demi-tour (rouge sur la ligne d'origine seulement).
static func charpente(style: String) -> String:
	if style == "":
		return "cabine_rouge"
	return "galva_pylone" if style in ["voute_bois", "halle_verre"] else "peinture_gris"


## Pilier rond du demi-tour.
static func pilier(style: String, aval: bool) -> String:
	if style == "":
		return "peinture_anthracite" if aval else "blanc_plaque"
	return "beton"


## Hauteur d'une voûte en arc d'ellipse (demi-largeur W, naissance y0, clé H) à l'abscisse x.
static func _y_voute(x: float, W: float, y0: float, H: float) -> float:
	return y0 + (H - y0) * sqrt(maxf(0.0, 1.0 - x * x / (W * W)))


## Arc d'ellipse en voussoirs, d'axe z (centre zc, longueur lz), d'épaisseur ep, décalé de dn vers l'intérieur.
static func _arc(g: Node3D, W: float, y0: float, H: float, zc: float, lz: float, ep: float, dn: float, m: String,
		n: int = 20, t0: float = 0.0, t1: float = PI) -> void:
	# coque d'une pièce (28/12/2026) : des boîtes qui se recouvraient aux joints, deux surfaces à 4 mm l'une de l'autre
	# sur 36 m² de toit enneigé
	var ext: Array = []
	var inte: Array = []
	for k in range(n + 1):
		var t: float = lerpf(t0, t1, float(k) / n)
		var p: Vector2 = Vector2(W * cos(t), y0 + (H - y0) * sin(t))
		var nrm: Vector2 = Vector2(cos(t) / W, sin(t) / (H - y0)).normalized()
		ext.append(p + nrm * (ep * 0.5 - dn))
		inte.append(p - nrm * (ep * 0.5 + dn))
	var v3: Callable = func(p: Vector2, s: float) -> Vector3: return Vector3(p.x, p.y, zc + s * lz * 0.5)
	var q: Array = []
	for k in range(n):
		q.append([v3.call(ext[k], 1.0), v3.call(ext[k], -1.0), v3.call(ext[k + 1], -1.0), v3.call(ext[k + 1], 1.0)])
		q.append([v3.call(inte[k], -1.0), v3.call(inte[k], 1.0), v3.call(inte[k + 1], 1.0), v3.call(inte[k + 1], -1.0)])
		q.append([v3.call(inte[k], 1.0), v3.call(ext[k], 1.0), v3.call(ext[k + 1], 1.0), v3.call(inte[k + 1], 1.0)])
		q.append([v3.call(ext[k], -1.0), v3.call(inte[k], -1.0), v3.call(inte[k + 1], -1.0), v3.call(ext[k + 1], -1.0)])
	q.append([v3.call(inte[0], -1.0), v3.call(ext[0], -1.0), v3.call(ext[0], 1.0), v3.call(inte[0], 1.0)])
	q.append([v3.call(inte[n], 1.0), v3.call(ext[n], 1.0), v3.call(ext[n], -1.0), v3.call(inte[n], -1.0)])
	for f in q:
		f.reverse()          # (ordre du tour de _faces : horaire vu du dehors)
	_faces(g, q, m, false)


## Faces planes (quadrilatères a, b, c, d dans l'ordre du tour), vues des deux côtés si `deux`.
static func _faces(g: Node3D, quads: Array, m: String, deux: bool = true) -> void:
	if quads.is_empty():
		return
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for q in quads:
		var a: Vector3 = q[0]
		var nrm: Vector3 = ((q[2] as Vector3) - a).cross((q[1] as Vector3) - a).normalized()
		for tri in [[0, 1, 2], [0, 2, 3]]:
			for k in tri:
				st.set_normal(nrm)
				st.add_vertex(q[k])
		if deux:
			for tri in [[0, 2, 1], [0, 3, 2]]:
				for k in tri:
					st.set_normal(-nrm)
					st.add_vertex(q[k])
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.mesh = MeshMerge.valider(st)
	mi.material_override = RemonteeKit.mat(m)
	g.add_child(mi)


## Voile vertical dans le plan z : entre x0 et x1, de la base yb au profil haut(x) (échantillonné en n pas).
static func _voile_z(g: Node3D, x0: float, x1: float, yb: float, haut: Callable, z: float, m: String, deux: bool = true, n: int = 12) -> void:
	var quads: Array = []
	for k in range(n):
		var xa: float = lerpf(x0, x1, float(k) / n)
		var xb: float = lerpf(x0, x1, float(k + 1) / n)
		var ya: float = float(haut.call(xa))
		var yc: float = float(haut.call(xb))
		if maxf(ya, yc) > yb + 0.02:
			quads.append([Vector3(xa, yb, z), Vector3(xb, yb, z), Vector3(xb, maxf(yc, yb), z), Vector3(xa, maxf(ya, yb), z)])
	_faces(g, quads, m, deux)


## Parement de cubes en trompe-l'œil : pavage d'hexagones de rayon r, chacun en trois losanges (dessus clair, flancs
## gris et sombre), sur le rectangle d'origine o, de côtés u (longueur lu) et v (hauteur lv) ; les hexagones entiers
## seulement (le mur reste nu en bordure).
static func _cubes(g: Node3D, o: Vector3, u: Vector3, v: Vector3, lu: float, lv: float, r: float) -> void:
	var q: Array = [[], [], []]
	var dx: float = r * sqrt(3.0)
	var nj: int = int((lv - 2.0 * r) / (1.5 * r)) + 1
	if lv < 2.0 * r or lu < dx:
		return
	var y_deb: float = (lv - (2.0 * r + 1.5 * r * (nj - 1))) * 0.5 + r
	for j in range(nj):
		var dec: float = 0.5 * dx * (j % 2)
		var ni: int = int((lu - dx - dec) / dx) + 1
		var x_deb: float = (lu - dx * ni - dec) * 0.5 + dx * 0.5 + dec
		for i in range(ni):
			var c: Vector3 = o + u * (x_deb + dx * i) + v * (y_deb + 1.5 * r * j)
			var p: Array = []
			for k in range(6):
				var an: float = PI * 0.5 + k * PI / 3.0
				p.append(c + (u * cos(an) + v * sin(an)) * r)
			(q[0] as Array).append([c, p[5], p[0], p[1]])
			(q[1] as Array).append([c, p[1], p[2], p[3]])
			(q[2] as Array).append([c, p[3], p[4], p[5]])
	_faces(g, q[0], "blanc_plaque")
	_faces(g, q[1], "peinture_gris")
	_faces(g, q[2], "gris_noir")


## Garde-corps droit de a à b : poteaux tous les 2 m, lisse et sous-lisse.
static func _garde_corps(g: Node3D, a: Vector3, b: Vector3, h: float = 1.1) -> void:
	var n: int = maxi(1, int(a.distance_to(b) / 2.0))
	for k in range(n + 1):
		var p: Vector3 = a.lerp(b, float(k) / n)
		RemonteeKit.boite_en(g, Vector3(0.06, h, 0.06), p + Vector3(0, h * 0.5, 0), "galva_pylone")
	for y in [h, h * 0.5]:
		RemonteeKit.poutre(g, a + Vector3(0, y, 0), b + Vector3(0, y, 0), 0.05, 0.05, "galva_pylone")


## Toit et parements de la gare `aval` de la ligne lg (demi-largeur hx, hauteur des murs hr, de z_av côté ligne à z_ar
## au fond, sg : sens du fond). Tout est posé à 5 cm au moins des murs : pas de surfaces confondues.
static func toit(lg: LigneRemontee, g: Node3D, style: String, aval: bool, hx: float, hr: float, z_av: float, z_ar: float, sg: float) -> void:
	var zm: float = (z_av + z_ar) * 0.5
	var lz: float = absf(z_ar - z_av)
	var z_cl: float = (lg.l_gare if aval else -lg.longueur_h() - lg.l_gare) + sg * (lg.voie * 0.5 + 3.0)   # cloison des machines
	if style == "beton_verre" and aval:
		_beton_verre_bas(g, hx, hr, z_av, z_ar, z_cl, sg)
	elif style == "beton_verre":
		_beton_verre_haut(g, hx, hr, z_av, z_ar, sg)
	elif style == "voute_bois" and aval:
		_voute_bois(lg, g, hx, hr, z_av, z_ar, sg)
	elif style == "halle_verre":
		_halle_verre(g, hx, hr, z_av, z_ar, sg)
	elif style == "lames_bois" and aval:
		# toit plat débordant, clair dessous ; lames de bois verticales tout autour, au-dessus du passage
		RemonteeKit.boite_en(g, Vector3(2.0 * hx + 3.0, 0.40, lz + 3.0), Vector3(0, hr + 0.20, zm), "peinture_anthracite")
		RemonteeKit.boite_en(g, Vector3(2.0 * hx + 2.8, 0.06, lz + 2.8), Vector3(0, hr - 0.05, zm), "bardage_clair")
		var y0: float = 2.9
		var n_l: int = int(lz / 0.45)
		for sx in [-1.0, 1.0]:
			for k in range(n_l + 1):
				RemonteeKit.boite_en(g, Vector3(0.22, hr - y0, 0.07), Vector3(sx * (hx + 0.75), (hr + y0) * 0.5, lerpf(z_av, z_ar, float(k) / n_l)), "bardage_clair")
			RemonteeKit.boite_en(g, Vector3(0.10, 0.12, lz), Vector3(sx * (hx + 0.62), y0 + 0.06, zm), "galva_pylone")
		var n_f: int = int(2.0 * hx / 0.45)
		for k in range(n_f + 1):
			RemonteeKit.boite_en(g, Vector3(0.07, hr - y0, 0.22), Vector3(lerpf(-hx, hx, float(k) / n_f), (hr + y0) * 0.5, z_ar + sg * 0.75), "bardage_clair")
	elif style == "solaire":
		_solaire(lg, g, aval, hx, hr, z_av, z_ar, sg)
	else:
		# coque épaisse à toit plat (gare d'altitude adossée au rocher), auvent court au-dessus du passage des cabines
		var m: String = "peinture_anthracite" if style == "voute_bois" else "beton"
		RemonteeKit.boite_en(g, Vector3(2.0 * hx + 1.4, 0.8, lz + 1.4), Vector3(0, hr + 0.4, zm), m)
		RemonteeKit.boite_en(g, Vector3(2.0 * hx + 1.4, 0.8, 2.2), Vector3(0, hr + 0.4, z_av - sg * 1.8), m)
		for sx in [-1.0, 1.0]:
			RemonteeKit.boite_en(g, Vector3(0.5, hr, 2.2), Vector3(sx * (hx + 0.45), hr * 0.5, z_av - sg * 1.8), m)
		if style == "voute_bois":
			# rive de béton au-dessus du bardage, trame de vitrages en bandeau sur la face côté ligne
			RemonteeKit.boite_en(g, Vector3(2.0 * hx + 1.6, 0.25, lz + 3.8), Vector3(0, hr + 0.93, zm - sg * 1.1), "beton")
			for sx in [-1.0, 1.0]:
				for r in range(2):
					for k in range(2):
						RemonteeKit.boite_en(g, Vector3(1.5, 1.1, 0.06), Vector3(sx * (hx - 1.4 - 1.7 * k), hr - 1.0 - 1.3 * r, z_av - sg * 0.32), "vitrage_sombre")


## Boîte noire aux arêtes vives, en bas comme en haut : attique et toit plat sans débord, parement de panneaux
## photovoltaïques en petits modules du soubassement à l'acrotère sur les quatre faces (côté ligne : au-dessus du
## passage des cabines), quelques modules vitrés épars ; baies de porte dégagées.
static func _solaire(lg: LigneRemontee, g: Node3D, aval: bool, hx: float, hr: float, z_av: float, z_ar: float, sg: float) -> void:
	var zm: float = (z_av + z_ar) * 0.5
	var lz: float = absf(z_ar - z_av)
	var h_at: float = 1.1                 # attique
	var d: float = 0.62                   # parement en avant des murs et de leurs piliers
	RemonteeKit.boite_en(g, Vector3(2.0 * hx + 2.0 * d - 0.1, 0.3, lz + 2.0 * d - 0.1), Vector3(0, hr + h_at - 0.2, zm), "peinture_anthracite")
	var zp: Array = lg.porte_3s(aval)
	var zp0: float = minf(float(zp[0]), float(zp[1])) - 0.35
	var zp1: float = maxf(float(zp[0]), float(zp[1])) + 0.35
	var pleins: Array = []
	var vitres: Array = []
	var mw: float = 1.05                  # module
	var mh: float = 1.65
	var y_bas: float = 1.3
	var nr: int = maxi(1, int((hr + h_at - y_bas) / mh))
	var hh: float = (hr + h_at - y_bas) / nr
	# longs côtés
	var nc: int = maxi(2, int((lz + 2.0 * d) / mw))
	for sx in [-1.0, 1.0]:
		var x: float = sx * (hx + d)
		for r in range(nr):
			var ya: float = y_bas + hh * r + 0.02
			var yb: float = y_bas + hh * (r + 1) - 0.02
			for k in range(nc):
				var za: float = lerpf(z_av - sg * d, z_ar + sg * d, float(k) / nc) + sg * 0.02
				var zb: float = lerpf(z_av - sg * d, z_ar + sg * d, float(k + 1) / nc) - sg * 0.02
				if ya < 2.95 and maxf(za, zb) > zp0 and minf(za, zb) < zp1:
					continue
				var q: Array = [Vector3(x, ya, za), Vector3(x, ya, zb), Vector3(x, yb, zb), Vector3(x, yb, za)]
				if r >= 1 and r < nr - 1 and (k * 7 + r * 13 + k * r + (3 if sx > 0.0 else 0)) % 9 == 0:
					vitres.append(q)
				else:
					pleins.append(q)
	# fond, et bandeau côté ligne au-dessus du passage des cabines
	var nx: int = maxi(2, int(2.0 * (hx + d) / mw))
	var y_pass: float = hr - 1.7
	for face in [[z_ar + sg * d, y_bas], [z_av - sg * d, y_pass]]:
		var z: float = face[0]
		var y0: float = face[1]
		var nrf: int = maxi(1, int((hr + h_at - y0) / mh))
		var hf: float = (hr + h_at - y0) / nrf
		for r in range(nrf):
			for k in range(nx):
				var xa: float = lerpf(-hx - d, hx + d, float(k) / nx) + 0.02
				var xb: float = lerpf(-hx - d, hx + d, float(k + 1) / nx) - 0.02
				pleins.append([Vector3(xa, y0 + hf * r + 0.02, z), Vector3(xb, y0 + hf * r + 0.02, z), Vector3(xb, y0 + hf * (r + 1) - 0.02, z), Vector3(xa, y0 + hf * (r + 1) - 0.02, z)])
	_faces(g, pleins, "panneau_solaire")
	_faces(g, vitres, "vitre_teintee", false)
	# fond sombre derrière les joints et l'attique
	for sx in [-1.0, 1.0]:
		RemonteeKit.boite_en(g, Vector3(0.10, h_at, lz + 1.0), Vector3(sx * (hx + 0.5), hr + h_at * 0.5, zm), "noir_mat")
	for z in [z_ar + sg * 0.5, z_av - sg * 0.5]:
		RemonteeKit.boite_en(g, Vector3(2.0 * hx + 1.0, h_at, 0.10), Vector3(0, hr + h_at * 0.5, z), "noir_mat")


## Béton et verre, gare du bas : la salle est rehaussée d'un attique ; toit à une pente qui monte vers la ligne, cadre
## de béton épais autour du pignon vitré côté ligne, cubes en trompe-l'œil sur l'attique, la salle des machines et le fond.
static func _beton_verre_bas(g: Node3D, hx: float, hr: float, z_av: float, z_ar: float, z_cl: float, sg: float) -> void:
	var zm: float = (z_av + z_ar) * 0.5
	var lz: float = absf(z_ar - z_av)
	var h_ar: float = 2.0                 # attique au fond
	var h_av: float = 5.0                 # et côté ligne
	var a: float = atan((h_av - h_ar) / lz)
	RemonteeKit.boite(g, Vector3(2.0 * hx + 1.6, 0.45, (lz + 2.0) / cos(a)), Transform3D(Basis(Vector3.RIGHT, sg * a), Vector3(0, hr + (h_ar + h_av) * 0.5 + 0.22, zm)), "beton")
	var u: Vector3 = Vector3(0, 0, sg)
	for sx in [-1.0, 1.0]:
		var x: float = sx * (hx + 0.13)
		# attique : voile de béton en trapèze, cubes sur sa bande basse
		_faces(g, [[Vector3(x, hr, z_av), Vector3(x, hr, z_ar), Vector3(x, hr + h_ar, z_ar), Vector3(x, hr + h_av, z_av)]], "beton")
		var xc: float = sx * (hx + 0.20)
		for i in range(4):
			_cubes(g, Vector3(xc, hr + 0.05, lerpf(z_av, z_ar, i / 4.0) + sg * 0.3), u, Vector3.UP, lz / 4.0 - 0.6, lerpf(h_av, h_ar, (i + 1) / 4.0) - 0.25, 0.8)
		# salle des machines : du soubassement à l'attique
		_cubes(g, Vector3(xc, 1.2, z_cl + sg * 0.3), u, Vector3.UP, absf(z_ar - z_cl) - 0.9, hr - 1.35, 0.8)
		# montant du cadre côté ligne
		RemonteeKit.boite_en(g, Vector3(0.7, h_av, 0.7), Vector3(sx * (hx - 0.2), hr + h_av * 0.5, z_av), "beton")
	# fond : voile de béton de l'attique, cubes du soubassement au toit
	_faces(g, [[Vector3(-hx, hr, z_ar), Vector3(hx, hr, z_ar), Vector3(hx, hr + h_ar, z_ar), Vector3(-hx, hr + h_ar, z_ar)]], "beton")
	_cubes(g, Vector3(-hx + 0.5, 1.2, z_ar + sg * 0.20), Vector3.RIGHT, Vector3.UP, 2.0 * hx - 1.0, hr + h_ar - 1.4, 0.8)
	# pignon côté ligne, au-dessus du passage des cabines : verrière à meneaux dans le cadre
	RemonteeKit.boite_en(g, Vector3(2.0 * hx - 1.1, h_av - 0.5, 0.06), Vector3(0, hr + (h_av - 0.5) * 0.5, z_av), "vitre_teintee")
	var n_m: int = int((2.0 * hx - 1.1) / 1.8)
	for k in range(1, n_m):
		RemonteeKit.boite_en(g, Vector3(0.10, h_av - 0.5, 0.10), Vector3(lerpf(-hx + 0.55, hx - 0.55, float(k) / n_m), hr + (h_av - 0.5) * 0.5, z_av), "noir_mat")
	RemonteeKit.boite_en(g, Vector3(2.0 * hx - 1.1, 0.10, 0.10), Vector3(0, hr + (h_av - 0.5) * 0.5, z_av), "noir_mat")


## Béton et verre, gare du haut : portique de béton épais côté ligne, toit-terrasse plat à garde-corps.
static func _beton_verre_haut(g: Node3D, hx: float, hr: float, z_av: float, z_ar: float, sg: float) -> void:
	var zm: float = (z_av + z_ar) * 0.5
	var lz: float = absf(z_ar - z_av)
	RemonteeKit.boite_en(g, Vector3(2.0 * hx + 1.0, 0.5, lz + 1.0), Vector3(0, hr + 0.25, zm), "beton")
	# portique : linteau et deux jambages en avant du mur
	RemonteeKit.boite_en(g, Vector3(2.0 * hx + 2.4, 1.3, 1.6), Vector3(0, hr - 0.15, z_av - sg * 1.2), "beton")
	for sx in [-1.0, 1.0]:
		RemonteeKit.boite_en(g, Vector3(0.9, hr - 0.8, 1.6), Vector3(sx * (hx + 0.75), (hr - 0.8) * 0.5, z_av - sg * 1.2), "beton")
	# garde-corps de la terrasse
	var y: float = hr + 0.5
	var c: Array = [Vector3(-hx - 0.3, y, z_av - sg * 0.3), Vector3(hx + 0.3, y, z_av - sg * 0.3), Vector3(hx + 0.3, y, z_ar + sg * 0.3), Vector3(-hx - 0.3, y, z_ar + sg * 0.3)]
	for k in range(4):
		_garde_corps(g, c[k], c[(k + 1) % 4])


## Voûte de bois : coque en arc d'ellipse d'axe parallèle à la ligne, portée par des arcs de lamellé-collé, neige sur
## le dessus ; pignon vitré à résille de bois côté ligne (ouvert au passage des cabines), pignon de bois au fond ;
## les rives descendent à 2,8 m du sol de part et d'autre de la salle (on passe dessous pour gagner les portes).
static func _voute_bois(lg: LigneRemontee, g: Node3D, hx: float, hr: float, z_av: float, z_ar: float, sg: float) -> void:
	var W: float = hx + 4.0
	var y0: float = 2.8
	var H: float = hr + 3.4
	var z0: float = z_av - sg * 2.6           # débord côté ligne
	var z1: float = z_ar + sg * 1.2
	var zc: float = (z0 + z1) * 0.5
	var l: float = absf(z1 - z0)
	_arc(g, W, y0, H, zc, l, 0.24, 0.0, "bardage_clair")
	_arc(g, W, y0, H, zc, l - 0.3, 0.26, -0.25, "neige_damee", 12, PI * 0.20, PI * 0.80)
	# bardeaux sur les reins de la voûte, sous la neige
	_arc(g, W, y0, H, zc, l - 0.1, 0.06, -0.15, "toit_brun", 5, 0.0, PI * 0.20)
	_arc(g, W, y0, H, zc, l - 0.1, 0.06, -0.15, "toit_brun", 5, PI * 0.80, PI)
	# arcs de lamellé-collé, pieds jusqu'au sol hors des baies de porte
	var zp: Array = lg.porte_3s(true)
	var n_a: int = maxi(2, int(l / 5.0))
	for k in range(n_a + 1):
		var z: float = lerpf(z0 + sg * 0.25, z1 - sg * 0.25, float(k) / n_a)
		_arc(g, W, y0, H, z, 0.32, 0.75, 0.48, "dent_bois")
		var zpm: float = (float(zp[0]) + float(zp[1])) * 0.5
		if absf(z - zpm) > 3.2:
			for sx in [-1.0, 1.0]:
				RemonteeKit.boite_en(g, Vector3(0.75, y0 + 0.6, 0.32), Vector3(sx * (W - 0.45), (y0 + 0.6) * 0.5 - 0.3, z), "dent_bois")
	var haut: Callable = func(x: float) -> float: return Habillage3S._y_voute(x, W - 0.15, y0, H - 0.15)
	# pignon côté ligne : verre, poteaux et lisses de bois ; ouvert sous hr entre les murs de la salle
	var zf: float = z_av - sg * 0.9
	_voile_z(g, -hx, hx, hr + 0.3, haut, zf, "vitre_teintee", false)
	for sx in [-1.0, 1.0]:
		_voile_z(g, sx * hx, sx * (W - 0.2), -0.3, haut, zf, "vitre_teintee", false)
	var n_p: int = int(2.0 * W / 2.4)
	for k in range(1, n_p):
		var x: float = lerpf(-W, W, float(k) / n_p)
		var yb: float = hr + 0.3 if absf(x) < hx - 0.1 else -0.3
		var yh: float = float(haut.call(x)) - 0.1
		if yh > yb + 0.3:
			RemonteeKit.boite_en(g, Vector3(0.16, yh - yb, 0.20), Vector3(x, (yh + yb) * 0.5, zf), "bardage_clair")
	var y: float = 1.1
	while y < H - 0.6:
		var xl: float = (W - 0.3) * sqrt(maxf(0.0, 1.0 - pow(maxf(0.0, y - y0) / (H - 0.15 - y0), 2.0)))
		if y > hr + 0.4:
			RemonteeKit.boite_en(g, Vector3(2.0 * xl, 0.10, 0.07), Vector3(0, y, zf - sg * 0.12), "bardage_clair")
		elif xl > hx + 0.4:
			for sx in [-1.0, 1.0]:
				RemonteeKit.boite_en(g, Vector3(xl - hx, 0.10, 0.07), Vector3(sx * (hx + xl) * 0.5, y, zf - sg * 0.12), "bardage_clair")
		y += 0.55
	RemonteeKit.boite_en(g, Vector3(2.0 * hx + 0.4, 0.30, 0.24), Vector3(0, hr + 0.3, zf), "bois_meleze")
	# pignon du fond : bardage de bois plein, au-dessus et de part et d'autre du mur de béton
	var zr: float = z_ar + sg * 0.7
	_voile_z(g, -hx, hx, hr - 0.2, haut, zr, "bois_meleze")
	for sx in [-1.0, 1.0]:
		_voile_z(g, sx * (hx - 0.1), sx * (W - 0.2), -0.3, haut, zr, "bois_meleze")


## Halle légère (ESTIMÉ : pas de reportage de la ligne) : portiques d'acier extérieurs, toit mince cintré en travers,
## bandeau vitré continu entre les murs et le toit, auvent côté ligne.
static func _halle_verre(g: Node3D, hx: float, hr: float, z_av: float, z_ar: float, sg: float) -> void:
	var W: float = hx + 1.6
	var y0: float = hr + 1.2
	var H: float = hr + 3.0
	var z0: float = z_av - sg * 3.0
	var z1: float = z_ar + sg * 0.8
	var zc: float = (z0 + z1) * 0.5
	var l: float = absf(z1 - z0)
	_arc(g, W, y0, H, zc, l, 0.16, 0.0, "blanc_plaque", 14)
	_arc(g, W, y0, H, zc, l - 0.2, 0.20, -0.18, "neige_damee", 10, PI * 0.12, PI * 0.88)
	var haut: Callable = func(x: float) -> float: return Habillage3S._y_voute(x, W, y0, H) - 0.1
	# bandeau vitré entre le haut des murs et le toit, sur les deux longs côtés et les deux pignons
	for sx in [-1.0, 1.0]:
		var x: float = sx * (hx + 0.13)
		var yh: float = float(haut.call(x))
		_faces(g, [[Vector3(x, hr, z_av), Vector3(x, hr, z_ar), Vector3(x, yh, z_ar), Vector3(x, yh, z_av)]], "vitre_teintee", false)
		RemonteeKit.boite_en(g, Vector3(0.12, 0.12, absf(z_ar - z_av)), Vector3(x, hr + 0.06, (z_av + z_ar) * 0.5), "galva_pylone")
	for z in [z_av, z_ar]:
		_voile_z(g, -hx, hx, hr, haut, z, "vitre_teintee", false)
	# portiques : deux poteaux d'acier hors des murs et un arc sous le toit, tous les 6 m environ
	var n_a: int = maxi(2, int(l / 6.0))
	for k in range(n_a + 1):
		var z: float = lerpf(z0 + sg * 0.2, z1 - sg * 0.2, float(k) / n_a)
		_arc(g, W, y0, H, z, 0.24, 0.45, 0.30, "galva_pylone", 14)
		if (z - z_av) * sg > -0.5:
			for sx in [-1.0, 1.0]:
				RemonteeKit.boite_en(g, Vector3(0.30, y0 + 0.3, 0.24), Vector3(sx * (W - 0.35), (y0 + 0.3) * 0.5 - 0.15, z), "galva_pylone")
				RemonteeKit.poutre(g, Vector3(sx * (W - 0.35), hr * 0.55, z), Vector3(sx * (hx + 0.2), hr * 0.55, z), 0.16, 0.16, "galva_pylone")
	# meneaux du bandeau
	var n_m: int = maxi(2, int(absf(z_ar - z_av) / 2.0))
	for sx in [-1.0, 1.0]:
		var x: float = sx * (hx + 0.13)
		var yh: float = float(haut.call(x))
		for k in range(n_m + 1):
			RemonteeKit.boite_en(g, Vector3(0.08, yh - hr, 0.08), Vector3(x, (yh + hr) * 0.5, lerpf(z_av, z_ar, float(k) / n_m)), "galva_pylone")
