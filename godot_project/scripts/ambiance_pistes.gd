extends Node3D
## Ambiance sur les pistes, première tranche (25/12/2026, d'après des photos prises sur place, jamais copiées) :
##  - PISTE FERMÉE : filet orange à grandes mailles sur de fins piquets rouges en travers de l'entrée, banderole blanche
##    « fermé » en quatre langues à disque rouge, plaque rouge « fermé » sur un poteau à matelas orange avec sa chaîne.
##    Suit l'état du jeu : DomaineSkiable.piste_fermee (réglage `fermer_piste` / `--pistes-fermees=Nom;Nom`, et les
##    pistes que SkieursPistes tient pour fermées). La barrière d'une piste n'est construite qu'à sa première fermeture.
##  - BORD DE CRÊTE : hauts jalons jaune fluo à bandes noires reliés par deux cordes, là où le bord d'une piste longe une
##    rupture de pente forte ; triangle « avalanche » et plaque « hors piste » sur un poteau en tête de chaque tronçon.
## Deuxième tranche (26/12/2026) :
##  - barrière de piste fermée : banderole orange « avalanches » à triangle jaune (pistes rouges et noires) et ruban orange
##    à chevrons noirs qui rabat depuis le bout du filet ;
##  - bord de crête : potelets noirs entre les jalons, banderole « passage interdit » sur les longs tronçons ;
##  - LIMITE DU DAMÉ : manchon orange en tête des jalons de piste du côté droit en descendant (les jalons eux-mêmes sont
##    ceux de DomaineSkiable, pas doublés) ; bourrelet de neige au bord du damé : essai non concluant, hors service ;
##  - banderole haute « ralentir » avant les croisements et, en face de la banderole large, avant une gare ;
##  - botte de jalons de rechange au pied d'un mât de directions sur trois.
## Aucun logo ni marque. Toutes les cotes sont ESTIMÉES sur les photos. Pas de collision.
## Fluidité : jalons en MultiMesh et cordes en un maillage par case de terrain, portée limitée ; rien n'est créé par image
## (l'état des pistes est relu deux fois par seconde, et seulement comparé).

const Atlas: GDScript = preload("res://scripts/panneaux_atlas.gd")
const PORTEE: float = 260.0           # barrière de piste fermée
const PORTEE_CRETE: float = 240.0     # jalons et cordes, mesurée au centre de la case (plus sa demi-diagonale)
const RECUL_ENTREE: float = 14.0      # la barrière est à cette distance sous le haut de la piste (ESTIMÉ)
const COLONNES_FILET: int = 8           # entre deux piquets, pour que le filet se gonfle
const PAS_PIQUET: float = 2.5         # entre deux piquets du filet (ESTIMÉ)
const H_PIQUET: float = 1.45          # (ESTIMÉ)
const H_FILET: float = 1.10           # (ESTIMÉ)
const MAILLE: float = 0.12            # grandes mailles (ESTIMÉ)
const PAS_CRETE: float = 9.0          # jalons tous les 8 à 10 m (photos)
const H_JALON: float = 2.6            # (ESTIMÉ)
const H_CORDES: Array = [0.95, 1.65]  # (ESTIMÉ)
const DEHORS: float = 10.0            # la pente du dehors est mesurée sur cette distance au-delà du bord
## Seuils réglés le 26/12/2026 sur la distribution mesurée à Tignes – Val d'Isère (`mesure_bords`, 39 605 points de bord
## le long de hors-piste) : 0,52 et 0,25 ne retenaient que 547 points (1,4 %) ; 0,40 et 0,20 en retiennent 1 092 (2,8 %).
const PENTE_RUPTURE: float = 0.40     # pente du dehors (≈ 22°) à partir de laquelle le bord est une crête
const SAUT_PENTE: float = 0.20        # … et de combien elle dépasse le dévers de la piste
const MIN_TRONCON: int = 4            # jalons de suite pour faire un tronçon
const PAS_PANNEAU: int = 16           # un poteau à panneaux tous les N jalons d'un tronçon
const MAX_JALONS: int = 5000
const CASE: float = 120.0
const PAS_POTELET: int = 3            # potelets par intervalle de jalons, jalon compris (un tous les 3 m, photos)
const H_POTELET: float = 0.85         # (ESTIMÉ)
const MIN_INTERDIT: int = 8           # jalons d'un tronçon pour qu'il porte la banderole « passage interdit »
const CASE_BORD: float = 360.0
const PORTEE_BORD: float = 200.0      # bourrelet, mesurée au centre de la case (plus sa demi-diagonale)
const H_BOURRELET: float = 0.24       # marche de 20 à 40 cm au bord du damé (photos) ; ESTIMÉ
const RECUL_BOURRELET: float = 0.9    # crête du bourrelet à cette distance en deçà du point de bord mesuré
const PORTEE_MANCHON: float = 420.0
const CASE_MANCHON: float = 500.0
const H_MANCHON: float = 0.30         # (ESTIMÉ)
const AVANT_CROISEMENT: float = 18.0  # banderole haute à cette distance en amont du triangle de croisement (ESTIMÉ)
const UN_MAT_SUR: int = 3

