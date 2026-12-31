extends RefCounted
## Signalisation aux usagers le long des remontées (21/12/2026, photos prises sur place et règlements d'exploitation :
## docs/SIGNALETIQUE.md) : plaques sur les pylônes et sur poteaux, numéros en tête de fût, disque « arrivée à X m »,
## banderole à chevrons de la file. Tout est CALCULÉ d'après la ligne construite : côté du brin de montée, face au passager
## qui monte, hauteur des yeux, distance réelle jusqu'au point où le jeu lâche la perche ou fait descendre du siège.
## Un maillage par pylône ou par gare (matière partagée : PanneauxAtlas), portée PORTEE ; au-delà, une silhouette de toute
## la ligne en un seul maillage. Construit avec la ligne, sur son fil.

const Atlas: GDScript = preload("res://scripts/panneaux_atlas.gd")
const VirageTkd: GDScript = preload("res://scripts/virage_tkd.gd")

const PORTEE: float = 85.0                # faces (m)
const PORTEE_WEB: float = 55.0
const L_TK: float = 0.42                  # largeur des plaques de téléski (photos : à peine plus que le fût)
const L_TS: float = 0.56                  # télésièges et gares
const Y_TK: float = 2.30                  # milieu de la plaque du bas, au-dessus du matelas (ESTIMÉ sur photos : 2,2 à 2,6 m)
const GAB_MONTEE_TK: float = 0.55         # demi-gabarit du skieur tiré et de sa perche
const GAB_DESCENTE_TK: float = 0.32       # perche vide qui redescend
const JEU_SIEGE: float = 0.30             # entre une plaque et le bord d'un siège qui balance
const D_CONSIGNES: float = 70.0           # au-delà, garde-corps et spatules quittent le dernier pylône pour un poteau
const D_ANNONCE: float = 150.0            # dernier pylône plus loin que cela : distance annoncée sur le poteau des consignes
## Téléskis à perches débrayables, passage raide annoncé au pylône qui le précède (photos) : pente de la trace mesurée sur
## PAS_PENTE m, au moins PENTE_RAIDE sur au moins L_RAIDE m. Seuils ESTIMÉS (aucun texte trouvé) : docs/SIGNALETIQUE.md.
const PENTE_RAIDE: float = 0.50             # (« >50% » écrit sur la plaque photographiée)
const PAS_PENTE: float = 20.0
const L_RAIDE: float = 30.0
const D_RAIDE: float = 120.0              # pylône plus loin que cela du passage : jalon au bord de la trace
const D_JALON_MIN: float = 6.0            # du point de départ
## Plaque et jalon, proportions des photos ; hauteurs au-dessus de la neige (ESTIMÉ).
const L_PENTE: float = 0.46
const BAS_PENTE: float = 1.10
const H_JALON: float = 1.95
const VIRAGE_MINI: float = 0.05           # rad : triangle de virage (3°)

var lg: LigneRemontee
var poses: Array = []                     # bancs : {genre, p (repère de la ligne), n, w, h, valeur, gare}
var stops: PackedVector3Array = PackedVector3Array()      # pieds des panneaux d'arrêt d'urgence (repère de la ligne)
var triangles: int = 0
var appels: int = 0
var _lots: Array = []                     # [Lot, nom]
var _loin: RefCounted = null
var _s: float = 1.0                       # côté extérieur du brin de montée
var _xb: float = 0.0


static func poser(l: LigneRemontee) -> void:
	# (3S, téléphérique, funitel, funiculaire : gares et pylônes d'un autre dessin)
	if l.tricable() or l.famille == "cabine_tph" or l.famille == "cabine_funi" or l.funitel():
		return
	var p: RefCounted = (load("res://scripts/panneaux_remontees.gd") as GDScript).new()
	p.lg = l
	await p._construire()


func _construire() -> void:
	_loin = Atlas.Lot.new()
	_xb = lg._x_brin(true)
	_s = signf(_xb)
	if lg.teleski():
		_teleski()
	elif not lg.famille.begins_with("cabine"):
		_telesiege()
	else:
		_telecabine()
	var web: bool = OS.has_feature("web")
	for e in _lots:
		if (e[0].I as PackedInt32Array).is_empty():
			continue
		triangles += e[0].triangles()
		appels += 1
		lg._enfant(e[0].noeud(e[1], PORTEE_WEB if web else PORTEE))
		await lg._pause("panneaux")
	if not web and not (_loin.I as PackedInt32Array).is_empty():
		triangles += _loin.triangles()
		appels += 1
		_loin.o = Vector3.ZERO if _loin.o == Vector3.INF else _loin.o
		var mi: MeshInstance3D = _loin.noeud("PanneauxLoin", lg.longueur_h() * 0.5 + 400.0)
		mi.set_meta("portee_loin", true)
		lg._enfant(mi)
	# (variable de script, et non set_meta : la ligne est dans l'arbre et l'on est souvent sur son fil de construction)
	lg.panneaux = [poses, appels, triangles, stops]


func _lot(nom: String) -> RefCounted:
	var l: RefCounted = Atlas.Lot.new()
	_lots.append([l, nom])
	return l


# --- pièces ----------------------------------------------------------------------------------------------------------

func _noter(genre: String, b: Transform3D, w: float, h: float, valeur: float, gare: bool, uni: int, rempli: float = 0.94) -> void:
	poses.append({"genre": genre, "p": b.origin, "n": b.basis.z.normalized(), "w": w, "h": h, "valeur": valeur, "gare": gare})
	# silhouette : dans l'épaisseur de la plaque, donc cachée par elle de près
	if not gare:
		_loin.quad(b * Transform3D(Basis.IDENTITY, Vector3(0, 0, 0.006)), 2, Rect2((uni % 2) * 48 + 14, (uni / 2) * 32 + 10, 20, 12), w * rempli, h * rempli, true)


func _plaque(l: RefCounted, genre: String, b: Transform3D, w: float, gare: bool = false) -> void:
	l.plaque(b, Atlas.rang(genre), w, w * 4.0 / 3.0)
	_noter(genre, b, w, w * 4.0 / 3.0, NAN, gare, 0)


