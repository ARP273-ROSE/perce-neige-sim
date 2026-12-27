## Lumière intérieure de l'abri où se tient le joueur la nuit : cabine de remontée, voiture de train, gare couverte
## (27/12/2026, retour d'essai : « dans la nuit la structure de tes bâtiments est plus lumineuse que le relief comme le
## pylône du Gros Rognon »). Avant, cette lumière était l'ambiante du monde entier : vus de la cabine, pylônes, gares et
## bâtiments du dehors la recevaient aussi, jusqu'à trente fois la lumière de la nuit, alors que le relief, dessiné sans
## ombrage, restait nocturne. Ici, quatre lumières directionnelles sans ombre ni reflet, aux sommets d'un tétraèdre
## régulier : quelle que soit l'orientation d'une face, la somme des quatre cosinus positifs vaut 1 en moyenne (0,82 à
## 1,15), c'est une ambiante. Elles n'éclairent que la couche COUCHE, donnée aux seuls maillages de l'abri. Des
## directionnelles, et non une lampe : la variante de nuanceur du soleil sert déjà partout (pas de gel sur la PWA).

extends Node3D

const COUCHE: int = 1 << 5
const DIRECTIONS: Array = [Vector3(1, 1, 1), Vector3(1, -1, -1), Vector3(-1, 1, -1), Vector3(-1, -1, 1)]
## Une pièce plus longue n'est pas dans l'abri (câble, galets de toute la ligne, façade d'un grand bâtiment).
const TAILLE_MAX: float = 90.0
const REPRISE: float = 1.0                 # s : pièces posées entre-temps (niveau de détail d'une cabine)

var _lampes: Array = []
var _cle: Variant = null                   # abri éclairé : véhicule, ou emprise de gare (Array d'EclairagesNuit.gares)
var _pieces: Array = []                    # instances qui portent la couche
var _t: float = 0.0


func _init() -> void:
	name = "LumiereAbri"
	for d in DIRECTIONS:
		var l: DirectionalLight3D = DirectionalLight3D.new()
		l.basis = Basis.looking_at((d as Vector3).normalized(), Vector3.UP)
		l.light_cull_mask = COUCHE
		l.light_specular = 0.0
		l.light_volumetric_fog_energy = 0.0
		l.shadow_enabled = false
		l.sky_mode = DirectionalLight3D.SKY_MODE_LIGHT_ONLY
		l.visible = false
		add_child(l)
		_lampes.append(l)


## Abri `cle` éclairé à `clarte` (clarté linéaire reçue par une face, teinte `couleur`), racines des pièces à éclairer ;
## `cle` null ou clarté nulle : éteint. `emprise` (repère de l'abri → demi-tailles) : seulement les pièces qui y entrent.
func regler(cle: Variant, clarte: float, couleur: Color, racines: Array, dt: float, emprise: Array = []) -> void:
	if cle == null or clarte < 0.002:
		eteindre()
		return
	_t -= dt
	if not is_same(cle, _cle) or _t <= 0.0:
		_t = REPRISE
		if not is_same(cle, _cle):
			_rendre()
			_cle = cle
		_donner(racines, emprise)
	for l in _lampes:
		(l as DirectionalLight3D).light_energy = clarte
		(l as DirectionalLight3D).light_color = couleur
		(l as DirectionalLight3D).visible = true


func eteindre() -> void:
	if _cle == null and _pieces.is_empty():
		return
	_rendre()
	_cle = null
	for l in _lampes:
		(l as DirectionalLight3D).visible = false


func _rendre() -> void:
	for p in _pieces:
		if is_instance_valid(p):
			(p as VisualInstance3D).layers &= ~COUCHE
	_pieces.clear()


func _donner(racines: Array, emprise: Array) -> void:
	for r in racines:
		if not is_instance_valid(r):
			continue
		var l: Array = (r as Node).find_children("*", "GeometryInstance3D", true, false)
		if r is GeometryInstance3D:
			l.append(r)
		for n in l:
			var g: GeometryInstance3D = n
			if g.layers & COUCHE or not g.is_inside_tree():
				continue
			if not emprise.is_empty() and not (r is SkieurJoueur) and not _dans(g, emprise):
				continue
			g.layers |= COUCHE
			_pieces.append(g)


## Pièce dont la boîte touche l'emprise d'une gare (EclairagesNuit.gares) et n'est pas plus longue que TAILLE_MAX.
static func _dans(g: GeometryInstance3D, e: Array) -> bool:
	var b: AABB = ((e[0] as Transform3D) * g.global_transform) * g.get_aabb()
	if maxf(b.size.x, b.size.z) > TAILLE_MAX:
		return false
	return b.intersects(AABB(Vector3(-float(e[1]), float(e[3]), -float(e[2])),
		Vector3(2.0 * float(e[1]), float(e[4]) - float(e[3]), 2.0 * float(e[2]))))