var dom: DomaineSkiable
var dir: RefCounted                    # PanneauxDirections : axes orientés, sol
var entrees: Dictionary = {}           # indice de piste → [point de la barrière, sens de la descente]
var barrieres: Dictionary = {}         # indice de piste → Node3D, construite à la première fermeture
var cretes: Array = []                 # tronçons : [[pied (Vector3), dehors (Vector2)]…]
var n_jalons: int = 0
var n_panneaux: int = 0
var n_noeuds: int = 0
var _t: float = 0.0
var _etat: int = -1
var _pris: Dictionary = {}
var _mat_filet: ShaderMaterial = null
var _bords: Dictionary = {}            # case → [origine, sommets, normales, indices] du bourrelet
var n_bourrelet: int = 0               # segments de bourrelet
var bourrelets: Array = []             # un segment sur 200 : [crête (Vector3), dehors (Vector2)] (bancs)
## Bourrelet : ESSAI, pas posé par défaut (`--bourrelet` pour le voir). Capture du 26/12/2026 : invisible au soleil,
## trait gris-bleu sur son flanc à l'ombre (l'éclairage d'une matière ordinaire ne suit pas celui du nuanceur du sol), pour
## 37 840 segments et 650 ms de calcul de plus à Tignes – Val d'Isère. Jamais sur le web (le sol affiché s'y écarte du
## sol de référence).
var avec_bourrelet: bool = OS.get_cmdline_user_args().has("--bourrelet") and not OS.has_feature("web")
var n_potelets: int = 0
var n_interdits: int = 0
var n_manchons: int = 0
var ralentis: Array = []               # banderoles hautes : [pied (Vector3), sens de la descente (Vector2)]
var bottes: Array = []                 # pieds des mâts qui portent une botte de jalons
var ms_calcul: float = 0.0             # temps de calcul de la construction, attentes entre images déduites
var _t0: int = 0


func _ready() -> void:
	set_process(false)


func construire(d: DomaineSkiable, directions: RefCounted) -> void:
	dom = d
	dir = directions
	_t0 = Time.get_ticks_usec()
	_entrees()
	await _cretes()
	if dom._abandon:
		return
	await _poser_bourrelet()
	if dom._abandon:
		return
	_manchons()
	await _souffle()
	_ralentis()
	_bottes()
	_manches()
	ms_calcul += (Time.get_ticks_usec() - _t0) / 1000.0
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--pistes-fermees="):
			for nom in a.trim_prefix("--pistes-fermees=").split(";", false):
				print("[Ambiance] piste fermée par réglage : %s (%d tronçons)" % [nom, dom.fermer_piste(nom, true)])
	print("[Ambiance] %d entrées de piste, crêtes : %d tronçons, %d jalons, %d poteaux, %d potelets, %d « passage interdit » ; %d segments de bourrelet, %d manchons, %d banderoles hautes, %d bottes ; %d nœuds, %.0f ms de calcul" % [
			entrees.size(), cretes.size(), n_jalons, n_panneaux, n_potelets, n_interdits, n_bourrelet, n_manchons, ralentis.size(), bottes.size(), n_noeuds, ms_calcul])
	set_process(true)


func _process(delta: float) -> void:
	_t -= delta
	if _t > 0.0:
		return
	_t = 0.5
	suivre_etat()
	if not _atlas_pris:
		_atlas_pris = ToileVent.suivre_atlas()


## Montre la barrière des pistes fermées, cache celle des pistes rouvertes. Ne construit qu'au changement d'état.
func suivre_etat() -> void:
	var f: Dictionary = dom.pistes_fermees()
	var h: int = f.hash()
	if h == _etat:
		return
	_etat = h
	for ip in entrees:
		var ferme: bool = f.has(ip)
		if ferme and not barrieres.has(ip):
			barrieres[ip] = _barriere(ip)
		if barrieres.has(ip):
			(barrieres[ip] as Node3D).visible = ferme


## Rend la main au jeu si la tranche de 4 ms est finie ; le temps d'attente n'est pas compté dans ms_calcul.
func _souffle() -> void:
	ms_calcul += (Time.get_ticks_usec() - _t0) / 1000.0
	await dom._tranche()
	_t0 = Time.get_ticks_usec()


## Banderole orange de 2,7 × 0,9 m centrée sur b (face +Z) : bande du haut (« avalanches ») ou du bas (« passage
## interdit ») des cases « avis » ; dos orange uni.
static func _banderole_orange(l: RefCounted, b: Transform3D, bas: bool, tenue: Array = []) -> void:
	var c: int = Atlas.rang("avis_a")
	for s in [-1.0, 1.0]:
		l.pan(b, Atlas.Lot, c if s < 0.0 else c + 1, Rect2(0.5 if s < 0.0 else 0.0, (64.5 if bas else 0.5), 95.5, 63),
				Atlas.RANG_UNIS2, Rect2(58, 8, 24, 16), 2.70, 0.90, s, tenue, tenue.is_empty())


# --- piste fermée ----------------------------------------------------------------------------------------------------

## Entrée de chaque piste : RECUL_ENTREE sous son haut. Un tronçon qui prolonge un autre tronçon du même nom n'en a pas.
func _entrees() -> void:
	var bas: Dictionary = {}               # nom → [bas des tronçons]
	var axes: Dictionary = {}
	for ip in range(PistesDonnees.PISTES.size()):
		var nom: String = String(PistesDonnees.PISTES[ip][0])
		if nom == "" or int(PistesDonnees.PISTES[ip][1]) == PistesDonnees.HAUTE_MONTAGNE or (dom._axes[ip] as PackedVector2Array).size() < 2:
			continue
		var pts: PackedVector2Array = dir._descente(ip)
		axes[ip] = pts
		if not bas.has(nom):
			bas[nom] = []
		(bas[nom] as Array).append([ip, pts[pts.size() - 1]])
	for ip in axes:
		var pts: PackedVector2Array = axes[ip]
		var suite: bool = false
		for e in bas[String(PistesDonnees.PISTES[ip][0])]:
			suite = suite or (int(e[0]) != ip and (e[1] as Vector2).distance_to(pts[0]) < 30.0)
		if suite:
			continue
		var d: float = RECUL_ENTREE
		for i in range(pts.size() - 1):
			var l: float = pts[i].distance_to(pts[i + 1])
			if l < 0.5:
				continue
			if d <= l or i == pts.size() - 2:
				var t: Vector2 = (pts[i + 1] - pts[i]) / l
				var p: Vector2 = pts[i] + t * minf(d, l)
				if d <= l and dom.relief.dans_le_bloc(p.x, p.y):
					entrees[ip] = [p, t]
				break
			d -= l


