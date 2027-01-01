extends Node3D
## Garage de véhicules sur UN rail continu : ils quittent la gare par un aiguillage, se suivent sur le rail et en
## ressortent par l'autre bout, toujours en marche avant, comme sur une boucle. Du dessin et de quoi buter dedans : le calcul
## du rangement (RangementCalcul) décide seul de ce qui rentre et de ce qui sort ; ici, on montre où sont ces véhicules.
## Sert à toute remontée qui sait donner son rail :
##   poser(ligne, calcul, garage du calcul, en bas, {"pts": points du rail, repère de la ligne, de l'aiguillage d'entrée à
##     celui de sortie, "debut": m où peut attendre le dernier, "fin": m où attend le premier}, encombrement [long, large])
## Premier rentré, premier ressorti (RangementCalcul.dessine). Les véhicules sont dessinés en lots ; ceux qui franchissent
## un aiguillage, celui où un joueur est assis et celui dont il s'approche à pied sont les vrais (portes, sièges, corps).

const PORTEE: float = 170.0
const PRES: float = 16.0                   # m : au-delà, véhicules allégés
const V_RAIL: float = 1.0                  # m/s (pneus de contour : 1 m/s, reportage)
const T_GUET: float = 14.0                 # s : au-delà, le premier attend au guet
const A_RAIL: float = 0.35                 # m/s², arrêt contre le précédent — ESTIMÉ
const JEU: float = 0.03
var portes_ouvertes: bool = false          # télécabine de 1974 : les cabines sont rangées portes ouvertes (témoignage d'un habitué)
const PAS: float = 0.25                    # m, table de la courbe
const N_BLOCS: int = 10

var lg: LigneRemontee = null
var c: RefCounted = null
var g: int = 0
var aval: bool = true
var longueur: float = 0.0
var debut: float = 0.0
var fin: float = 0.0
var guet: float = 0.0                      # à la sortie, m où le premier guette une place du câble, porte ouverte (fin sauf mention)
var enc: Vector2 = Vector2(2.24, 1.90)
var _t: Array = []                         # repère du véhicule tous les PAS m
var _ecart: PackedFloat32Array = PackedFloat32Array()   # m de rail à laisser derrière un véhicule arrêté là
var _suite: PackedFloat32Array = PackedFloat32Array()
var places: PackedFloat32Array = PackedFloat32Array()   # la première est la plus proche de la sortie
var file: Array = []                       # [m parcourus, vitesse] du premier au dernier
var numeros: Array = []                    # leurs numéros dans la ligne
var _reels: Dictionary = {}                # numéro → ouverture des portes
var _occupe: int = -1
const L_AIG: float = 9.0                   # m de rail, à chaque bout, où roulent les vrais véhicules
const V_PORTES: float = 0.5                # ouverture par seconde
var _gros: Array = []                      # MultiMesh des véhicules proches, puis lointains
var _loin: Array = []
const N_NUMEROS: int = 24                  # véhicules proches qui portent leur vrai numéro
var _plaques: Array = []                   # [nœud, numéro montré]
var _lots: Node3D = Node3D.new()
var _blocs: Array = []
var _cam: Vector3 = Vector3.INF
var _a_jour: bool = false
var _boite: AABB = AABB()


static func poser(l: LigneRemontee, calcul: RefCounted, garage: int, en_bas: bool, chemin: Dictionary, encombrement: Vector2) -> Node3D:
	var n: Node3D = load("res://scripts/garage_rail.gd").new()
	n.name = "GarageRail%d" % garage
	n.lg = l
	n.c = calcul
	n.g = garage
	n.aval = en_bas
	n.enc = encombrement
	n.portes_ouvertes = l.trainage != null
	n._tracer(chemin)
	l.add_child(n)
	return n