func _disque(l: RefCounted, genre: String, b: Transform3D, r: float, gare: bool = false) -> void:
	l.disque(b, Atlas.rang(genre), r)
	_noter(genre, b, r * 2.0, r * 2.0, NAN, gare, 1, 0.68)


## « Arrivée à X m », plaque du siège ou disque de téléski : distance écrite en chiffres.
func _arrivee(l: RefCounted, b: Transform3D, metres: int, siege: bool) -> void:
	if siege:
		var w: float = L_TS
		l.plaque(b, Atlas.rang("arrivee_siege"), w, w * 4.0 / 3.0)
		l.nombre(b * Transform3D(Basis.IDENTITY, Vector3(0, -w * 0.42, 0.015)), metres, w * 0.36, true)
		_noter("arrivee", b, w, w * 4.0 / 3.0, metres, false, 1)
	else:
		l.disque(b, Atlas.rang("arrivee_perche"), 0.26)
		l.nombre(b * Transform3D(Basis.IDENTITY, Vector3(0, -0.10, 0.015)), metres, 0.175, true)
		_noter("arrivee", b, 0.52, 0.52, metres, false, 1, 0.68)


## Poteau planté en (x, z), de l'altitude du sol à y_haut.
func _poteau(l: RefCounted, x: float, z: float, y_haut: float, coul: int = 5) -> void:
	var y: float = lg._sol(x, z)
	l.barre(Vector3(x, y - 0.6, z), Vector3(x, y_haut, z), 0.055, 0.055, coul)


static func arrondi(d: float) -> int:
	return roundi(d / 5.0) * 5 if d < 50.0 else roundi(d / 10.0) * 10


## Plaques empilées de haut en bas sur un fût d'axe x_fut (repère du pylône b), chacune tenue par deux colliers et leurs
## pattes (photos). `c0` : pose d'une plaque à hauteur nulle ; `r` : rayon du fût à ces hauteurs.
func _empiler(l: RefCounted, b: Transform3D, x_fut: float, r: float, c0: Transform3D, y_haut: float, genres: Array, w: float, dd: float = 0.0) -> void:
	var h: float = w * 4.0 / 3.0
	var y: float = y_haut
	for g in genres:
		var c: Transform3D = b * c0.translated(Vector3(0, y - h * 0.5, 0))
		if String(g) == "arrivee":
			# (distance comptée depuis la plaque : le fût penche)
			_arrivee(l, c, arrondi(dd + c.origin.z), true)
		else:
			_plaque(l, String(g), c, w)
		for dy in [-0.30, 0.30]:
			_patte(l, b, x_fut, r, c0, y - h * 0.5 + dy * h, w)
		y -= h + 0.05


## Collier autour du fût et patte jusqu'au dos de la plaque, sur toute sa largeur.
func _patte(l: RefCounted, b: Transform3D, x_fut: float, r: float, c0: Transform3D, y: float, w: float) -> void:
	l.collier(b * Transform3D(Basis.IDENTITY, Vector3(x_fut, y, 0)), r + 0.012, 0.055)
	var d: Transform3D = c0.translated(Vector3(0, y, 0))
	l.barre(b * (d * Vector3(-w * 0.46, 0, -0.012)), b * (d * Vector3(w * 0.46, 0, -0.012)), 0.05, 0.02, 5, b.basis.y.normalized())
	var ec: Vector3 = d * Vector3(0, 0, -0.012)
	for s in [-0.12, 0.12]:
		var p: Vector3 = d * Vector3(s * w, 0, -0.012)
		l.barre(b * Vector3(lerpf(x_fut, ec.x, 0.35), y, 0.0), b * p, 0.04, 0.02, 5)


## Pose (hauteur nulle) d'une plaque de largeur w contre un fût de rayon r, tournée de 20° vers le côté `cote` : son bord
## intérieur près de l'axe, le reste vers le passager (photos ; l'échelle, au milieu de la face aval, reste libre).
static func _contre_fut(cote: float, r: float, w: float) -> Transform3D:
	var a: float = cote * deg_to_rad(20.0)
	var n: Vector3 = Vector3(sin(a), 0, cos(a))
	var t: Vector3 = Vector3(cos(a), 0, -sin(a))
	return Transform3D(Basis(Vector3.UP, a), n * (r + 0.05) + t * cote * (w * 0.5 + 0.02))


## Rayon du fût d'un télésiège ou d'une télécabine à la hauteur y (repère du mât ; PyloneRemontee._fut, _fut_tsd).
static func _rayon(py: PyloneRemontee, y: float) -> float:
	if py._tsd:
		return (0.5417 if y < py.hauteur - 7.5 else lerpf(0.4226, 0.50, clampf((py.hauteur - y) / 7.5, 0.0, 1.0))) * py._k_tsd
	return lerpf(0.34, 0.37 + py.hauteur * 0.002, clampf(1.0 - y / maxf(py.hauteur, 1.0), 0.0, 1.0))


## Numéro en tête de fût : chiffres blancs sur plaque bleue (photos), dessus du fût, vers l'aval et vers l'amont.
func _numero(l: RefCounted, b: Transform3D, n: int, h: float) -> void:
	var w: float = h * 0.60 * str(n).length() + 0.10
	l.barre(b * Vector3(0, -h * 0.75, 0), b * Vector3(0, h * 0.62, 0), w, 0.02, 1, b.basis.x.normalized())
	for a in [0.0, PI]:
		l.nombre(b * Transform3D(Basis(Vector3.UP, a), Vector3.ZERO) * Transform3D(Basis.IDENTITY, Vector3(0, 0, 0.0145)), n, h, false)
	_noter("numero", b * Transform3D(Basis.IDENTITY, Vector3(0, 0, -0.006)), w, h * 1.3, n, false, 1)