func _matiere_filet() -> ShaderMaterial:
	if _mat_filet == null:
		var img: Image = Image.create(32, 32, false, Image.FORMAT_RGBA8)
		img.fill(Color(0.95, 0.36, 0.07, 0.0))
		img.fill_rect(Rect2i(0, 0, 32, 4), Color(0.95, 0.36, 0.07, 1.0))
		img.fill_rect(Rect2i(0, 0, 4, 32), Color(0.95, 0.36, 0.07, 1.0))
		img.generate_mipmaps()
		_mat_filet = ToileVent.matiere_filet(ImageTexture.create_from_image(img))
	return _mat_filet


## Barrière en travers de l'entrée de la piste ip : trois nœuds (pièces pleines, toiles et filet au vent).
func _barriere(ip: int) -> Node3D:
	var p: Vector2 = entrees[ip][0]
	var t: Vector2 = entrees[ip][1]
	var n: Vector2 = Vector2(-t.y, t.x)
	var racine: Node3D = Node3D.new()
	racine.name = "PisteFermee%d" % ip
	var centre: Vector3 = Vector3(p.x, dir._sol(p), p.y)
	var l: RefCounted = Atlas.Lot.new()
	l.o = centre
	var toile: RefCounted = ToileVent.Lot.new()
	toile.o = centre
	var demi: float = PistesDonnees.LARGEUR * 0.5 + 2.0
	var nb: int = ceili(demi * 2.0 / PAS_PIQUET)
	var pas: float = demi * 2.0 / nb
	var V: PackedVector3Array = PackedVector3Array()
	var N: PackedVector3Array = PackedVector3Array()
	var U: PackedVector2Array = PackedVector2Array()
	var W: PackedVector2Array = PackedVector2Array()
	var I: PackedInt32Array = PackedInt32Array()
	var nf: Vector3 = Vector3(-t.x, 0, -t.y)
	var prec: Vector3 = Vector3.ZERO
	for i in range(nb + 1):
		var q: Vector2 = p + n * (-demi + i * pas)
		var s: Vector3 = Vector3(q.x, dir._sol(q), q.y)
		l.barre(s + Vector3(0, -0.4, 0), s + Vector3(0, H_PIQUET, 0), 0.03, 0.03, 2)
		if i > 0:
			for k in range(COLONNES_FILET + 1):
				var x: float = float(k) / COLONNES_FILET
				var j: int = V.size()
				for h in [0.0, 1.0]:
					V.append(prec.lerp(s, x) - centre + Vector3(0, 0.2 + H_FILET * float(h), 0))
					N.append(nf)
					U.append(Vector2(x * pas, (1.0 - float(h)) * H_FILET) / MAILLE)
					W.append(Vector2(4.0 * x * (1.0 - x) * pas, 1.0 + x))
				if k > 0:
					I.append_array([j - 2, j - 1, j, j - 1, j + 1, j])
		prec = s
	# banderole de 2,7 × 0,9 m au milieu, face à qui arrive d'en haut ; dos blanc
	var b: Transform3D = Transform3D(Basis.looking_at(Vector3(t.x, 0, t.y), Vector3.UP), centre + Vector3(0, 0.2 + H_FILET * 0.5 + 0.1, 0))
	var c: int = Atlas.rang("ferme_a")
	for s in [-1.0, 1.0]:
		toile.pan(b * Transform3D(Basis.IDENTITY, Vector3(0, 0, 0.04)), Atlas.Lot, c if s < 0.0 else c + 1, Rect2(0.5 if s < 0.0 else 0.0, 0.5, 95.5, 63),
				2, Rect2(10, 8, 24, 16), 2.70, 0.90, s, [demi - 1.35, pas])
	# pistes rouges et noires : banderole orange « avalanches » sur le filet, à gauche de la première
	if int(PistesDonnees.PISTES[ip][1]) >= 2:
		var qa: Vector2 = p - n * minf(6.5, demi - 2.0)
		_banderole_orange(toile, Transform3D(b.basis, Vector3(qa.x, dir._sol(qa) + 0.2 + H_FILET * 0.5 + 0.1, qa.y) + b.basis.z * 0.04), false,
				[demi - minf(6.5, demi - 2.0) - 1.35, pas])
	# ruban orange à chevrons noirs, 0,5 m de haut sur piquets rouges : part du bout gauche du filet et remonte en
	# s'écartant, pour rabattre vers la piste ouverte (longueur et angle ESTIMÉS)
	var ru: Vector2 = (-t - n * 0.35).normalized()
	var r0: Vector2 = p - n * demi
	var ra: Vector3 = Vector3(r0.x, dir._sol(r0), r0.y)
	for k in range(1, 6):
		var rq: Vector2 = r0 + ru * (3.0 * k)
		var rb: Vector3 = Vector3(rq.x, dir._sol(rq), rq.y)
		l.barre(rb + Vector3(0, -0.4, 0), rb + Vector3(0, 1.20, 0), 0.03, 0.03, 2)
		var bx2: Vector3 = (rb - ra) / 5.0
		var br: Basis = Basis(bx2.normalized(), Vector3.UP, bx2.normalized().cross(Vector3.UP).normalized())
		for j in range(5):
			toile.pan(Transform3D(br, ra + bx2 * (j + 0.5) + Vector3(0, 0.75 - 0.05 * sin(PI * (j + 0.5) / 5.0), 0)), Atlas.Lot, Atlas.rang("ruban"),
					Rect2(0.5, 24, 95, 80), Atlas.rang("ruban"), Rect2(0.5, 24, 95, 80), bx2.length(), 0.5, 0.0, [bx2.length() * j, bx2.length() * 5.0], false, 2)
		ra = rb
	# poteau au bord droit : matelas orange lacé, plaque rouge « fermé », chaîne jusqu'au pied du dernier piquet
	var bx: Vector3 = b.basis.x
	var bz: Vector3 = b.basis.z
	var q0: Vector2 = p + n * (demi + 1.4)
	var s0: Vector3 = Vector3(q0.x, dir._sol(q0), q0.y)
	l.barre(s0 + Vector3(0, -0.6, 0), s0 + Vector3(0, 2.42, 0), 0.06, 0.06, 5)
	l.barre(s0 + Vector3(0, -0.3, 0), s0 + Vector3(0, 1.40, 0), 0.30, 0.30, 9, bx)
	for k in range(5):
		var sg: float = 1.0 if k % 2 == 0 else -1.0
		l.barre(s0 + bx * (-sg * 0.09) + bz * 0.155 + Vector3(0, 0.06 + k * 0.26, 0), s0 + bx * (sg * 0.09) + bz * 0.155 + Vector3(0, 0.28 + k * 0.26, 0), 0.016, 0.010, 4, bx)
	var cp: Vector3 = s0 + Vector3(0, 2.15, 0)
	l.barre(cp + Vector3(0, -0.235, 0), cp + Vector3(0, 0.235, 0), 0.70, 0.016, 2, bx)
	for a in [0.0, PI]:
		l.quad(Transform3D(b.basis * Basis(Vector3.UP, a), cp + bz * (0.010 if a == 0.0 else -0.010)), c, Rect2(0.5, 64.5, 95, 63), 0.68, 0.45)
	var ca: Vector3 = s0 + Vector3(0, 1.0, 0) - bx * 0.16
	var cb: Vector3 = prec + Vector3(0, 0.12, 0)
	for k in range(14):
		var u0: float = k / 14.0
		var u1: float = (k + 1.15) / 14.0
		l.barre(ca.lerp(cb, u0) - Vector3(0, 0.22 * sin(PI * u0), 0), ca.lerp(cb, u1) - Vector3(0, 0.22 * sin(PI * minf(u1, 1.0)), 0), 0.035, 0.012, 11, bz if k % 2 == 0 else Vector3.UP)
	racine.add_child(l.noeud("Barriere", PORTEE))
	racine.add_child(toile.noeud("Toile", PORTEE, ToileVent.matiere_toile()))
	var arr: Array = []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = V
	arr[Mesh.ARRAY_NORMAL] = N
	arr[Mesh.ARRAY_TEX_UV] = U
	arr[Mesh.ARRAY_TEX_UV2] = W
	arr[Mesh.ARRAY_INDEX] = I
	var am: ArrayMesh = ArrayMesh.new()
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	am.surface_set_material(0, _matiere_filet())
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.name = "Filet"
	mi.extra_cull_margin = 0.3
	mi.mesh = am
	mi.position = centre
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.visibility_range_end = PORTEE
	racine.add_child(mi)
	add_child(racine)
	return racine


