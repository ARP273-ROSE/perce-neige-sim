extends RefCounted
## Départ d'un téléski : UN tracé, dont tout découle (par const ParcoursDepart: GDScript = preload(…)) (retour d'essai du 30/12/2026, téléski de la Bergerie : « tes guides files ne sont
## pas alignés et amènent à rien, mets de la cohérence »). D'arrière en avant : entrée évasée entre deux banderoles à chevrons,
## file entre deux filets parallèles, borne de contrôle des forfaits DANS la file, portillon, prise de la perche. Les guides se touchent bout
## à bout ; les panneaux sont à côté, jamais en travers. Filets, borne, portillon : TeleskiGare._depart ; banderoles et panneaux :
## PanneauxRemontees._gare_aval_teleski ; gens : TeleskiGare.place_file ; jalons et panneaux de piste tenus dehors : emprise().
## Repère de la GARE aval (x, z ; z croît vers l'arrière) ; `_s` : côté de la file.

const LARGEUR: float = 2.0               # entre les deux filets
const Z_PORTILLON: float = 1.6           # derrière le point de prise
const Z_BORNE: float = 6.6
const Z_ENTREE: float = 9.0              # bout des filets, début des banderoles
const EVASE_Z: float = 7.0               # longueur de l'entrée évasée — ESTIMÉ
const EVASE_EXT: float = 3.0             # écartement au bout, côté pistes et côté ligne — ESTIMÉ
const EVASE_INT: float = 1.6
const X_BORNE: float = 0.30              # de l'axe de la borne au filet extérieur : 1,4 m restent libres
const LIBRE: float = 1.2                 # passage garanti (banc_file_teleski)

var q: Vector3                           # point de prise
var s: float                             # côté de la file (signe en x)
var x_int: float                         # filet côté ligne
var x_ext: float                         # filet côté pistes


static func de(l: LigneRemontee) -> RefCounted:
	var p: RefCounted = new()
	p.q = l.vers_gare_aval(l.point_depart_teleski())
	p.s = signf(p.q.x)
	p.x_int = p.q.x + p.s * TeleskiGare.decale_file(l)
	p.x_ext = p.x_int + p.s * LARGEUR
	return p


func milieu() -> float:
	return (x_int + x_ext) * 0.5


## Banderoles de l'entrée, du bout du filet vers l'arrière (x, z) : elles partent du dernier piquet du filet et s'en écartent.
func evasement(exterieur: bool, n: int = 4) -> PackedVector2Array:
	var r: PackedVector2Array = PackedVector2Array()
	for k in range(n + 1):
		var u: float = float(k) / n
		r.append(Vector2((x_ext + s * EVASE_EXT * u * u) if exterieur else (x_int - s * EVASE_INT * u * u), q.z + Z_ENTREE + EVASE_Z * u))
	return r


func borne() -> Vector2:
	return Vector2(x_ext - s * X_BORNE, q.z + Z_BORNE)


## Milieu et largeur de l'entrée de la file (là se tend la banderole d'une ligne fermée).
func entree() -> Array:
	return [Vector3(milieu(), 0.0, q.z + Z_ENTREE), LARGEUR]


## Ligne suivie, de l'entrée évasée à la prise : [point, demi-largeur libre…], pour les gens et pour le banc.
func chemin() -> PackedVector2Array:
	var m: float = milieu() - s * X_BORNE * 0.5            # (à côté de la borne)
	# enrouleurs : la file est plus loin de l'axe ; on ne tourne qu'une fois le bout du filet dépassé (0,2 m du piquet sinon)
	var zs: float = Z_PORTILLON + (-0.4 if absf(x_int - q.x) > 1.0 else 0.5)
	return PackedVector2Array([Vector2(m + s * 0.7, q.z + Z_ENTREE + EVASE_Z), Vector2(m, q.z + Z_ENTREE), Vector2(m, q.z + zs), Vector2(q.x, q.z)])


## Rectangle tenu libre de tout jalon et panneau de piste (repère de la gare) : [centre, demi-largeur, demi-longueur].
func emprise() -> Array:
	var a: float = x_int - s * EVASE_INT
	var b: float = x_ext + s * EVASE_EXT
	var zf: float = q.z + Z_ENTREE + EVASE_Z + 2.0
	return [Vector2((a + b) * 0.5, (q.z + zf) * 0.5), absf(b - a) * 0.5, (zf - q.z) * 0.5]