## Numéro sous la tête d'un fût de télésiège ou de télécabine, côté descente, tenu par un collier.
func _numero_fut(l: RefCounted, py: PyloneRemontee, tete: Transform3D) -> void:
	if not PyloneTripode.forme(py.dessin).is_empty():
		return                      # (numéro peint par le dessin de la station : pas de plaque dans l'axe)
	var y: float = py.hauteur - 1.05
	var r: float = _rayon(py, y)
	var w: float = 0.18 * str(py.numero).length() + 0.10
	var c0: Transform3D = _contre_fut(-_s, r, w)
	_numero(l, tete * c0.translated(Vector3(0, y, 0)), py.numero, 0.30)
	_patte(l, tete, 0.0, r, c0, y, w)


# --- téléskis --------------------------------------------------------------------------------------------------------

## Distance le long de la ligne où le skieur lâche la perche (RemonteesDomaine._suivre_perche, LigneRemontee.arrivee).
func d_lacher() -> float:
	return lg.longueur_h() + lg.x_debarquement(false) - 1.0 - RemonteesDomaine.RECUL_PERCHE


## Rang du pylône posé à la distance d. (Pas d'après le nom du nœud : sur une ligne reconstruite, le moteur renomme les
## pylônes tant que les anciens ne sont pas effacés, et les panneaux suivants manquaient.)
func _indice(d: float) -> int:
	var r: int = 0
	for i in range(lg.pylones.size()):
		if absf(float(lg.pylones[i]["d"]) - d) < absf(float(lg.pylones[r]["d"]) - d):
			r = i
	return r


## Sens du virage de la ligne au pylône i (> 0 : vers la droite en montant).
func _virage(i: int) -> float:
	var P: Array = lg.pylones
	var L: float = lg.longueur_h()
	var x: float = float(P[i].get("x", 0.0))
	var d: float = float(P[i]["d"])
	var dp: float = float(P[i - 1]["d"]) if i > 0 else 0.0
	var xp: float = float(P[i - 1].get("x", 0.0)) if i > 0 else 0.0
	var dn: float = float(P[i + 1]["d"]) if i < P.size() - 1 else L
	var xn: float = float(P[i + 1].get("x", 0.0)) if i < P.size() - 1 else 0.0
	return atan2(xn - x, maxf(dn - d, 0.01)) - atan2(x - xp, maxf(d - dp, 0.01))


## Passages raides de la trace, du départ à d_fin : [début, fin, pente moyenne] (m, m, fraction). `sol` : altitude à d.
static func passages_raides(sol: Callable, d_fin: float, seuil: float = PENTE_RAIDE) -> Array:
	var r: Array = []
	var d: float = 0.0
	while d + PAS_PENTE <= d_fin:
		if (float(sol.call(d + PAS_PENTE)) - float(sol.call(d))) / PAS_PENTE >= seuil:
			# (deux passages séparés de moins de 20 m n'en font qu'un, si la pente moyenne reste au-dessus du seuil)
			if not r.is_empty() and (d <= float(r[-1][1]) or (d - float(r[-1][1]) < 20.0
					and float(sol.call(d + PAS_PENTE)) - float(sol.call(r[-1][0])) >= seuil * (d + PAS_PENTE - float(r[-1][0])))):
				r[-1][1] = d + PAS_PENTE
			else:
				r.append([d, d + PAS_PENTE, 0.0])
		d += 5.0
	r = r.filter(func(e: Array) -> bool: return float(e[1]) - float(e[0]) >= L_RAIDE)
	for e in r:
		e[2] = (float(sol.call(e[1])) - float(sol.call(e[0]))) / (float(e[1]) - float(e[0]))
	return r


## Pylône → passage raide qu'il annonce : le dernier avant le début du passage.
static func pylones_raides(pylones: Array, raides: Array) -> Dictionary:
	var r: Dictionary = {}
	for e in raides:
		var i: int = -1
		for k in range(pylones.size()):
			if float(pylones[k]["d"]) <= float(e[0]) + 2.0:
				i = k
		if i >= 0 and float(e[0]) - float(pylones[i]["d"]) <= D_RAIDE and not r.has(i):
			r[i] = e
	return r


## Panneau « forte pente » (photos) : plaque « >50% » et longueur du passage (calculée sur la trace, à 10 m près), sur un jalon
## jaune et noir planté dans la neige en (x, z).
func _forte_pente(l: RefCounted, x: float, z: float, e: Array) -> void:
	var p: Vector3 = Vector3(x, lg._sol(x, z), z)
	l.jalon(p, 0.024, [[-0.6, 0.09, 4], [0.09, 0.50, 3], [0.50, 0.84, 4], [0.84, H_JALON, 3]])
	var h: float = L_PENTE * Atlas.Lot.HAUT_PENTE / 96.0
	var b: Transform3D = Transform3D(Basis.IDENTITY, p + Vector3(0, BAS_PENTE + h * 0.5, 0.026))
	var m: int = roundi((float(e[1]) - float(e[0])) / 10.0) * 10
	l.plaque_pente(b, Atlas.rang("forte_pente"), L_PENTE)
	l.petits(b * Transform3D(Basis.IDENTITY, Vector3(0, -L_PENTE * 42.5 / 96.0, 0.0145)), "%dm" % m, "petits_noirs", L_PENTE * 31.0 / 96.0)
	_noter("forte_pente", b, L_PENTE, h, 50, true, 3)
	# (de loin : le bas de la plaque, dans son épaisseur, sans dépasser des côtés du triangle)
	_loin.quad(b * Transform3D(Basis.IDENTITY, Vector3(0, -h * 0.2, 0.006)), 2, Rect2(62, 42, 20, 12), L_PENTE * 0.6, h * 0.45, true)
	poses[-1]["longueur"] = m


## Hauteur du numéro d'un téléski à perches débrayables, là où rien ne le cache : sous la passerelle et au-dessus des plaques ;
## en tête de fût si la passerelle est trop basse pour cela (moins de `mini`, câble en compression).
static func _y_numero(py: PyloneRemontee, h_fut: float, mini_: float) -> float:
	var Y: Array = []
	for mt in [true, false]:
		if (py.cote == 0 or mt == (py.cote == 1)) and py.genre_poulie_tkd(mt) != "":
			Y.append(py._y_centre_poulie_tkd(mt) - 1.0)
	var y: float = h_fut - 1.55
	for yp in Y:
		y = minf(y, yp - 0.35)
	# (à côté de la bague d'emboîtement, PyloneRemontee._details_tkd_2026)
	for f in [0.70, 0.38]:
		if absf(y - h_fut * f) < 0.23:
			y = h_fut * f + (0.23 if y + 0.13 >= h_fut * f + 0.23 else -0.23)
	if y >= mini_:
		return y
	y = h_fut - 0.32
	return y if Y.all(func(yp: float) -> bool: return y - 0.13 > yp + 0.15) else mini_