# --- bord de crête ---------------------------------------------------------------------------------------------------

## Bord de la piste à cet endroit et de ce côté : [] hors du bloc, sinon [point du bord, le dehors est du hors-piste,
## pente en travers du dehors (positive : il descend), bornée à ± 0,5, le bord longe une rupture de pente forte].
func _bord(q: Vector2, nrm: Vector2) -> Array:
	var demi: float = PistesDonnees.LARGEUR * 0.5 + 1.5
	var e: Vector2 = q + nrm * demi
	if not dom.relief.dans_le_bloc(e.x, e.y):
		return []
	var he: float = dir._sol(e)
	var pied: Vector3 = Vector3(e.x, he, e.y)
	# (dans l'ordre du moins cher : pente du dehors, puis hors-piste, puis sol de l'axe pour un bord assez raide ; sans
	# bourrelet, le hors-piste n'est cherché que pour ces bords-là)
	var o: Vector2 = e + nrm * DEHORS
	var dehors: float = (he - dir._sol(o)) / DEHORS if dom.relief.dans_le_bloc(o.x, o.y) else 0.0
	var raide: bool = dehors >= PENTE_RUPTURE
	if (not raide and not avec_bourrelet) or not dom.hors_piste(Vector3(e.x + nrm.x * 8.0, 0, e.y + nrm.y * 8.0)):
		return [pied, false, 0.0, false]
	return [pied, true, clampf(dehors, -0.5, 0.5), raide and dehors - maxf(0.0, (dir._sol(q) - he) / demi) >= SAUT_PENTE]


func _cretes() -> void:
	var vus: int = 0
	for ip in range(PistesDonnees.PISTES.size()):
		if String(PistesDonnees.PISTES[ip][0]) == "" or int(PistesDonnees.PISTES[ip][1]) == PistesDonnees.HAUTE_MONTAGNE \
				or (dom._axes[ip] as PackedVector2Array).size() < 2:
			continue
		var pts: PackedVector2Array = dir._descente(ip)
		for sg in [-1.0, 1.0]:
			var cours: Array = []
			var avant: Array = []              # profil du bourrelet au point précédent, ou []
			var reste: float = PAS_CRETE * 0.5
			for i in range(pts.size() - 1):
				var l: float = pts[i].distance_to(pts[i + 1])
				if l < 1e-3:
					continue
				var t: Vector2 = (pts[i + 1] - pts[i]) / l
				var nrm: Vector2 = Vector2(-t.y, t.x) * sg
				var u: float = reste
				while u < l:
					var b: Array = _bord(pts[i] + t * u, nrm)
					var pied: Vector3 = b[0] if not b.is_empty() else Vector3.INF
					var cle: Vector2i = Vector2i(floori(pied.x / 5.0), floori(pied.z / 5.0)) if not b.is_empty() else Vector2i.ZERO
					# (ni jalon ni corde ni panneau dans l'emprise d'une gare ou d'un édifice : le tronçon s'y arrête)
					if not b.is_empty() and bool(b[3]) and n_jalons < MAX_JALONS and not _pris.has(cle) \
							and not dir.dans_bati(Vector2(pied.x, pied.z), 2.5):
						_pris[cle] = true
						cours.append([pied, nrm])
					else:
						_troncon(cours)
						cours = []
					avant = _bourrelet(avant, b, nrm)
					u += PAS_CRETE
					vus += 1
					if vus % 48 == 0:
						await _souffle()
						if dom._abandon:
							return
				reste = u - l
			_troncon(cours)
	await _poser_cretes()