func _ready() -> void:
	add_child(_lots)
	_modeles()
	var corps: StaticBody3D = StaticBody3D.new()
	corps.collision_layer = CollisionsJeu.COUCHE_DECOR
	corps.collision_mask = 0
	add_child(corps)
	var f: BoxShape3D = BoxShape3D.new()
	f.size = Vector3(enc.y, maxf(_boite.size.y * 0.5, 0.5), enc.x)
	for _i in N_BLOCS:
		var s: CollisionShape3D = CollisionShape3D.new()
		s.shape = f
		s.disabled = true
		corps.add_child(s)
		_blocs.append(s)


# --- rail ------------------------------------------------------------------------------------------------
func _tracer(ch: Dictionary) -> void:
	var cu: Curve3D = Curve3D.new()
	cu.bake_interval = 0.1
	for p in ch["pts"]:
		cu.add_point(p)
	longueur = cu.get_baked_length()
	var n: int = int(longueur / PAS) + 1
	for k in n + 1:
		var s: float = minf(k * PAS, longueur)
		var h: Vector3 = cu.sample_baked(minf(s + 0.35, longueur)) - cu.sample_baked(maxf(s - 0.35, 0.0))
		_t.append(Transform3D(Basis.looking_at(Vector3(h.x, 0.0, h.z).normalized()), cu.sample_baked(s)))
	for k in n + 1:
		var e: float = enc.x + JEU
		while e < enc.x * 2.0 and k * PAS - e > 0.0 and _touche(k * PAS, k * PAS - e):
			e += 0.05
		_ecart.append(e)
	# (sortie : jusqu'où suivre celui de devant sans avoir à reculer quand il entre dans un virage)
	_suite.resize(_ecart.size())
	var bas: float = INF
	for k in range(_ecart.size() - 1, -1, -1):
		bas = minf(bas, k * PAS - _ecart[k])
		_suite[k] = bas
	debut = float(ch.get("debut", 0.0))
	fin = minf(float(ch.get("fin", longueur)), longueur)
	guet = clampf(float(ch.get("guet", fin)), fin, longueur)
	var x: float = fin
	while x >= debut:
		# (« vides » : bouts de rail où personne ne s'arrête, l'ouverture d'un mur par exemple)
		var saute: bool = false
		for v in ch.get("vides", []):
			if x > float(v[0]) and x < float(v[1]):
				x = float(v[0])
				saute = true
		if saute:
			continue
		places.append(x)
		x -= ecart(x)


func ici(s: float) -> Transform3D:
	var k: float = clampf(s / PAS, 0.0, _t.size() - 1.001)
	return (_t[int(k)] as Transform3D).interpolate_with(_t[int(k) + 1], k - int(k))


func ecart(s: float) -> float:
	var k: float = clampf(s / PAS, 0.0, _ecart.size() - 1.001)
	return maxf(_ecart[int(k)], _ecart[int(k) + 1])


## Deux véhicules, l'un en a, l'autre en b (m), se touchent-ils (vus de dessus, le jeu compris) ?
func _touche(a: float, b: float) -> bool:
	return touchent(ici(a), ici(b), enc, JEU)


static func touchent(a: Transform3D, b: Transform3D, e: Vector2, jeu: float) -> bool:
	var d: Vector3 = b.origin - a.origin
	var hl: float = (e.x + jeu) * 0.5
	var hw: float = (e.y + jeu) * 0.5
	for ax in [a.basis.x, a.basis.z, b.basis.x, b.basis.z]:
		if absf(d.dot(ax)) > hl * (absf(a.basis.z.dot(ax)) + absf(b.basis.z.dot(ax))) + hw * (absf(a.basis.x.dot(ax)) + absf(b.basis.x.dot(ax))):
			return false
	return true


