class_name ChariotMidi
## Chariot et suspente du téléphérique de l'Aiguille du Midi d'après le modèle 3D acheté de la cabine
## (res://modeles_prives/, hors dépôt ; sans lui, le chariot dessiné de VehiculeRemontee._cabine_tph) : une rangée de
## huit galets à bandage orange sur le porteur, quatre balanciers de deux galets articulés par la ligne
## (articuler_paires_tph), le corps (palonniers, poutre, attaches du tracteur, articulation) et la suspente, articulée
## au flanc du chariot (rien sous le porteur : le sabot des pylônes y passe). Échelle unique, celle de la caisse en
## longueur (0,3991) ; chariot redressé à plat ; mât VERTICAL comme dans le modèle, DX_SUSPENTE m à côté du porteur, la
## caisse centrée sous lui : le chariot est posé DX_SUSPENTE m en dedans de l'axe de la caisse, vers l'intérieur de la
## ligne (mât vers l'extérieur), et Telepherique.dx_porteur_tph décale d'autant porteur, tracteur et sabots.
## Pivots : Cimes-modeles/outils/m23_chariot_midi.py (repère du véhicule : origine sur l'axe du porteur, au milieu des
## galets ; x en travers, y en haut, z le long de la voie).

const MODELE: String = "chariot_midi"

## Pivots des pièces (m23_chariot_midi.py).
const PIVOTS: Dictionary = {
	"cadre": Vector3(0.0000, 0.0000, 0.0000),
	"galet_0": Vector3(0.0000, 0.2091, -1.6715),
	"galet_1": Vector3(0.0000, 0.2091, -1.2251),
	"galet_2": Vector3(0.0000, 0.2091, -0.6787),
	"galet_3": Vector3(0.0000, 0.2091, -0.2309),
	"galet_4": Vector3(0.0000, 0.2091, 0.2315),
	"galet_5": Vector3(0.0000, 0.2091, 0.6820),
	"galet_6": Vector3(0.0000, 0.2091, 1.2217),
	"galet_7": Vector3(0.0000, 0.2091, 1.6709),
	"paire_0": Vector3(0.0000, 0.0000, -1.4483),
	"paire_1": Vector3(0.0000, 0.0000, -0.4548),
	"paire_2": Vector3(0.0000, 0.0000, 0.4568),
	"paire_3": Vector3(0.0000, 0.0000, 1.4463),
	"suspente": Vector3(0.0000, 0.0000, 0.0000),
}
## Articulation chariot / suspente (axe en travers) : centre du balancement de la caisse.
const ARTICULATION: Vector3 = Vector3(0.0000, -0.2404, -0.0204)
## Rayon des galets au fond de la gorge (posés sur le porteur, R_CABLE).
const R_GALET: float = 0.1856
## Axe du mât de suspente (et de la caisse) à côté de l'axe du porteur, en travers (modèle : 0,73 × 0,3991).
const DX_SUSPENTE: float = 0.2914

static var _verrou: Mutex = Mutex.new()
static var _cache: Dictionary = {}       # rouge ? -> {pièce : maillage habillé}


static func existe() -> bool:
	return Modeles3D.existe(MODELE)


## Maillages habillés des pièces ; 1er tronçon (`rouge`) : corps rouge, galets nus (photos), comme le chariot dessiné.
static func maillages(rouge: bool) -> Dictionary:
	_verrou.lock()
	var deja: Dictionary = _cache.get(rouge, {})
	_verrou.unlock()
	if not deja.is_empty():
		return deja
	var res: Dictionary = {}
	var habit: Callable = func(k: String) -> Material:
		var nom: String = k if not k.is_empty() else "peinture_anthracite"
		if rouge and nom == "peinture_anthracite":
			nom = "cabine_rouge"
		return RemonteeKit.mat(nom)
	var src: Dictionary = Modeles3D.maillages(MODELE)
	for k in src:
		res[k] = Modeles3D.habiller(src[k], habit)
	_verrou.lock()
	if not _cache.has(rouge):
		_cache[rouge] = res
	res = _cache[rouge]
	_verrou.unlock()
	return res


## Pose le chariot dans `ch` (nœud « Pince » du véhicule) et la suspente dans le véhicule `v` ; renvoie le pivot du
## balancement (l'articulation). Les balanciers passent par v._paire_tph (posés par la ligne), les galets roulent
## (v._galets_roul, méta r). `cote` (v.cote_tph, ±1) : côté extérieur de la ligne, où va le mât ; sur la voie −x, le
## chariot et la suspente sont posés en miroir.
static func poser(v: VehiculeRemontee, ch: Node3D, rouge: bool, cote: float) -> Vector3:
	var sx: float = -1.0 if cote < 0.0 else 1.0
	var x_ch: float = -sx * DX_SUSPENTE              # axe du porteur dans le repère du véhicule (caisse en x = 0)
	ch.position.x = x_ch
	ch.scale = Vector3(sx, 1.0, 1.0)
	var mm: Dictionary = maillages(rouge)
	var mi := func(pere: Node3D, nom: String, pos: Vector3) -> MeshInstance3D:
		var m: MeshInstance3D = MeshInstance3D.new()
		m.name = nom
		m.mesh = mm.get(nom)
		m.position = pos
		pere.add_child(m)
		return m
	mi.call(ch, "cadre", PIVOTS["cadre"])
	for k in range(4):
		var pp: Vector3 = PIVOTS["paire_%d" % k]
		var ga: Vector3 = PIVOTS["galet_%d" % (2 * k)]
		var gb: Vector3 = PIVOTS["galet_%d" % (2 * k + 1)]
		var paire: Node3D = v._paire_tph(ch, 0.0, pp.z, absf(gb.z - ga.z) * 0.5)
		mi.call(paire, "paire_%d" % k, Vector3.ZERO)
		for j in [2 * k, 2 * k + 1]:
			var gn: Node3D = Node3D.new()
			gn.name = "GaletChariot"
			gn.position = (PIVOTS["galet_%d" % j] as Vector3) - pp
			gn.set_meta("r", R_GALET)
			paire.add_child(gn)
			mi.call(gn, "galet_%d" % j, Vector3.ZERO)
			v._galets_roul.append(gn)
	var sus: Node3D = Node3D.new()
	sus.name = "SuspenteMidi"
	sus.position = Vector3(x_ch, 0.0, 0.0)
	sus.scale = Vector3(sx, 1.0, 1.0)
	v.add_child(sus)
	mi.call(sus, "suspente", PIVOTS["suspente"])
	return Vector3(x_ch, ARTICULATION.y, ARTICULATION.z)