## Bourrelet de neige rejetée au bord du damé : un segment entre le point de bord précédent et celui-ci quand les deux
## longent du hors-piste. Profil en toit (pied côté piste, crête, pied côté dehors), pieds enfoncés de 12 cm.
func _bourrelet(avant: Array, b: Array, nrm: Vector2) -> Array:
	if not avec_bourrelet or b.is_empty() or not bool(b[1]):
		return []
	var pied: Vector3 = b[0]
	var tr: float = b[2]
	var n3: Vector3 = Vector3(nrm.x, 0, nrm.y)
	var c: Vector3 = pied - n3 * RECUL_BOURRELET + Vector3(0, tr * RECUL_BOURRELET, 0)
	var profil: Array = [c - n3 * 0.55 + Vector3(0, tr * 0.55 - 0.12, 0), c + Vector3(0, H_BOURRELET, 0), c + n3 * 0.75 - Vector3(0, tr * 0.75 + 0.12, 0),
			(Vector3.UP * 0.98 - n3 * 0.2), Vector3.UP, (Vector3.UP * 0.98 + n3 * 0.2)]
	if not avant.is_empty() and (avant[1] as Vector3).distance_to(profil[1]) < PAS_CRETE * 1.8:
		var cle: Vector2i = Vector2i(floori(pied.x / CASE_BORD), floori(pied.z / CASE_BORD))
		if not _bords.has(cle):
			_bords[cle] = [Vector3((cle.x + 0.5) * CASE_BORD, pied.y, (cle.y + 0.5) * CASE_BORD), [], [], []]
		# (tableaux ordinaires, partagés par référence ; convertis une fois à la pose)
		var o: Vector3 = _bords[cle][0]
		var V: Array = _bords[cle][1]
		var N: Array = _bords[cle][2]
		var I: Array = _bords[cle][3]
		var j: int = V.size()
		for pr in [avant, profil]:
			for k in range(3):
				V.append((pr[k] as Vector3) - o)
				N.append(pr[3 + k])
		var sens: bool = ((V[j + 1] as Vector3) - (V[j] as Vector3)).cross((V[j + 3] as Vector3) - (V[j] as Vector3)).y > 0.0
		I.append_array([j, j + 1, j + 3, j + 1, j + 4, j + 3, j + 1, j + 2, j + 4, j + 2, j + 5, j + 4] if sens
				else [j, j + 3, j + 1, j + 1, j + 3, j + 4, j + 1, j + 4, j + 2, j + 2, j + 4, j + 5])
		if n_bourrelet % 200 == 0:
			bourrelets.append([profil[1], nrm])
		n_bourrelet += 1
	return profil


func _poser_bourrelet() -> void:
	if _bords.is_empty():
		return
	# (faces tournées vers le haut, normales peu inclinées : une face vue de dos sortait en bande gris-bleu, et le
	# matériau du sol lui-même en bande de rocher — captures du 26/12/2026)
	var m: StandardMaterial3D = StandardMaterial3D.new()
	m.resource_name = "bourrelet_neige"
	m.albedo_color = Color(0.93, 0.95, 0.98)
	m.roughness = 1.0
	var racine: Node3D = Node3D.new()
	racine.name = "Bourrelets"
	add_child(racine)
	var k: int = 0
	for cle in _bords:
		var arr: Array = []
		arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX] = PackedVector3Array(_bords[cle][1])
		arr[Mesh.ARRAY_NORMAL] = PackedVector3Array(_bords[cle][2])
		arr[Mesh.ARRAY_INDEX] = PackedInt32Array(_bords[cle][3])
		var am: ArrayMesh = ArrayMesh.new()
		am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		am.surface_set_material(0, m)
		var mi: MeshInstance3D = MeshInstance3D.new()
		mi.name = "Bourrelet"
		mi.mesh = am
		mi.position = _bords[cle][0]
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.visibility_range_end = PORTEE_BORD + CASE_BORD * 0.71
		racine.add_child(mi)
		n_noeuds += 1
		k += 1
		if k % 4 == 0:
			await _souffle()
			if dom._abandon:
				return
	_bords.clear()