## Repère du pylône tourné autour du fût vers le skieur qui arrive par le tronçon d'avant, là où la ligne vire beaucoup (le
## pylône suit la bissectrice).
func _repere_pylone(py: PyloneRemontee, d: float) -> Transform3D:
	var v: Vector3 = lg._point_brin(d, true) - lg._point_brin(maxf(d - 8.0, 0.0), true)
	var a: float = wrapf(atan2(-v.x, -v.z) - atan2(py.transform.basis.z.x, py.transform.basis.z.z), -PI, PI)
	if absf(a) < 0.35 or d < 2.0:
		return py.transform
	var f: Vector3 = Vector3(py.x_fut, 0, 0)
	return py.transform * Transform3D(Basis(Vector3.UP, a), f - Basis(Vector3.UP, a) * f)


func _teleski() -> void:
	var L: float = lg.longueur_h()
	var dl: float = d_lacher()
	var n: int = lg.pylones.size()
	var alt: int = 0
	var i_arr: int = -1
	for i in range(n):
		var reste: float = dl - float(lg.pylones[i]["d"])
		if reste >= 12.0:
			i_arr = i
	var raides: Dictionary = {}
	if lg.famille == "perche_debrayable":
		var R: Array = passages_raides(lg.terrain, dl)
		raides = pylones_raides(lg.pylones, R)
		# passage sans pylône juste avant : jalon seul au bord de la trace, là où elle se redresse
		var lj: RefCounted = _lot("Panneaux_pente") if R.size() > raides.size() else null
		for r in R:
			if not raides.values().has(r):
				var d: float = clampf(float(r[0]) - 4.0, D_JALON_MIN - lg.point_depart_teleski().z, dl)
				_forte_pente(lj, lg._point_brin(d, true).x + _s * (GAB_MONTEE_TK + L_PENTE * 0.5 + 0.15), -d, r)
	for e in lg._pyl:
		var py: PyloneRemontee = e[0]
		var l: RefCounted = _lot("Panneaux_%s" % py.name)
		var i: int = _indice(float(e[1]))
		var h_fut: float = py.hauteur if py.haut_fut <= 0.0 else py.haut_fut
		var y_num: float = INF
		var T: Transform3D = _repere_pylone(py, float(e[1]))
		if lg.famille != "perche_debrayable":
			_numero(l, py.transform * Transform3D(Basis.IDENTITY, Vector3(py.x_fut, h_fut + 0.20, 0)), py.numero, 0.26)
		elif not py.virage_tkd.is_empty():
			# (pylône de virage : plaque en tête du fût, le triangle juste au-dessus du matelas — photos)
			y_num = VirageTkd.Y_PANNEAUX
			_numero(l, py.transform * Transform3D(Basis.IDENTITY, Vector3(0, h_fut + 0.17, 0)), py.numero, 0.30)
		else:
			# (perches débrayables : chiffre noir peint sur le fût, face à la montée — photos)
			y_num = _y_numero(py, h_fut, 2.60 if absf(py.virage) > VIRAGE_MINI else 2.0)
			var rn: float = (lerpf(0.20, 0.19, y_num / (h_fut * 0.38)) if py.tkd_2026 and y_num < h_fut * 0.38 else lerpf(0.17, 0.13, y_num / h_fut)) + 0.007
			var bn: Transform3D = T * Transform3D(Basis.IDENTITY, Vector3(py.x_fut, y_num, 0))
			l.peinture(bn, MeshMerge.tableaux(RemonteeKit.maillage_texte(str(py.numero), 64, 0.0045, 4.0, HORIZONTAL_ALIGNMENT_CENTER, true), 0), rn, 4)
			_noter("numero", bn * Transform3D(Basis.IDENTITY, Vector3(0, 0, rn)), 0.15 * str(py.numero).length(), 0.22, py.numero, true, 1)
		if py.cote == -1 or not py.visible:
			continue
		# au plus près du brin de montée sans entrer dans le gabarit des perches (des deux brins)
		var xm: float = py._x_brin(true)
		var s: float = signf(xm - py.x_fut)
		var x: float = py.x_fut + s * 0.10
		for m in [true, false]:
			if py.cote != 0 and not m:
				continue
			var xc: float = py._x_brin(m)
			var g: float = (GAB_MONTEE_TK if m else GAB_DESCENTE_TK) + L_TK * 0.5
			if absf(x - xc) < g:
				x = xc + (signf(py.x_fut - xc) if absf(py.x_fut - xc) > 0.01 else -_s) * g
		var r_f: float = VirageTkd.R_FUT if not py.virage_tkd.is_empty() else (0.20 if py.tkd_2026 else 0.165)
		var z: float = 0.36 if not py.virage_tkd.is_empty() else 0.24
		# (dévers : hauteur comptée depuis la neige de la trace, pas depuis le pied du fût)
		var y: float = maxf(Y_TK, Y_TK + lg._sol(lg._point_brin(float(e[1]), true).x, py.position.z) - py.position.y)
		y = clampf(y, 2.15, maxf(2.15, py.hauteur - PyloneRemontee.DESSUS_BRAS_TELESKI - 0.95))
		# (angle réel du pylône posé, PyloneRemontee.virage ; le sens seul vient des pylônes voisins)
		var v: float = py.virage * signf(_virage(i))
		if absf(v) > VIRAGE_MINI:
			y = minf(y, maxf(y_num - 1.02, 1.45))
			# juste au-dessus du matelas (photos), les consignes au-dessus de lui
			var bt: Transform3D = T * Transform3D(Basis.IDENTITY, Vector3(x, y, z))
			l.triangle(bt, Atlas.rang("virage_d" if v > 0.0 else "virage_g"), 0.46)
			_patte(l, T, py.x_fut, r_f, Transform3D(Basis.IDENTITY, Vector3(x, 0, z)), y - 0.08, 0.30)
			_noter("virage_d" if v > 0.0 else "virage_g", bt, 0.46, 0.40, v, false, 3, 0.37)
			y += 0.54
		var genres: Array = []
		if i == 0:
			genres = ["pas_quitter"]
		elif i != i_arr or n <= 2:
			genres = ["slalom" if alt % 2 == 0 else "pas_lacher"]
			alt += 1
		if y_num < INF:
			# (sous le numéro)
			y = minf(y, y_num - 0.18 - L_TK * 2.0 / 3.0)
		if raides.has(i):
			# passage raide après ce pylône : jalon contre le fût, côté aval, à l'opposé de la trace (photos) ; pas d'autre plaque
			var pj: Vector3 = T * Vector3(py.x_fut - s * 0.17, 0, 0.42)
			_forte_pente(l, pj.x, pj.z, raides[i])
		elif not genres.is_empty():
			_empiler(l, T, py.x_fut, r_f, Transform3D(Basis.IDENTITY, Vector3(x, 0, z)), y + L_TK * 2.0 / 3.0, genres, L_TK)
	# disque « arrivée à X m » sur piquet jaune, entre le dernier pylône et la trace, à une distance RONDE du lâcher
	if n > 0 and i_arr >= 0:
		var dp: float = float(lg.pylones[i_arr]["d"])
		var X: int = arrondi(minf(dl - dp, 60.0))
		if float(X) > dl - dp + 0.5 and X > 10:
			X -= 5
		var da: float = dl - X
		var la: RefCounted = _lot("Panneaux_arrivee")
		var xa: float = lg._point_brin(da, true).x + _s * (GAB_MONTEE_TK + 0.24 + 0.15)
		var ya: float = lg._sol(xa, -da)
		la.barre(Vector3(xa, ya - 0.6, -da), Vector3(xa, ya + 1.95, -da), 0.05, 0.05, 3)
		_arrivee(la, Transform3D(Basis.IDENTITY, Vector3(xa, ya + 1.55, -da + 0.03)), X, false)
	_gare_aval_teleski()
	_gare_amont_teleski(L, dl)