# --- véhicules -------------------------------------------------------------------------------------------
func _modeles() -> void:
	var v0: VehiculeRemontee = lg._vehicules[0][0]
	if portes_ouvertes:
		v0.portes(1.0)                         # (la ligne lui redonne son ouverture à l'image suivante)
	for loin in [false, true]:
		var groupes: Dictionary = {}
		for mi in v0.find_children("*", "MeshInstance3D", true, false):
			if mi.mesh == null or not LigneRemontee._visible_sous(mi, v0) or mi.has_meta("relais_lod") or mi.has_meta("numero_format") or loin and lg._sous_detail(mi, v0):
				continue
			var k: int = mi.material_override.get_instance_id() if mi.material_override != null else 0
			if not groupes.has(k):
				groupes[k] = [mi.material_override, []]
			groupes[k][1].append([LigneRemontee._maillage_loin(mi.mesh) if loin else mi.mesh, LigneRemontee._relatif(v0, mi)])
		for k in groupes:
			var m: Mesh = LigneRemontee._fondre_pieces(groupes[k][1])
			if not lg.sens_droite:
				m = lg._maillage_miroir(m)
			_boite = m.get_aabb() if _boite.size == Vector3.ZERO else _boite.merge(m.get_aabb())
			var mm: MultiMesh = MultiMesh.new()
			mm.transform_format = MultiMesh.TRANSFORM_3D
			mm.mesh = m
			mm.instance_count = maxi(places.size() + 2, 1)
			mm.visible_instance_count = 0
			var mmi: MultiMeshInstance3D = MultiMeshInstance3D.new()
			mmi.multimesh = mm
			mmi.material_override = groupes[k][0]
			mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			_lots.add_child(mmi)
			(_loin if loin else _gros).append(mm)


func _process(delta: float) -> void:
	if not is_instance_valid(lg) or not lg.pret:
		return                                 # (ligne qui tourne avant la fin de sa construction ; démolie, elle emporte ce rail)
	var change: bool = _suivre(delta)
	numeros = (c.au_garage[g] as Array).slice(0, file.size()) if g < c.au_garage.size() else []
	change = _vrais(delta) or change
	var cam: Camera3D = get_viewport().get_camera_3d()
	var p: Vector3 = to_local(cam.global_position) if cam != null else Vector3.INF
	_lots.visible = p.distance_to(ici(fin).origin) < PORTEE and not file.is_empty()
	if not _lots.visible:
		_a_jour = false
	elif change or not _a_jour or p.distance_squared_to(_cam) > 1.0:
		_cam = p
		_dessiner()


## Suit la liste du calcul, puis fait rouler la file. Rend vrai si un véhicule a bougé.
func _suivre(delta: float) -> bool:
	var n: int = mini((c.au_garage[g] as Array).size() if g < c.au_garage.size() else 0, places.size())
	var change: bool = n != file.size()
	var d: int = n - file.size()
	if d > 1 or lg.vitesse_reelle <= 0.0 and d != 0 or d < -1:
		file.clear()                            # (rangée ou rouverte d'un coup, loin de tout joueur)
		for k in n:
			file.append([places[k], 0.0])
	elif d == 1:
		file.append([0.0, float(c.vq[g])])
	elif d == -1:
		file.pop_front()
	var sort_: bool = c.etat == c.REMET and lg.vitesse_reelle > 0.0
	var attente: float = c.attente_sortie(g) / maxf(lg.regime(), 0.05) if sort_ else INF
	var v_q: float = maxf(float(c.vq[g]), 0.3)
	for k in file.size():
		var e: Array = file[k]
		var but: float = places[k]
		if k == 0 and sort_:
			but = longueur
		if k > 0:
			var x: float = file[k - 1][0]
			but = minf(but if not sort_ else guet, x - ecart(x) if not sort_ else _suite[clampi(int(x / PAS), 0, _suite.size() - 1)])
		var reste: float = but - float(e[0])
		if reste <= 0.002:
			e[1] = 0.0
			continue
		var v: float = minf(minf(float(e[1]) + A_RAIL * delta, V_RAIL), sqrt(2.0 * A_RAIL * reste))
		if k == 0 and sort_:
			# (jusqu'au guet à l'allure du rail ; de là, freinage régulier qui l'amène à l'aiguillage à la vitesse du contour,
			# à l'instant où passe la place vide)
			var r: float = longueur - float(e[0])
			var va: float = 2.0 * r / maxf(attente, 0.05) - v_q
			if va < v_q:
				va = r / maxf(attente, 0.05)
			if float(e[0]) < guet - 0.01:
				va = maxf(va, sqrt(2.0 * A_RAIL * (guet - float(e[0]))))
			elif attente > T_GUET and float(e[1]) < 0.05:
				va = 0.0
			v = minf(minf(float(e[1]) + A_RAIL * delta, V_RAIL), va)
		e[1] = v
		e[0] = minf(float(e[0]) + maxf(v, 0.02 if k > 0 or not sort_ else 0.0) * delta, but)
		change = true
	# (l'aiguillage ne laisse passer une place vide du câble que si le premier de la file est là pour la prendre)
	c.sortie_prete[g] = not sort_ or file.is_empty() or longueur - float(file[0][0]) <= v_q * (attente + 0.7)
	return change