## Manchon orange en tête des jalons de piste du côté droit en descendant (les jalons sont ceux de DomaineSkiable).
func _manchons() -> void:
	var cases: Dictionary = {}
	for ip in dom._piquets:
		var pts: PackedVector2Array = dom._axes[ip]
		if pts.size() < 2:
			continue
		var droite: int = 1 if dir._sol(pts[0]) >= dir._sol(pts[pts.size() - 1]) else 0
		for e in dom._piquets[ip][droite]:
			var q: Vector3 = e[0]
			var cle: Vector2i = Vector2i(floori(q.x / CASE_MANCHON), floori(q.z / CASE_MANCHON))
			if not cases.has(cle):
				cases[cle] = []
			(cases[cle] as Array).append(Transform3D(Basis.IDENTITY, q + Vector3(0, DomaineSkiable.H_JALON - H_MANCHON * 0.5 + 0.01, 0)))
	if cases.is_empty():
		return
	var mesh: CylinderMesh = CylinderMesh.new()
	mesh.top_radius = 0.040
	mesh.bottom_radius = 0.042
	mesh.height = H_MANCHON
	mesh.radial_segments = 6
	mesh.rings = 0
	mesh.cap_bottom = false
	var m: StandardMaterial3D = StandardMaterial3D.new()
	m.resource_name = "manchon_orange"
	m.albedo_color = Atlas.ORANGE
	m.roughness = 0.6
	for cle in cases:
		var xs: Array = cases[cle]
		var mm: MultiMesh = MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = mesh
		mm.instance_count = xs.size()
		for k in range(xs.size()):
			mm.set_instance_transform(k, xs[k])
		var mi: MultiMeshInstance3D = MultiMeshInstance3D.new()
		mi.name = "Manchons"
		mi.multimesh = mm
		mi.material_override = m
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.visibility_range_end = PORTEE_MANCHON + CASE_MANCHON * 0.71
		add_child(mi)
		# (sol affiché changé par la fenêtre fine : reposés avec les jalons, DomaineSkiable._sur_sol_modifie)
		dom._lots_sol.append([Rect2(Vector2(cle) * CASE_MANCHON, Vector2.ONE * CASE_MANCHON), mm, xs])
		n_manchons += xs.size()
		n_noeuds += 1


## Lot de la case de terrain de p (créé au besoin) dans `cases`.
func _lot_de(cases: Dictionary, p: Vector3) -> RefCounted:
	var cle: Vector2i = Vector2i(floori(p.x / CASE), floori(p.z / CASE))
	if not cases.has(cle):
		var lot: RefCounted = Atlas.Lot.new()
		lot.o = Vector3((cle.x + 0.5) * CASE, p.y, (cle.y + 0.5) * CASE)
		cases[cle] = lot
	return cases[cle]


func _poser_lots(cases: Dictionary, nom: String, portee: float) -> void:
	for cle in cases:
		add_child((cases[cle] as RefCounted).noeud(nom, portee + CASE * 0.71))
		n_noeuds += 1


## Banderole haute « ralentir » (0,96 × 1,28 m entre deux piquets rouges, cotes ESTIMÉES) : en amont du triangle de
## chaque croisement de pistes, au même bord ; et au bord gauche, en face de la banderole large, avant une gare.
func _ralentis() -> void:
	var cases: Dictionary = {}
	var toiles: Dictionary = {}
	for e in dom.get_meta("securite", []):
		var genre: String = String(e[0])
		if genre != "croisement" and genre != "ralentir":
			continue
		var t: Vector2 = e[2]
		var n: Vector2 = Vector2(-t.y, t.x)
		var q: Vector2 = Vector2((e[1] as Vector3).x, (e[1] as Vector3).z)
		q = (q - t * AVANT_CROISEMENT + n * 0.8) if genre == "croisement" else (q - n * (PistesDonnees.LARGEUR + 3.2))
		if not dom.relief.dans_le_bloc(q.x, q.y) or dir.dans_bati(q):
			continue
		var pied: Vector3 = Vector3(q.x, dir._sol(q), q.y)
		var b: Transform3D = Transform3D(Basis.looking_at(Vector3(t.x, 0, t.y), Vector3.UP), pied)
		var l: RefCounted = _lot_de(cases, pied)
		for s in [-1.0, 1.0]:
			var a: Vector3 = b * Vector3(s * 0.53, 0, 0)
			l.barre(a + Vector3(0, -0.5, 0), a + Vector3(0, 2.15, 0), 0.035, 0.035, 2)
		_toile_de(toiles, pied).pan(b * Transform3D(Basis.IDENTITY, Vector3(0, 1.34, 0.0)), Atlas.Lot, Atlas.rang("ralentir_haut"),
				Rect2(0.5, 0.5, 95, 127), Atlas.RANG_UNIS2, Rect2(58, 8, 24, 16), 0.96, 1.28)
		ralentis.append([pied, t])
	_poser_lots(cases, "RalentirHaut", PORTEE)
	for k in toiles:
		add_child(toiles[k].noeud("Toile", PORTEE, ToileVent.matiere_toile()))
		n_noeuds += 1


## Toile au vent (ToileVent) de la même case que _lot_de.
func _toile_de(toiles: Dictionary, p: Vector3) -> RefCounted:
	var k: Vector2i = Vector2i(floori(p.x / CASE_TOILE), floori(p.z / CASE_TOILE))
	if not toiles.has(k):
		toiles[k] = ToileVent.Lot.new()
	return toiles[k]


## Manches à air (27/12/2026) : à la gare haute des remontées, les plus hautes d'abord, MANCHES_MAX au plus et à
## ECART_MANCHES l'une de l'autre ; puis sur les tronçons de crête les plus hauts, au plus MANCHES_CRETE.
const CASE_TOILE: float = 200.0
const MANCHES_MAX: int = 12
const MANCHES_CRETE: int = 4
const ECART_MANCHES: float = 500.0
const ToileVent: GDScript = preload("res://scripts/toile_vent.gd")
var _atlas_pris: bool = false
var manches: PackedVector3Array = PackedVector3Array()