## Départ : bâtons dans une main de part et d'autre de l'accès, skis parallèles et ne pas lâcher sous eux.
func _gare_aval_teleski() -> void:
	var l: RefCounted = _lot("Panneaux_depart")
	var tkd: bool = lg.famille == "perche_debrayable"
	# (tracé unique : ParcoursDepart ; panneaux à côté des guides)
	var pc: RefCounted = TeleskiGare.ParcoursDepart.de(lg)
	for e in [[pc.x_int - _s * 0.38, "pas_lacher"], [pc.x_ext + _s * 2.05, "paralleles"]]:
		var o: Vector3 = lg.vers_ligne_aval(Vector3(e[0], 0, pc.q.z + TeleskiGare.ParcoursDepart.Z_ENTREE - 0.3))
		var y: float = lg._sol(o.x, o.z)
		_poteau(l, o.x, o.z, y + (1.82 if tkd else 2.42))
		if not tkd:
			_plaque(l, "batons", Transform3D(Basis.IDENTITY, Vector3(o.x, y + 2.12, o.z + 0.032)), L_TK, true)
		_plaque(l, String(e[1]), Transform3D(Basis.IDENTITY, Vector3(o.x, y + 1.52, o.z + 0.032)), L_TK, true)
	if tkd:
		_panneaux_magasin(l)
	# banderoles bleues à chevrons des deux côtés de l'entrée, attachées au dernier piquet de chaque filet
	for ext in [true, false]:
		var v: Vector3 = Vector3.INF
		for p2 in pc.evasement(ext):
			var p: Vector3 = lg.vers_ligne_aval(Vector3(p2.x, 0, p2.y))
			p.y = lg._sol(p.x, p.z)
			l.barre(p - Vector3(0, 0.5, 0), p + Vector3(0, 1.15, 0), 0.035, 0.035, 4)
			if v != Vector3.INF:
				var a0: Vector3 = v + Vector3(0, 0.80, 0)
				var b0: Vector3 = p + Vector3(0, 0.80, 0)
				var m: int = maxi(1, roundi(a0.distance_to(b0) / 0.34))
				# (chevrons vers le départ, des deux côtés)
				for j in range(m):
					var c0: Vector3 = b0.lerp(a0, (j + 0.5) / m)
					var ex: Vector3 = (a0 - b0).normalized()
					var ez: Vector3 = ex.cross(Vector3.UP).normalized()
					var b: Transform3D = Transform3D(Basis(ex, ez.cross(ex), ez), c0)
					l.quad(b, Atlas.rang("chevron"), Rect2(0, 0, 96, 128), a0.distance_to(b0) / m, 0.45)
					l.quad(Transform3D(b.basis * Basis(Vector3.UP, PI), c0), Atlas.rang("chevron"), Rect2(96, 0, -96, 128), a0.distance_to(b0) / m, 0.45)
			v = p