func _dessiner() -> void:
	_a_jour = true
	var np: int = 0
	var nl: int = 0
	var proches: Array = []
	for k in file.size():
		if k < numeros.size() and _reels.has(numeros[k]):
			continue
		var t: Transform3D = ici(file[k][0])
		var d2: float = t.origin.distance_squared_to(_cam)
		if d2 < PRES * PRES:
			for mm in _gros:
				mm.set_instance_transform(np, t)
			np += 1
			proches.append([d2, t, numeros[k] if k < numeros.size() else -1])
		else:
			for mm in _loin:
				mm.set_instance_transform(nl, t)
			nl += 1
	for mm in _gros:
		mm.visible_instance_count = np
	for mm in _loin:
		mm.visible_instance_count = nl
	proches.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	_numeroter(proches)
	for k in N_BLOCS:
		var s: CollisionShape3D = _blocs[k]
		s.disabled = k >= proches.size()
		if not s.disabled:
			s.transform = (proches[k][1] as Transform3D).translated_local(Vector3(0, _boite.position.y + _boite.size.y * 0.27, 0))


## Numéros des véhicules en lot : le lot ne dessine qu'un modèle, chacun des plus proches reçoit ses plaques.
func _numeroter(proches: Array) -> void:
	for k in N_NUMEROS:
		if k >= proches.size() or int(proches[k][2]) < 0:
			if k < _plaques.size():
				(_plaques[k][0] as Node3D).visible = false
			continue
		var i: int = proches[k][2]
		if k >= _plaques.size():
			var n: Node3D = Node3D.new()
			var v0: Node3D = lg._vehicules[0][0]
			var mir: Transform3D = Transform3D.IDENTITY if lg.sens_droite else Transform3D(Basis.from_scale(Vector3(-1, 1, 1)), Vector3.ZERO)
			for mi in v0.find_children("*", "MeshInstance3D", true, false):
				if mi.has_meta("numero_format"):
					var p: MeshInstance3D = MeshInstance3D.new()
					p.material_override = mi.material_override
					p.transform = mir * LigneRemontee._relatif(v0, mi)
					p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
					p.set_meta("source", [mi.get_meta("numero_format"), mi.get_meta("numero_taille")])
					n.add_child(p)
			_lots.add_child(n)
			_plaques.append([n, -1])
		var pl: Array = _plaques[k]
		(pl[0] as Node3D).visible = true
		(pl[0] as Node3D).transform = proches[k][1]
		if int(pl[1]) != i:
			pl[1] = i
			var no: int = (lg._vehicules[i][0] as VehiculeRemontee).numero
			for p2 in (pl[0] as Node3D).get_children():
				var so: Array = p2.get_meta("source")
				(p2 as MeshInstance3D).mesh = RemonteeKit.maillage_texte(String(so[0]) % no, int(so[1][0]), float(so[1][1]), 2.0)


## Un véhicule est-il entre le garage et l'aiguillage de sortie ? (la porte reste ouverte)
func en_passage() -> bool:
	return not file.is_empty() and float(file[0][0]) > fin + 0.3


## Le véhicule i est-il, vrai ou en lot, sur ce rail ?
func porte(i: int) -> bool:
	return g < c.au_garage.size() and (_reels.has(i) or i in c.au_garage[g] and (c.au_garage[g] as Array).find(i) >= numeros.size())


