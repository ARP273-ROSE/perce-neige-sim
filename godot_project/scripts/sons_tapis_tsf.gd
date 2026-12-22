class_name SonsTapisTsf
extends Node
## Sons d'un départ de télésiège fixe à tapis (demande d'utilisateur du 21/12/2026, sur ses propres prises ;
## outils/sons_tapis_tsf.py) : portillons à leur mouvement réel (TapisTsf.evenements), poulie motrice entendue de près,
## galets de sortie de gare à bord. L'ambiance au pied et le portique du forfait passent par SonsRemontees.
## Les prises des portillons sont ADAPTÉES (aucun mouvement de portillon dans la prise) ; le reste est enregistré.

const PORTEE_MOTRICE: float = 45.0           # m, la prise faite sous la poulie s'efface au-delà — ESTIMÉ
const DB_MOTRICE: float = -9.0               # dB, sous l'ambiance de gare qui joue avec elle — ESTIMÉ
const PORTEE_PORTILLONS: float = 40.0

## Bancs : [t, son, hauteur].
static var journal: Array = []

var sons: SonsRemontees = null
var _motrice: AudioStreamPlayer3D = null
var _lg: LigneRemontee = null
var _zone: String = ""
var _suivies: Array = []                     # tapis pris en charge à l'image d'avant


static func ambiance(lg: LigneRemontee, aval: bool, defaut: String) -> String:
	return "tsft_gare" if aval and lg.tapis != null else defaut


## À chaque image, à pied comme à bord (SonsRemontees) ; `sk` : oreille.
func maj(delta: float, sk: Vector3) -> void:
	var pres: LigneRemontee = null
	var suivies: Array = []
	for e in sons._gares:
		var lg: LigneRemontee = e[1] if e[1] != null and is_instance_valid(e[1]) else null
		if lg == null or lg.tapis == null or not lg.roule:
			continue
		var c: Vector3 = lg.global_transform * Vector3(0.0, lg.terrain(0.0) + 4.0, lg.l_gare)
		var pp: Vector3 = lg.global_transform * Vector3(lg.tapis.x, lg.tapis.y + 0.9, lg.tapis.z_portes)
		var h: float = float(SonsRemontees.accord("tsft_portillon", lg.regime())[1])
		var id_t: int = lg.tapis.get_instance_id()
		suivies.append(id_t)
		# (prise en charge : les mouvements d'avant sont passés, sinon ils partiraient tous d'un coup)
		if not id_t in _suivies:
			lg.tapis.evenements.clear()
		for ev in lg.tapis.evenements:
			if pp.distance_to(sk) < PORTEE_PORTILLONS:
				var nom: String = "tsft_portillon_" + String(ev)
				sons._file.append([sons._t, nom, true, pp, -2.0 + randf_range(-1.0, 1.0), h * randf_range(0.97, 1.03)])
				if SonsRemontees.journaliser:
					journal.append([sons._t, nom, h])
		lg.tapis.evenements.clear()
		if pres == null and c.distance_to(sk) < PORTEE_MOTRICE:
			pres = lg
			_maj_motrice(delta, lg, c)
	_suivies = suivies
	if pres == null and _motrice != null and _motrice.playing:
		_motrice.volume_db = move_toward(_motrice.volume_db, -60.0, delta * 60.0)
		if _motrice.volume_db <= -59.0:
			_motrice.stop()
	_galets_sortie()


func _maj_motrice(delta: float, lg: LigneRemontee, c: Vector3) -> void:
	if _motrice == null:
		_motrice = sons._joueur_gare(4.0, PORTEE_MOTRICE)
		_motrice.stream = sons._sons["tsft_motrice"]
		_motrice.volume_db = -60.0
	var r: float = clampf(lg.regime(), 0.0, 1.0)
	if _lg != lg:
		_motrice.volume_db = -60.0
		_lg = lg
	_motrice.global_position = c
	var a: Array = SonsRemontees.accord("tsft_motrice", r)
	if not _motrice.playing and r > 0.02:
		_motrice.play(randf() * 2.0)
	_motrice.volume_db = move_toward(_motrice.volume_db, -60.0 if r < 0.02 else DB_MOTRICE + float(a[0]), delta * 40.0)
	_motrice.pitch_scale = float(a[1])


## À bord : la batterie de galets à la sortie de la gare, à l'instant où le siège quitte la gare.
func _galets_sortie() -> void:
	var ab: Array = sons.domaine.a_bord
	if ab.is_empty() or not is_instance_valid(ab[0]) or (ab[0] as LigneRemontee).tapis == null or int(ab[1]) >= (ab[0] as LigneRemontee).nombre_vehicules():
		_zone = ""
		return
	var lg: LigneRemontee = ab[0]
	var z: String = String(lg.zone(float(lg._vehicules[int(ab[1])][1]))[0])
	if _zone == "gare_aval" and z == "ligne":
		var h: float = float(SonsRemontees.accord("tsft_galets", lg.regime())[1])
		sons._coup(lg, "tsft_galets", h)
		if SonsRemontees.journaliser:
			journal.append([sons._t, "tsft_galets", h])
	_zone = z


func couper() -> void:
	_suivies.clear()
	if _motrice != null:
		_motrice.stop()