## Perches débrayables (photos) : panneaux fixés sur le tube du bas, le long du magasin, tournés vers la file ; « téléski
## difficile » si la trace a un passage raide.
func _panneaux_magasin(l: RefCounted) -> void:
	var bas: PackedVector3Array = TeleskiGare.tube_bas(lg, lg.l_gare)
	var pts: PackedVector3Array = PackedVector3Array([bas[23], bas[22]])
	var lt: float = pts[0].distance_to(pts[1])
	var u: Vector3 = (pts[0] - pts[1]) / lt
	var raide: bool = not passages_raides(lg.terrain, d_lacher()).is_empty()
	var h: float = L_TK * 4.0 / 3.0
	# (au-delà du poteau arrière du magasin, vu de la file ; entre la roue et lui si la gare est trop courte)
	var d2: float = DepartTeleski.RECUL_ARRIERE + 1.15
	if d2 > lt - 1.0:
		d2 = DepartTeleski.RECUL_ARRIERE - 0.45
	# deux dispositions photographiées ; laquelle sur quelle ligne : ESTIMÉ (tirée du nom, toujours la même)
	var groupes: Array = [[0.35, ["file", "difficile"] if raide else ["file"]], [d2, ["batons", "prise"]]]
	if lg.nom_ligne.hash() % 2 == 1:
		groupes = [[0.45, ["batons", "file", "go"]]]
		if raide:
			groupes.append([d2, ["difficile"]])
	for e in groupes:
		var p: Vector3 = lg.vers_ligne_aval(pts[1] + u * float(e[0]))
		var b: Transform3D = Transform3D(Basis(Vector3.UP, _s * PI * 0.5), p + Vector3(_s * 0.055, -0.22, 0))
		var y: float = 0.0
		var dx: Vector3 = b.basis.x
		var genres: Array = e[1]
		genres.reverse()                  # (du tube vers le haut)
		for g in genres:
			var hg: float = L_PENTE * Atlas.Lot.HAUT_PENTE / 96.0 if g == "difficile" else h
			var bg: Transform3D = b * Transform3D(Basis.IDENTITY, Vector3(0, y + hg * 0.5, 0))
			if g == "difficile":
				l.plaque_pente(bg, Atlas.rang("difficile"), L_PENTE)
				_noter("difficile", bg, L_PENTE, hg, NAN, true, 3)
			else:
				_plaque(l, String(g), bg, L_TK, true)
			y += hg + 0.03
		# montant derrière les plaques, bridé au tube
		l.barre(b * Vector3(0, 0.05, -0.012), b * Vector3(0, y - 0.08, -0.012), 0.045, 0.018, 5, dx)
		l.barre(b * Vector3(-0.06, 0.22, -0.055), b * Vector3(0.06, 0.22, -0.055), 0.09, 0.09, 5, Vector3.UP)


## Arrêt d'urgence à la disposition des usagers, à l'arrivée des téléskis (photos) : panneau à liseré et carré verts, consignes en cinq langues, bouton
## coup-de-poing en relief ; poteau à deux ailes qui dépasse, matelas dessous. Le bouton agit : ArretUsager.
func _stop(l: RefCounted, x: float, z: float, a: float) -> void:
	var y: float = lg._sol(x, z)
	var o: Transform3D = Transform3D(Basis(Vector3.UP, a), Vector3(x, y, z))
	var dx: Vector3 = o.basis.x
	# profilé en H : deux ailes, l'âme en retrait
	for s in [-0.035, 0.035]:
		l.barre(o * Vector3(s, -0.6, 0), o * Vector3(s, 1.98, 0), 0.014, 0.06, 5, dx)
	l.barre(o * Vector3(0, -0.6, 0), o * Vector3(0, 1.94, 0), 0.06, 0.012, 5, dx)
	l.barre(o * Vector3(0, 0.05, 0), o * Vector3(0, 1.06, 0), 0.30, 0.26, 7, dx)
	l.quad(o * Transform3D(Basis(Vector3.RIGHT, -PI * 0.5), Vector3(0, 1.06, 0)), Atlas.rang("unis"), Rect2(62, 106, 20, 12), 0.30, 0.26)
	var b: Transform3D = o * Transform3D(Basis.IDENTITY, Vector3(0, 1.47, 0.035))
	var w: float = 0.50
	var h: float = 0.78
	# (repère de la photo : 790 × 1230, origine en haut à gauche ; couches de 1,5 mm)
	var u: float = w / 790.0
	l.barre(b * Vector3(0, -h * 0.5, 0.006), b * Vector3(0, h * 0.5, 0.006), w, 0.012, 0, dx)
	for e in [[395.0, 24.0, 740.0, 18.0], [395.0, 1206.0, 740.0, 18.0], [24.0, 615.0, 18.0, 1200.0], [766.0, 615.0, 18.0, 1200.0]]:
		_carreau(l, b, u, e, "unis", Rect2(14, 106, 20, 12), 0.0145)
	_carreau(l, b, u, [400.0, 442.0, 600.0, 735.0], "stop_vert", Rect2(0, 0, 96, 117.6), 0.0145)
	for e in [["stop_en", 165.0, 912.0], ["stop_de", 640.0, 912.0], ["stop_es", 165.0, 1097.0], ["stop_fr", 402.0, 1097.0], ["stop_it", 640.0, 1097.0]]:
		_carreau(l, b, u, [e[1], e[2], 222.0, 162.0], e[0], Rect2(0.5, 0.5, 95, 69), 0.0145)
	# (bouton à part : il s'enfonce quand on appuie, ArretUsager._enfoncer)
	_lot(load("res://scripts/arret_usager.gd").NOM_BOUTON).bouton(b * Transform3D(Basis.IDENTITY, Vector3(5.0 * u, (615.0 - 925.0) * u, 0.012)), 2, 64.0 * u, 0.035)
	_noter("stop", b, w, h, NAN, true, 0)
	stops.append(Vector3(x, y, z))


## Rectangle d'une case, placé en unités de la photo : [centre x, centre y, largeur, hauteur].
func _carreau(l: RefCounted, b: Transform3D, u: float, e: Array, nom: String, r: Rect2, dz: float) -> void:
	l.quad(b * Transform3D(Basis.IDENTITY, Vector3((float(e[0]) - 395.0) * u, (615.0 - float(e[1])) * u, dz)), Atlas.rang(nom), r, float(e[2]) * u, float(e[3]) * u)