## Place de chaque véhicule rangé ici (monde) : bancs.
func vus() -> Dictionary:
	var r: Dictionary = {}
	for k in mini(file.size(), numeros.size()):
		r[numeros[k]] = global_transform * ici(file[k][0]).origin
	return r


## Vrais véhicules sur le rail : pose, portes, corps. Rend vrai si leur liste a changé.
func _vrais(delta: float) -> bool:
	if not lg.jumele() and lg.roule:
		var r: RemonteesDomaine = lg.get_parent() as RemonteesDomaine
		var b: Array = r.vehicule_du_skieur() if r != null else []
		_occupe = int(b[1]) if not b.is_empty() and b[0] == lg else -1
		var p: Vector3 = to_local(r.skieur.global_position) if r != null and r.skieur != null and r.skieur.is_inside_tree() else Vector3.INF
		var pres: int = -1
		var m: float = 25.0
		if _occupe < 0 and p != Vector3.INF:
			for k in numeros.size():
				var o: Vector3 = ici(file[k][0]).origin
				var d2: float = Vector2(o.x - p.x, o.z - p.z).length_squared()
				if d2 < m:
					m = d2
					pres = numeros[k]
		var avant: Array = _reels.keys()
		for k in numeros.size():
			var i: int = numeros[k]
			var s: float = file[k][0]
			var vu: bool = _lots.visible or i == _occupe
			var assis_ou_pres: bool = i == _occupe or i == pres and m < 9.0
			if not (vu and (s < L_AIG or s > longueur - L_AIG or i == _occupe or i == pres) or i == _occupe):
				# (portes encore ouvertes : il ne repasse en lot qu'une fois refermé)
				if not (_reels.has(i) and vu and float(_reels[i]) > 0.0 and not portes_ouvertes):
					if _reels.erase(i):
						(lg._vehicules[i][0] as Node3D).position = Vector3(0.0, -2000.0, 0.0)
						lg._corps_actif(i, false)
					continue
			if not _reels.has(i):
				_reels[i] = 1.0 if s < 1.0 or portes_ouvertes else 0.0
				lg._cacher_loin(i, false)
				if lg._lod_mm.size() == 2:
					lg._lod_niveau(i, 0, 0.0)
			var ouvert: bool = portes_ouvertes or s < 0.5 or s > longueur - 3.0 or assis_ou_pres and absf(float(file[k][1])) < 0.02 and s >= debut - 0.1
			_reels[i] = move_toward(float(_reels[i]), 1.0 if ouvert else 0.0, V_PORTES * delta)
			_poser_vrai(i, ici(s), _reels[i], delta)
		for i in _reels.keys():
			if not i in numeros:
				_reels.erase(i)                # (ressorti : la ligne le reprend)
		return avant != _reels.keys()
	return false


func _poser_vrai(i: int, t: Transform3D, portes: float, delta: float) -> void:
	var v: VehiculeRemontee = lg._vehicules[i][0]
	var sx: float = 1.0 if lg.sens_droite else -1.0
	v.transform = Transform3D(t.basis * Basis.from_scale(Vector3(sx, 1, 1)), t.origin)
	v.inclinaison(0.0)
	v.ouvrir_pince(1.0)
	v.balancer(delta, true, false)
	if v.cabine:
		v.portes(portes)
	else:
		v.garde_corps(0.0)
	if i < lg._corps.size() and lg._corps[i] != null:
		var pv: Vector3 = Vector3(v.pivot.x * sx, v.pivot.y, v.pivot.z)
		(lg._corps[i][0] as Node3D).transform = t * Transform3D(Basis.from_euler(Vector3(v.phi, 0.0, v.psi * sx)), pv) * Transform3D(Basis.IDENTITY, -pv)
		lg._corps_actif(i, true)
		lg._portes_corps(i, portes > 0.5)


func montres() -> int:
	return file.size()


func _exit_tree() -> void:
	if c != null and g < c.sortie_prete.size():
		c.sortie_prete[g] = true