func _manches() -> void:
	var cand: Array = []
	for r in dir._remontees:
		if String(r[1]) == "perche":
			continue
		var am: Vector2 = r[3]
		var t: Vector2 = (am - (r[2] as Vector2)).normalized()
		var n: Vector2 = Vector2(-t.y, t.x)
		for d in [n * 16.0 + t * 6.0, -n * 16.0 + t * 6.0, n * 26.0, -n * 26.0]:
			var q: Vector2 = am + d
			if dom.relief.dans_le_bloc(q.x, q.y) and not dir.dans_bati(q, 3.0) and dom.hors_piste(Vector3(q.x, 0, q.y)):
				cand.append(Vector3(q.x, dir._sol(q), q.y))
				break
	_choisir_manches(cand, MANCHES_MAX)
	cand = []
	for c in cretes:
		if not (c as Array).is_empty():
			var b: Array = c[(c as Array).size() / 2]
			cand.append((b[0] as Vector3) + Vector3((b[1] as Vector2).x, 0, (b[1] as Vector2).y) * 1.5)
	_choisir_manches(cand, manches.size() + MANCHES_CRETE)
	if not manches.is_empty():
		add_child(ToileVent.manches(manches))
		n_noeuds += 3


func _choisir_manches(cand: Array, n_max: int) -> void:
	cand.sort_custom(func(a: Vector3, b: Vector3) -> bool: return a.y > b.y)
	for p in cand:
		if manches.size() >= n_max:
			return
		var libre: bool = true
		for e in manches:
			libre = libre and e.distance_to(p) > ECART_MANCHES
		if libre:
			manches.append(p)


## Botte de jalons de rechange (noirs à tête orange) appuyée contre le matelas d'un mât de directions sur trois.
func _bottes() -> void:
	var cases: Dictionary = {}
	var mats: Array = dom.get_meta("mats", [])
	for k in range(mats.size()):
		if k % UN_MAT_SUR != 0:
			continue
		var p: Vector3 = mats[k][0]
		var d: Vector2 = mats[k][1][0][1] if not (mats[k][1] as Array).is_empty() else Vector2(1, 0)
		var x: Vector3 = Vector3(d.x, 0, d.y).normalized()
		var z: Vector3 = Vector3(-d.y, 0, d.x).normalized()
		var o: Vector3 = Vector3(p.x, dir._sol(Vector2(p.x, p.z)), p.z)
		var l: RefCounted = _lot_de(cases, o)
		for j in range(4):
			var pied: Vector3 = o + z * (0.62 + 0.05 * j) + x * (-0.18 + 0.12 * j)
			var tete: Vector3 = o + z * 0.20 + x * (-0.10 + 0.07 * j) + Vector3(0, 1.75 + 0.04 * (j % 2), 0)
			l.barre(pied, pied.lerp(tete, 0.8), 0.035, 0.035, 4)
			l.barre(pied.lerp(tete, 0.8), tete, 0.04, 0.04, 9)
		bottes.append(o)
	_poser_lots(cases, "BotteJalons", 160.0)


func _troncon(cours: Array) -> void:
	if cours.size() >= MIN_TRONCON and n_jalons < MAX_JALONS:
		cretes.append(cours)
		n_jalons += cours.size()


## Jalon jaune fluo à bandes noires (pied à l'origine, 0,4 m enfoncé) : un seul maillage, partagé par les MultiMesh.
func _maillage_jalon() -> Mesh:
	var l: RefCounted = Atlas.Lot.new()
	l.o = Vector3.ZERO
	var y: float = -0.4
	for e in [[0.90, 10], [0.25, 4], [0.50, 10], [0.25, 4], [0.50, 10], [0.25, 4], [0.35, 10]]:
		l.barre(Vector3(0, y, 0), Vector3(0, y + float(e[0]), 0), 0.045, 0.045, int(e[1]))
		y += float(e[0])
	var mi: MeshInstance3D = l.noeud("Jalon", 1.0)
	var m: Mesh = mi.mesh
	mi.free()
	return m


func _poser_cretes() -> void:
	if cretes.is_empty():
		return
	var jalon: Mesh = _maillage_jalon()
	var cases: Dictionary = {}             # Vector2i → [origine, [Transform3D], Lot]
	for cours in cretes:
		for k in range(cours.size()):
			var p: Vector3 = cours[k][0]
			var cle: Vector2i = Vector2i(floori(p.x / CASE), floori(p.z / CASE))
			if not cases.has(cle):
				var lot: RefCounted = Atlas.Lot.new()
				lot.o = Vector3((cle.x + 0.5) * CASE, p.y, (cle.y + 0.5) * CASE)
				cases[cle] = [lot.o, [], lot, ToileVent.Lot.new()]
			var l: RefCounted = cases[cle][2]
			(cases[cle][1] as Array).append(Transform3D(Basis.IDENTITY, p - (cases[cle][0] as Vector3)))
			if k > 0:
				var av: Vector3 = cours[k - 1][0]
				for h in H_CORDES:
					l.barre(av + Vector3(0, h, 0), p + Vector3(0, h, 0), 0.022, 0.022, 10)
				# potelets noirs entre deux jalons (hauteur du sol interpolée entre les deux pieds)
				for j in range(1, PAS_POTELET):
					var pp: Vector3 = av.lerp(p, float(j) / PAS_POTELET)
					l.barre(pp + Vector3(0, -0.4, 0), pp + Vector3(0, H_POTELET, 0), 0.09, 0.09, 11)
					n_potelets += 1
				if k == 3 and cours.size() >= MIN_INTERDIT:
					var di: Vector2 = cours[k][1]
					var bi: Basis = Basis.looking_at(Vector3(di.x, 0, di.y), Vector3.UP)
					var le: Vector3 = (p - av).normalized()
					bi = Basis(le if le.dot(bi.x) > 0.0 else -le, Vector3.UP, bi.z).orthonormalized()
					_banderole_orange(cases[cle][3], Transform3D(bi, av.lerp(p, 0.5) + Vector3(0, 1.30, 0) - Vector3(di.x, 0, di.y) * 0.03), true)
					n_interdits += 1
			if k % PAS_PANNEAU == 1:
				# poteau galva juste derrière les cordes : triangle « avalanche », plaque « hors piste », face à la piste
				var d: Vector2 = cours[k][1]
				var q: Vector2 = Vector2(p.x, p.z) + d * 0.6
				var b: Transform3D = Transform3D(Basis.looking_at(Vector3(d.x, 0, d.y), Vector3.UP), Vector3(q.x, dir._sol(q), q.y))
				l.barre(b.origin + Vector3(0, -0.6, 0), b.origin + Vector3(0, 2.55, 0), 0.06, 0.06, 5)
				l.triangle(b * Transform3D(Basis.IDENTITY, Vector3(0, 2.18, 0.035)), Atlas.rang("avalanche"), 0.62)
				l.plaque(b * Transform3D(Basis.IDENTITY, Vector3(0, 1.52, 0.035)), Atlas.rang("hors_piste"), 0.50, 0.66)
				n_panneaux += 1
	var portee: float = PORTEE_CRETE + CASE * 0.71
	var racine: Node3D = Node3D.new()
	racine.name = "Cretes"
	add_child(racine)
	var fait: int = 0
	for cle in cases:
		fait += 1
		if fait % 6 == 0:
			await _souffle()
			if dom._abandon:
				return
		var xs: Array = cases[cle][1]
		var mm: MultiMesh = MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = jalon
		mm.instance_count = xs.size()
		for k in range(xs.size()):
			mm.set_instance_transform(k, xs[k])
		var mi: MultiMeshInstance3D = MultiMeshInstance3D.new()
		mi.name = "JalonsCrete"
		mi.multimesh = mm
		mi.position = cases[cle][0]
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.visibility_range_end = portee
		racine.add_child(mi)
		n_noeuds += 1
		if (cases[cle][2] as RefCounted).triangles() > 0:
			racine.add_child((cases[cle][2] as RefCounted).noeud("CordesCrete", portee))
			n_noeuds += 1
		if not (cases[cle][3].V as PackedVector3Array).is_empty():
			racine.add_child(cases[cle][3].noeud("ToilesCrete", portee, ToileVent.matiere_toile()))
			n_noeuds += 1