## Arrivée : « lâchez ici » au point de lâcher (entre les deux brins : le skieur sort de l'autre côté), au dos sens interdit
## pour qui descendrait dans la trace ; puis arrêt d'urgence, flèche de dégagement et passage interdit.
func _gare_amont_teleski(_L: float, dl: float) -> void:
	var l: RefCounted = _lot("Panneaux_lacher")
	var y: float = lg._sol(0.0, -dl)
	_poteau(l, 0.0, -dl, y + 2.75)
	_plaque(l, "lachez", Transform3D(Basis.IDENTITY, Vector3(0, y + 2.35, -dl + 0.032)), L_TS, true)
	_disque(l, "sens_interdit", Transform3D(Basis(Vector3.UP, PI), Vector3(0, y + 2.35, -dl - 0.032)), 0.24, true)
	# dégagement et passage interdit : à côté du fût de la gare (jusqu'à 0,25 m de l'axe), pas derrière lui
	var z2: float = -dl - 2.6
	var x2: float = _xb - _s * minf(0.94, absf(_xb) * 0.63)
	var y2: float = lg._sol(x2, z2)
	_poteau(l, x2, z2, y2 + 2.25)
	_disque(l, "fleche_d" if _s > 0.0 else "fleche_g", Transform3D(Basis.IDENTITY, Vector3(x2, y2 + 2.02, z2 + 0.032)), 0.24, true)
	_disque(l, "interdit", Transform3D(Basis.IDENTITY, Vector3(x2, y2 + 1.51, z2 + 0.032)), 0.24, true)
	# arrêt d'urgence, en haut seulement : sur son poteau, à la hauteur du lâcher, du côté opposé à la sortie, tourné de
	# 25° vers le skieur ; en deçà du massif de la gare, qui commence 0,5 m plus haut au plus près (place ESTIMÉE)
	_stop(_lot("Panneaux_stop"), _xb - _s * minf(1.10, absf(_xb) - 0.30), -dl - 0.05, _s * deg_to_rad(25.0))


# --- télésièges ------------------------------------------------------------------------------------------------------

func _places() -> int:
	return lg.places_vehicule()


func _demi_siege() -> float:
	return 0.25 * _places() + 0.10


## Yeux du passager assis sous le câble (VehiculeRemontee : suspente, assise à 1,06 m sous elle, 0,75 m d'assise à yeux).
func _yeux() -> float:
	var p: int = _places()
	return -(2.85 if p >= 8 else (2.35 if p >= 6 else 2.05)) - 1.06 + 0.75


## Abscisse de zone où le garde-corps commence à se relever (LigneRemontee._placer).
func x_releve() -> float:
	return lg.x_debarquement(false) - 3.0 if lg.fixe() else LigneRemontee.L_FREIN - 2.0


## Télésiège qui passe une crête (TelesiegeCrete) : consignes d'embarquement aux deux gares, d'arrivée avant le quai de
## chaque brin ; la plaque « débarquement obligatoire » est posée avec les quais du sommet.
func _telesiege_crete() -> void:
	for e in lg._pyl:
		var py: PyloneRemontee = e[0]
		if py.visible and py.style != "gare":
			_numero_fut(_lot("Panneaux_%s" % py.name), py, py.transform * py._xf_tete)
	var C: GDScript = LigneRemontee.TelesiegeCrete
	var L: float = lg.longueur_h()
	for montee in [true, false]:
		_xb = lg._x_brin(montee)
		_s = signf(_xb)
		_inv = not montee
		var sens: float = 1.0 if montee else -1.0
		var n: String = "" if montee else "_amont"
		var la: RefCounted = _lot("Panneaux_debarquement" + n)
		var dq: float = lg.d_crete - sens * float(C.RECUL_QUAI)
		# (au pied du replat, avant que le garde-corps se relève ; la potence passe à côté du pylône du bord)
		var dc: float = dq - sens * 11.0
		_potence(la, -dc, lg.y_cable(dc, montee) + _yeux() + 0.8, ["arrivee", "relever", "spatules"], false, 0.0, arrondi(absf(dq - dc)))
		_potence(la, -dq, lg.terrain(dq) + 3.0, ["debarquez"], true, 1.5)
		var lp: RefCounted = _lot("Panneaux_embarquement" + n)
		var d0: float = 1.5 if montee else L - 1.5
		_potence(lp, -d0, lg.y_cable(d0, montee) + _yeux() + 0.45, ["abaisser"], true, 0.0)
		_potence(lp, lg.point_embarquement(montee).z, lg.terrain(0.0 if montee else L) + 3.0, ["asseyez"], true, 1.5)
	_xb = lg._x_brin(true)
	_s = signf(_xb)
	_inv = false


var _inv: bool = false                    # plaques tournées vers la gare amont


func _telesiege() -> void:
	if lg.crete != null:
		_telesiege_crete()
		return
	var L: float = lg.longueur_h()
	var dd: float = L + lg.x_debarquement(false)
	var arrive: bool = not (lg.jumelee != null and lg.role == "bas" and lg.continu)
	var part: bool = lg.role != "haut" and not lg.angle_aval
	# dernier pylône avant la gare : au moins 10 m avant le débarquement
	var i_arr: int = -1
	var i_haut: int = -1
	var h_max: float = 9.0
	# (sans les batteries de galets des nez de gare, qui ne sont pas des pylônes numérotés)
	var pyl: Array = lg._pyl.filter(func(e: Array) -> bool: return (e[0] as PyloneRemontee).style != "gare")
	for k in range(pyl.size()):
		var d: float = float(pyl[k][1])
		if dd - d >= 10.0 and dd - d <= D_ANNONCE and arrive:
			i_arr = k
		var h: float = lg.y_cable(d) - lg.terrain(d)
		if k > 0 and h > h_max:
			h_max = h
			i_haut = k
	var consignes_au_pylone: bool = i_arr >= 0 and dd - float(pyl[i_arr][1]) <= D_CONSIGNES
	for k in range(pyl.size()):
		var py: PyloneRemontee = pyl[k][0]
		var d: float = pyl[k][1]
		var l: RefCounted = _lot("Panneaux_%s" % py.name)
		if not py.visible:
			continue
		var tete: Transform3D = py.transform * py._xf_tete
		var y_tete: float = py.hauteur - 0.75
		# numéro en tête de fût, du côté de la descente (l'échelle est au milieu, les consignes côté montée)
		_numero_fut(l, py, tete)
		var genres: Array = []
		if k == i_arr:
			genres = ["arrivee"]
			if consignes_au_pylone:
				genres.append_array(["relever", "spatules"])
		elif k == 0 and part:
			genres = ["pas_balancer"]
		elif k == i_haut:
			genres = ["pas_lever"]
		if genres.is_empty():
			continue
		var w: float = L_TS
		var x_max: float = absf(py._x_brin(true)) - _demi_siege() - JEU_SIEGE
		w = minf(w, x_max - 0.24)
		if w < 0.30:
			continue
		var h_pile: float = genres.size() * (w * 4.0 / 3.0 + 0.05)
		# pile centrée sur les yeux du passager, sous la tête et au-dessus du matelas (2,6 m) quand la hauteur le permet
		var y: float = py.hauteur_cable() + _yeux() + h_pile * 0.5
		y = minf(y, y_tete - 0.10)
		y = maxf(y, minf(2.7 + h_pile, y_tete - 0.10))
		var r: float = _rayon(py, y - h_pile * 0.5)
		_empiler(l, tete, 0.0, r, _contre_fut(_s, r, w), y, genres, w, dd)
	if arrive:
		var la: RefCounted = _lot("Panneaux_debarquement")
		if not consignes_au_pylone:
			# dernier pylône trop loin : consignes sur poteau, juste avant l'endroit où le garde-corps se relève
			var dc: float = minf(L - 1.0, L + x_releve() - 3.0)
			_potence(la, -dc, lg.y_cable(dc) + _yeux() + 0.8, ["relever", "spatules"] if i_arr >= 0 else ["arrivee", "relever", "spatules"], false, 0.0, arrondi(dd - dc))
		_potence(la, -dd, lg.terrain(L) + 3.0, ["debarquez"], true, 1.5, 0, _auvent(false))
	if part:
		var lp: RefCounted = _lot("Panneaux_embarquement")
		_potence(lp, -1.5, lg.y_cable(1.5) + _yeux() + 0.45, ["abaisser"], true, 0.0)
		var pe: Vector3 = lg.point_embarquement(true)
		_potence(lp, pe.z, lg.terrain(0.0) + 3.0, ["asseyez"], true, 1.5, 0, _auvent(true))
		var pp: Vector3 = lg.position_portillons(true)
		var n: int = _places()
		var x: float = _xb + _s * (_demi_siege() + 0.75)
		var y0: float = lg.terrain(0.0)
		for e in [[pp.z + 3.2, (["par%d" % n] if Atlas.rang("par%d" % n) >= 0 else []) + ["batons", "enfants"]], [pp.z - 0.25, ["attendez"]]]:
			var yh: float = y0 + 2.75 if (e[1] as Array).size() > 1 else y0 + 2.2
			lp.barre(Vector3(x, minf(lg._sol(x, e[0]), y0) - 0.6, e[0]), Vector3(x, yh, e[0]), 0.055, 0.055, 5)
			var y1: float = yh - 0.30
			for g in e[1]:
				_plaque(lp, String(g), Transform3D(Basis.IDENTITY, Vector3(x, y1, float(e[0]) + 0.032)), 0.46, true)
				y1 -= 0.66


## Dessous du capot de la gare (repère de la ligne), NAN pour une gare sans auvent (pinces fixes).
func _auvent(aval: bool) -> float:
	if lg.fixe():
		return NAN
	return lg.terrain(0.0 if aval else lg.longueur_h()) + lg.H_CABLE_GARE + LigneRemontee.Y_CAPOT


## Plaques pendues à une potence plantée à l'extérieur du brin de montée, hors du gabarit des sièges ; `bras` : longueur
## du bras (0 : plaques sur le poteau même).
func _potence(l: RefCounted, z: float, y_haut: float, genres: Array, gare: bool, bras: float, metres: int = 0, auvent: float = NAN) -> void:
	var w: float = L_TS
	var x: float = _xb + _s * (_demi_siege() + JEU_SIEGE + 0.10 + w * 0.5)
	var xp: float = x + _s * bras
	# (sol de la gare ou neige : le plus bas des deux, le poteau y descend)
	var y_sol: float = minf(lg._sol(xp, z), lg.terrain(clampf(-z, 0.0, lg.longueur_h())))
	if not is_nan(auvent):
		# suspendue sous le débord de la gare (photos) : tige au bord du capot, traverse au-dessus de la plaque
		var xa: float = _s * minf(absf(x), lg.voie * 0.5 + LigneRemontee.D_CAPOT - 0.25)
		l.barre(Vector3(xa, y_haut - 0.02, z), Vector3(xa, auvent + 0.05, z), 0.05, 0.05, 5)
		l.barre(Vector3(minf(xa, x - w * 0.42), y_haut - 0.02, z + 0.02), Vector3(maxf(xa, x + w * 0.42), y_haut - 0.02, z + 0.02), 0.05, 0.05, 5)
	else:
		l.barre(Vector3(xp, y_sol - 0.6, z), Vector3(xp, y_haut + 0.12, z), 0.08, 0.08, 5)
		# platine au pied, posée sur la neige
		l.barre(Vector3(xp, y_sol - 0.3, z), Vector3(xp, y_sol + 0.05, z), 0.34, 0.34, 5)
	if bras > 0.0 and is_nan(auvent):
		l.barre(Vector3(xp, y_haut + 0.09, z), Vector3(x - _s * w * 0.4, y_haut + 0.09, z), 0.06, 0.06, 5)
	var y: float = y_haut - w * 2.0 / 3.0
	for g in genres:
		var b: Transform3D = Transform3D(Basis(Vector3.UP, PI) if _inv else Basis.IDENTITY, Vector3(x, y, z + (-0.045 if _inv else 0.045)))
		if String(g) == "arrivee":
			_arrivee(l, b, metres, true)
		else:
			_plaque(l, String(g), b, w, gare)
		y -= w * 4.0 / 3.0 + 0.05


# --- télécabines -----------------------------------------------------------------------------------------------------

## Numéros de pylône seulement ; consignes des cabines (dans la caisse) et circulation des gares : docs/SIGNALETIQUE.md.
func _telecabine() -> void:
	for e in lg._pyl:
		var py: PyloneRemontee = e[0]
		if not py.visible or py.style == "gare":
			continue
		_numero_fut(_lot("Panneaux_%s" % py.name), py, py.transform * py._xf_tete)