# --- mesure (bancs) --------------------------------------------------------------------------------------------------

## Distribution réelle des pentes au bord des pistes (un point tous les PAS_CRETE, des deux côtés, là où le dehors est du
## hors-piste) et nombre de jalons que donnerait chaque couple de seuils. Sert à régler PENTE_RUPTURE et SAUT_PENTE.
func mesure_bords() -> void:
	var demi: float = PistesDonnees.LARGEUR * 0.5 + 1.5
	var suites: Array = []                 # par piste et par côté : [pente du dehors, saut] (ou -9 hors du cas)
	var P: Array = []
	var S: Array = []
	var total: int = 0
	for ip in range(PistesDonnees.PISTES.size()):
		if String(PistesDonnees.PISTES[ip][0]) == "" or int(PistesDonnees.PISTES[ip][1]) == PistesDonnees.HAUTE_MONTAGNE \
				or (dom._axes[ip] as PackedVector2Array).size() < 2:
			continue
		var pts: PackedVector2Array = dir._descente(ip)
		for sg in [-1.0, 1.0]:
			var suite: Array = []
			var reste: float = PAS_CRETE * 0.5
			for i in range(pts.size() - 1):
				var l: float = pts[i].distance_to(pts[i + 1])
				if l < 1e-3:
					continue
				var t: Vector2 = (pts[i + 1] - pts[i]) / l
				var nrm: Vector2 = Vector2(-t.y, t.x) * sg
				var u: float = reste
				while u < l:
					var q: Vector2 = pts[i] + t * u
					var e: Vector2 = q + nrm * demi
					var o: Vector2 = e + nrm * DEHORS
					total += 1
					if dom.relief.dans_le_bloc(e.x, e.y) and dom.relief.dans_le_bloc(o.x, o.y) and dom.hors_piste(Vector3(e.x + nrm.x * 8.0, 0, e.y + nrm.y * 8.0)):
						var he: float = dir._sol(e)
						var dehors: float = (he - dir._sol(o)) / DEHORS
						var saut: float = dehors - maxf(0.0, (dir._sol(q) - he) / demi)
						suite.append([dehors, saut])
						P.append(dehors)
						S.append(saut)
					else:
						suite.append([-9.0, -9.0])
					u += PAS_CRETE
				reste = u - l
			suites.append(suite)
	P.sort()
	S.sort()
	var n: int = P.size()
	if n == 0:
		return
	var lp: String = ""
	var ls: String = ""
	for c in [0.10, 0.25, 0.50, 0.75, 0.90, 0.95, 0.98, 0.99, 0.995, 0.999]:
		lp += " %.1f %% : %.2f ;" % [c * 100.0, P[mini(n - 1, int(n * c))]]
		ls += " %.1f %% : %.2f ;" % [c * 100.0, S[mini(n - 1, int(n * c))]]
	print("MESURE_BORDS %d points de bord (pas %.0f m), %d longent du hors-piste" % [total, PAS_CRETE, n])
	print("MESURE_BORDS pente du dehors sur %.0f m :%s" % [DEHORS, lp])
	print("MESURE_BORDS pente du dehors moins dévers :%s" % ls)
	for m in [3, 4]:
		for p in [0.25, 0.30, 0.35, 0.40, 0.45, 0.52]:
			var ligne: String = "MESURE_BORDS %d de suite, pente %.2f :" % [m, p]
			for s in [0.10, 0.15, 0.20, 0.25]:
				var nj: int = 0
				var nt: int = 0
				for suite in suites:
					var k: int = 0
					for e in (suite as Array) + [[-9.0, -9.0]]:
						if float(e[0]) >= p and float(e[1]) >= s:
							k += 1
						else:
							if k >= m:
								nj += k
								nt += 1
							k = 0
				ligne += "  saut %.2f → %d jalons, %d tronçons" % [s, nj, nt]
			print(ligne)
