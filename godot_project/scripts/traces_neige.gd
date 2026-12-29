## Traces dans la neige fraîche (demande du 21/12/2026).
## 1. Décor : hors piste, couloirs déjà skiés entre des bandes vierges. Descentes tirées au sort, toujours les mêmes, qui
##    suivent la pente du relief à 25 m ; denses près des remontées et des pistes, rares ailleurs. Cuites par carrés de
##    128 m dans une Texture2DArray (distance au bord, sens du bord, brassage) sur un fil de travail, ou par tranches
##    sans fil ; le nuanceur du relief n'en tire que des normales et de l'ombre, aucune géométrie.
## 2. Skieur (et figurants proches) : ruban posé sur la neige, qui multiplie la couleur du sol. Deux sillons à plat, bande
##    raclée en dérapage, rejets du côté extérieur, empreintes à pied.
## 3. Une seule valeur d'enfoncement (enfoncement()) donne la profondeur des traces et le freinage des skis.
## Rien sur les pistes damées (masque du relief), les traces de téléskis, les ouvrages, les routes, la roche.
class_name TracesNeige
extends Node3D

# --- neige ------------------------------------------------------------------------------------------------------------
const FRAICHE_BEAU: float = 0.25         # m de neige non tassée, hors piste, quelques jours après la chute (ESTIMÉ)
const FRAICHE_NEIGE: float = 0.35        # m, jour de neige (ESTIMÉ)
## Tassement : part écrasée f = 1 − ρ0/ρ(p), avec ρ = ρ0·(1 + √(p/P0)) : p = P0·(f/(1−f))². P0 ESTIMÉ (neige fraîche
## d'une centaine de kg/m³ : de l'ordre du kilopascal).
const P0: float = 1020.0
const MASSE: float = 80.0                # kg, skieur équipé
const SKI_L: float = 1.6                 # m de semelle qui porte
const SKI_B: float = 0.10                # m, largeur au patin
const PIED_S: float = 0.030              # m², une chaussure de ski (à pied, tout le poids sur une)
const V_DEJAUGE: float = 25.0            # m/s : la vitesse porte les skis (ESTIMÉ)
const PART_TRACE: float = 0.35           # neige meuble restant dans un couloir déjà skié (ESTIMÉ)
## Comblement par le vent les jours de neige : m/s de trace par (m/s de rafale au-dessus de 6)² (ESTIMÉ : 20 cm en 20 min
## par rafales de 13 m/s)
const TRANSPORT: float = 3.4e-6

# --- décor --------------------------------------------------------------------------------------------------------------
const TUILE: float = 128.0
const CELLULE: float = 64.0              # une cellule du sol fait partir au plus N_CELL descentes
const N_CELL: int = 15
const PORTEE_TRACE: float = 170.0        # longueur maxi d'une descente (m)
const HALO: float = 1.0                  # m écrits autour d'un couloir
const PAUSE_EFFACE: float = 0.5
const EFFACES_MAX: int = 600

# --- traces du joueur ------------------------------------------------------------------------------------------------------
const PAS: float = 0.6                   # m entre deux sections du ruban
const N_BLOC: int = 24                   # sections par maillage
const U: Array = [-1.0, -0.5, 0.0, 0.5, 1.0]
const RECUL: float = 0.8                 # la trace naît aux talons des skis
const FIGURANTS: int = 4
const R_FIGURANTS: float = 60.0
const PAS_PIED: float = 0.65

const ENTETE: String = """
uniform sampler2DArray tn_carte : filter_linear_mipmap, repeat_enable;
uniform vec4 tn_etat = vec4(0.0);      // profondeur (m), rayon (m), carrés par côté, ciel couvert
uniform vec4 tn_tex = vec4(1.0);       // texels utiles par carré, texels, marge, 1 : complet
void traces_neige(vec3 p, vec3 cam, float place, float grain_px, vec3 n_lisse, inout vec3 n, inout vec3 teinte, inout float vu) {
	float k = place * (1.0 - smoothstep(tn_etat.y * 0.65, tn_etat.y, distance(p.xz, cam.xz)));
	if (k <= 0.004) {
		return;
	}
	vec3 n_brut = n;
	n = normalize(mix(n, n_lisse, 0.6 * k));     // neige vierge : lisse
	if (tn_etat.x < 0.005) {
		return;
	}
	vec2 q = p.xz / 128.0;
	vec2 c = floor(q);
	vec2 l = mod(c, tn_etat.z);
	float texel = 128.0 / tn_tex.x;
	vec4 t = textureLod(tn_carte, vec3(((q - c) * tn_tex.x + tn_tex.z) / tn_tex.y, l.y * tn_etat.z + l.x),
		clamp(log2(max(grain_px / texel, 1.0)), 0.0, 3.0));
	float d = (t.b - 0.5) * 4.0;
	if (d < -0.9 - grain_px) {
		return;
	}
	vec2 dir = (t.rg - vec2(0.5)) * 2.0;     // vers l'intérieur du couloir
	float prof = tn_etat.x;
	vec2 boules = vec2(0.0);
	if (tn_tex.w > 0.5 && grain_px < 0.5) {
		vec3 b1 = textureLod(tn_carte, vec3(p.xz / 3.7, tn_etat.z * tn_etat.z), log2(max(grain_px * tn_tex.y / 3.7, 1.0))).rgb - vec3(0.5);
		vec3 b2 = textureLod(tn_carte, vec3(p.zx / 11.3 + vec2(0.31, 0.17), tn_etat.z * tn_etat.z), log2(max(grain_px * tn_tex.y / 11.3, 1.0))).rgb - vec3(0.5);
		boules = b1.rg * 1.3 + b2.gr * 0.9;
		d += (b1.b + b2.b) * 0.22;             // bord un peu déchiqueté
	}
	float w = max(0.11, 0.75 * grain_px);
	float s = clamp((d + w) / (2.0 * w), 0.0, 1.0);
	float fond = s * s * (3.0 - 2.0 * s);
	float paroi = prof * 6.0 * s * (1.0 - s) / (2.0 * w);
	n = normalize(mix(n, n_brut, fond) + (vec3(dir.x, 0.0, dir.y) * paroi + vec3(boules.x, 0.0, boules.y) * fond * t.a) * k);
	// pied de paroi : ciel en partie caché, ombre bleutée ; ombre portée de la paroi quand le soleil vient de derrière elle
	float fin_px = 1.0 - smoothstep(0.6, 2.2, grain_px);
	float creux = fond * exp(-max(d, 0.0) / (1.5 * prof + 0.05)) * k * fin_px * smoothstep(0.0, 0.15, prof);
	vec3 so = normalize(soleil);
	float ombre = prof * max(-dot(dir, so.xz), 0.0) / max(so.y, 0.06);
	vu = 1.0 - k * fond * fin_px * (1.0 - 0.75 * tn_etat.w) * (1.0 - smoothstep(ombre * 0.75, ombre + 0.08, max(d, 0.0))) * smoothstep(0.02, 0.10, ombre);
	teinte = mix(vec3(1.0), vec3(0.66, 0.75, 0.88), creux * 0.55) * (1.0 - 0.035 * fond * k);
}
"""
const _APPEL: String = """vec3 tn_n = %s;
	vec3 tn_t = vec3(1.0);
	float tn_vu = 1.0;
	if (tn_etat.y > 0.0) {
		vec2 tn_g = fwidth(pw.xz);
		traces_neige(pw, cam, neige * (1.0 - smoothstep(0.04, 0.30, dam)), sqrt(max(tn_g.x, 0.001) * max(tn_g.y, 0.001)) + 0.15 * max(tn_g.x, tn_g.y), n, tn_n, tn_t, tn_vu);
	}
	float l = 0.36 + 0.74 * max(dot(tn_n, normalize(soleil)), 0.0) * tn_vu;"""

const RUBAN: String = """shader_type spatial;
render_mode unshaded, fog_disabled, cull_disabled, blend_mul, depth_draw_never, shadows_disabled;
// UV : travers (m), long (m) ; UV2 : demi-largeur raclée (m), niveau de neige où la trace disparaît (m) ;
// COLOR : dérapage, rejet à gauche, rejet à droite, à pied
uniform sampler2D pistes : filter_linear, repeat_disable;
uniform float avec_pistes = 0.0;
uniform vec4 bloc = vec4(0.0, 0.0, 1.0, 1.0);
uniform float tombee = 0.0;
uniform float voile = 0.0;
uniform float gamma = 1.0;
global uniform vec3 pn_soleil;
global uniform vec4 pn_meteo;
varying vec3 pw;
varying vec3 nw;
varying vec3 tw;
void vertex() {
	pw = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	nw = NORMAL;
	tw = TANGENT;
	// posé sur la neige, et ramené vers l'œil : le relief affiché n'a pas la même maille à toute distance
	vec3 v = CAMERA_POSITION_WORLD - pw;
	float d = length(v);
	vec3 q = pw + vec3(0.0, 0.03, 0.0) + v / max(d, 0.01) * min(0.012 * d, 0.5 * d);
	VERTEX = (inverse(MODEL_MATRIX) * vec4(q, 1.0)).xyz;
}
float creux(float x, float demi, float bord) {
	return 1.0 - smoothstep(demi - bord, demi + bord, abs(x));
}
float hache(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float bruit(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hache(i), hache(i + vec2(1.0, 0.0)), f.x), mix(hache(i + vec2(0.0, 1.0)), hache(i + vec2(1.0, 1.0)), f.x), f.y);
}
// hauteur de la neige (m) au travers u, au long s
float profil(vec2 us, float z, float demi, vec4 m, float px) {
	float b = max(0.035 + 0.10 * z, 0.7 * px);
	float u = us.x;
	if (m.a > 0.5) {
		// empreintes : une chaussure de 0,30 × 0,11 m tous les PAS_PIED, à gauche puis à droite
		float k = floor(us.y / 0.65);
		float cote = mod(k, 2.0) < 0.5 ? -0.11 : 0.11;
		float v = (fract(us.y / 0.65) - 0.5) * 0.65;
		vec2 e = vec2((u - cote) / 0.075, v / 0.17);
		return -z * (1.0 - smoothstep(1.0 - b * 5.0, 1.0 + b * 5.0, length(e)));
	}
	float skis = max(creux(u - 0.16, 0.055 + 0.15 * z, b), creux(u + 0.16, 0.055 + 0.15 * z, b));
	float racle = creux(u, demi, b);
	float h = -z * mix(skis, racle * 0.9, m.r);
	// rejets : bourrelet au bord, grumeleux
	float rg = exp(-pow((u + demi + 0.14) / 0.13, 2.0)) * m.g;
	float rd = exp(-pow((u - demi - 0.14) / 0.13, 2.0)) * m.b;
	return h + z * (rg + rd) * 0.7;
}
void fragment() {
	float z = max(UV2.y - tombee, 0.0);
	float dam = avec_pistes > 0.5 ? texture(pistes, (pw.xz - bloc.xy) / (bloc.zw - bloc.xy)).r : 0.0;
	float d = distance(pw, CAMERA_POSITION_WORLD);
	float px = max(length(vec2(dFdx(UV.x), dFdy(UV.x))), 0.0005);
	float k = (1.0 - smoothstep(0.04, 0.30, dam)) * exp(-d * pn_meteo.x) * (1.0 - smoothstep(0.15, 0.5, px))
		* (1.0 - smoothstep(abs(UV2.x) + 0.42, abs(UV2.x) + 0.5, abs(UV.x)));
	vec3 f = vec3(1.0);
	if (z > 0.004 && k > 0.004) {
		float e = max(0.02, px);
		float gr = 0.0;
		vec2 g2 = vec2(0.0);
		if (px < 0.05) {
			vec2 q = mod(pw.xz, 512.0) * 6.0;
			gr = bruit(q);
			float g3 = bruit(q * 2.3 + vec2(5.3, 1.7));
			g2 = vec2(bruit(q + vec2(0.35, 0.0)) - gr + 0.4 * (bruit(q * 2.3 + vec2(5.65, 1.7)) - g3), bruit(q + vec2(0.0, 0.35)) - gr + 0.4 * (bruit(q * 2.3 + vec2(5.3, 2.05)) - g3)) * (1.0 - px / 0.05);
		}
		float h0 = profil(UV, z, UV2.x, COLOR, px);
		float hu = (profil(UV + vec2(e, 0.0), z, UV2.x, COLOR, px) - h0) / e;
		float hs = COLOR.a > 0.5 ? (profil(UV + vec2(0.0, e), z, UV2.x, COLOR, px) - h0) / e : 0.0;
		vec3 n0 = normalize(nw);
		vec3 tu = normalize(tw);
		vec3 ts = cross(n0, tu);
		float remue = clamp(abs(h0) / max(z, 0.01), 0.0, 1.0) * mix(0.35, 1.0, max(COLOR.r, max(COLOR.g, COLOR.b)));
		vec3 n = normalize(n0 - tu * hu + ts * hs + vec3(g2.x, 0.0, g2.y) * remue * 0.9);
		vec3 so = normalize(pn_soleil);
		float l0 = 0.36 + 0.74 * max(dot(n0, so), 0.0);
		float l1 = 0.36 + 0.74 * max(dot(n, so), 0.0);
		float c = clamp(-h0 / 0.25, 0.0, 1.0);
		f = vec3(l1 / l0) * mix(vec3(1.0), vec3(0.70, 0.78, 0.90), c * 0.6);
		f = mix(vec3(1.0), f, k);
	}
	ALBEDO = pow(clamp(f, vec3(0.0), vec3(1.6)), vec3(gamma));
}
"""

static var deceleration: float = 0.0     # m/s² : ce que la neige écrasée prend au skieur (SkieurJoueur._glisser)
static var actif: bool = not "--sans-traces" in OS.get_cmdline_user_args()   # « --sans-traces » : bancs avant / après

var main: Node = null
var skieur: Node = null
var relief: Node = null
var domaine: Node = null
var enfonce: float = 0.0                 # enfoncement du moment sous le joueur (m)
var fraiche: float = FRAICHE_BEAU
var tombee: float = 0.0                  # m comblés depuis le début (neige et vent)
var prof_decor: float = 0.0
var heures_ski: float = 2.4              # heures de domaine ouvert depuis la dernière chute
var cout_us: int = 0
var tuiles_cuites: int = 0
var cuisson_us: int = 0
var complet: bool = true                 # version pleine ; faux : iPad, web, petites cartes

var a_jour: bool = false                 # tous les carrés autour de la caméra sont cuits
var _n: int = 6
var _px: int = 256
var _marge: int = 8
var _rayon: float = 300.0
var _tex: Texture2DArray = null
var _tuiles: Dictionary = {}             # couche → {t: Vector2i, o: octets, rang}
var _file: Array = []
var _job: Dictionary = {}
var _tache: int = -1
var _cache: Dictionary = {}
var _pres: Dictionary = {}
var _routes: Dictionary = {}
var _routes_vues: bool = false
var _pret: bool = false
var _rang: int = 0
var _taux_cuit: float = -1.0
var _nb_mats: int = -1
var _etat_pose: Vector4 = Vector4(-1, 0, 0, 0)
var _unix: float = -1.0
var _mode_neige: int = -1
var _t_lent: float = 0.0
var _effaces: Array = []
var _t_efface: float = 0.0
var _mat: ShaderMaterial = null
var _pistes_ok: bool = false
var _pistes_joueur: Dictionary = {}      # suiveur → état de sa trace
var _blocs: Array = []                   # [MeshInstance3D, sections, suiveur, rang]
var _blocs_max: int = 40
var _meuble: float = 0.0
var _p_meuble: Vector3 = Vector3.INF
var _t_meuble: float = 0.0


## Le nuanceur du relief (tuiles, anneaux, grille fine, pièces des gares : le même texte) lit la carte des traces : une
## seule fonction du point du monde, donc sans raccord entre les niveaux de détail.
static func injecter(code: String) -> String:
	if not actif or not code.contains("uniform sampler2D masque_gares"):
		return code
	for nm in ["n_fin.xyz", "n"]:
		var l: String = "float l = 0.36 + 0.74 * max(dot(%s, normalize(soleil)), 0.0);" % nm
		if code.contains(l):
			return code.replace(l, _APPEL % nm).replace("vec3 en_hiver(", ENTETE + "vec3 en_hiver(") \
				.replace("return mix(c, mix(c", "blanc *= tn_t;\n\treturn mix(c, mix(c")
	return code


# --- la valeur commune : enfoncement ------------------------------------------------------------------------------------

## Part de l'épaisseur meuble écrasée sous une pression p (Pa).
static func tassement(p: float) -> float:
	var r: float = sqrt(maxf(p, 0.0) / P0)
	return r / (1.0 + r)


## Travail de tassement (J par m² de semelle), l'intégrale de la même loi jusqu'à l'enfoncement z dans h m de neige.
static func travail(z: float, h: float) -> float:
	if h < 0.005 or z <= 0.0:
		return 0.0
	var f: float = clampf(z / h, 0.0, 0.95)
	return h * P0 * (f + 1.0 / (1.0 - f) - 1.0 + 2.0 * log(1.0 - f))


## Enfoncement (m) des skis : poids × charge du virage sur deux semelles, allégé par la vitesse.
static func enfoncement_skis(h: float, charge: float, v: float) -> float:
	return h * tassement(MASSE * 9.81 * charge / (2.0 * SKI_B * SKI_L) / (1.0 + pow(v / V_DEJAUGE, 2.0)))


static func enfoncement_pied(h: float) -> float:
	return h * tassement(MASSE * 9.81 / PIED_S)


## Freinage (m/s²) : deux semelles ouvrent la neige sur leur largeur, le travail ci-dessus par mètre avancé.
static func freinage(z: float, h: float) -> float:
	return 2.0 * SKI_B * travail(z, h) / MASSE


## Neige meuble (m) au point : 0 sur le damé, les ouvrages, les routes, la roche, sous la limite de la neige.
func neige_meuble(p: Vector3) -> float:
	if relief == null or not relief.pret or domaine == null:
		return 0.0
	if p.y < ReliefDonnees.LIMITE_NEIGE.x or not domaine.hors_piste(p):
		return 0.0
	if absf(p.y - relief.hauteur_sol(p.x, p.z)) > 0.25 or sur_route(p.x, p.z):
		return 0.0
	if relief.couloirs != null and relief.couloirs.sur_trace(p.x, p.z):
		return 0.0
	var dam: float = dame(p.x, p.z)
	if dam >= 0.30:
		return 0.0
	var ny: float = relief.normale_sol(p.x, p.z).y
	return fraiche * (1.0 - smoothstep(0.04, 0.30, dam)) * smoothstep(0.66, 0.80, ny) * (PART_TRACE if dans_couloir(p.x, p.z) else 1.0)


## Masque des pistes gardé en mémoire (un octet par point ; à demi-définition sur la version allégée) : la physique et le
## nuanceur lisent le même, surfaces damées comprises (hors_piste ne connaît que les axes).
static func garder_masque(im: Image) -> void:
	if not actif or im == null:
		return
	var i2: Image = im.duplicate()
	if i2.is_compressed():
		i2.decompress()
	i2.convert(Image.FORMAT_L8)
	i2.clear_mipmaps()
	if OS.has_feature("web") or PerfManager.allege or PerfManager.cran_courant >= 3:
		i2.resize(maxi(i2.get_width() / 2, 1), maxi(i2.get_height() / 2, 1), Image.INTERPOLATE_BILINEAR)
	_masque_l = i2.get_width()
	_masque_h = i2.get_height()
	_masque = i2.get_data()


static var _masque: PackedByteArray = PackedByteArray()
static var _masque_l: int = 0
static var _masque_h: int = 0


## Part damée (0..1) au point, bilinéaire comme la lecture du nuanceur.
static func dame(x: float, z: float) -> float:
	if _masque_l < 2 or _masque_h < 2:
		return 0.0
	var fx: float = clampf((x - ReliefDonnees.X_OUEST) / (ReliefDonnees.X_EST - ReliefDonnees.X_OUEST) * _masque_l - 0.5, 0.0, _masque_l - 1.001)
	var fz: float = clampf((z - ReliefDonnees.Z_NORD) / (ReliefDonnees.Z_SUD - ReliefDonnees.Z_NORD) * _masque_h - 0.5, 0.0, _masque_h - 1.001)
	var k: int = int(fz) * _masque_l + int(fx)
	var u: float = fx - int(fx)
	return lerpf(lerpf(_masque[k], _masque[k + 1], u), lerpf(_masque[k + _masque_l], _masque[k + _masque_l + 1], u), fz - int(fz)) / 255.0


## Le point est-il dans un couloir déjà skié du décor ? (la carte que lit le nuanceur)
func dans_couloir(x: float, z: float) -> bool:
	if prof_decor < 0.02:
		return false
	var t: Vector2i = Vector2i(floori(x / TUILE), floori(z / TUILE))
	var e: Dictionary = _tuiles.get(_couche(t), {})
	if e.is_empty() or e["t"] != t or not e.has("o"):
		return false
	var u: float = float(_px - 2 * _marge) / TUILE
	var i: int = clampi(int((x - t.x * TUILE) * u) + _marge, 0, _px - 1)
	var j: int = clampi(int((z - t.y * TUILE) * u) + _marge, 0, _px - 1)
	return (e["o"] as PackedByteArray)[(j * _px + i) * 4 + 2] > 128


func sur_route(x: float, z: float) -> bool:
	return _routes.has(Vector2i(floori(x / 4.0), floori(z / 4.0)))


# --- vie du nœud ---------------------------------------------------------------------------------------------------------

func preparer(m: Node) -> void:
	main = m
	skieur = m.skieur
	relief = m.relief
	domaine = m.domaine
	name = "TracesNeige"
	process_priority = 5
	complet = not (OS.has_feature("web") or PerfManager.allege or PerfManager.cran_courant >= 3 \
		or "--traces-legeres" in OS.get_cmdline_user_args())
	if not complet:
		_n = 4
		_px = 128
		_rayon = 180.0
		_blocs_max = 14
	Meteo._init_une_fois()
	var h: float = HeureJeu.heure()
	heures_ski = 2.4 + clampf(h - 9.0, 0.0, 8.0)


func memoire_octets() -> int:
	var o: int = _px * _px * 4
	return int(o * 1.34 * (_n * _n + 1)) + o * _tuiles.size() + _masque.size() + _blocs.size() * N_BLOC * U.size() * 60


func _process(delta: float) -> void:
	var t0: int = Time.get_ticks_usec()
	_process_corps(delta)
	cout_us = Time.get_ticks_usec() - t0
	if Prof.actif:
		Prof.ajouter("traces_neige", t0)


func _process_corps(delta: float) -> void:
	deceleration = 0.0
	# (le skieur peut être créé avant le domaine — collisions déjà prêtes à l'entrée : relu à chaque image)
	domaine = main.domaine
	if not actif or relief == null or not relief.pret or domaine == null or not domaine.pret or not skieur.actif:
		return
	_meteo(delta)
	_suivre_joueur(delta)
	_suivre_figurants()
	_cuisson()
	_poser_uniformes()
	_effacer_derriere(delta)


## Neige qui tombe, vent, heures de ski. Le temps est celui du jeu (accéléré ou réglé).
func _meteo(_delta: float) -> void:
	var u: float = HeureJeu.unix_utc()
	var dt: float = clampf(u - _unix, 0.0, 3600.0) if _unix >= 0.0 else 0.0
	_unix = u
	var cm_h: float = float(Meteo.cond.get("neige", 0.0)) if Meteo.actif else 0.0
	var neige: int = 1 if cm_h > 0.05 else 0
	if neige != _mode_neige:
		# (jour de neige choisi, ou déjà là au départ : il a neigé toute la nuit, tout est vierge)
		if neige == 1 and (Meteo.mode == "neige" or _mode_neige < 0):
			_tout_vierge()
		_mode_neige = neige
		fraiche = maxf(fraiche, FRAICHE_NEIGE) if neige == 1 else fraiche
	if neige == 1:
		var plus: float = dt * (cm_h / 360000.0 + TRANSPORT * pow(maxf(float(Meteo.cond.get("rafales", 0.0)) - 6.0, 0.0), 2.0))
		tombee += plus
		fraiche = minf(fraiche + dt * cm_h / 360000.0, 1.0)
		prof_decor = maxf(prof_decor - plus, 0.0)
		if prof_decor <= 0.0:
			heures_ski = 0.0
		return
	var h: float = HeureJeu.heure()
	if h >= 9.0 and h <= 17.0:
		heures_ski += dt / 3600.0
	# profondeur d'un couloir skié : ce que des skis y enfoncent, en deux passages (ESTIMÉ), plafonnée par la neige
	prof_decor = enfoncement_skis(fraiche, 2.0, 0.0)


func _tout_vierge() -> void:
	tombee += 2.0
	prof_decor = 0.0
	heures_ski = 0.0
	_t_meuble = 0.0
	for b in _blocs:
		b[0].queue_free()
	_blocs.clear()
	_pistes_joueur.clear()
	_effaces.clear()


## Part des descentes déjà faites depuis la dernière chute.
func taux() -> float:
	return 1.0 - exp(-heures_ski / 3.5)


# --- carte du décor --------------------------------------------------------------------------------------------------------

func _couche(t: Vector2i) -> int:
	return posmod(t.y, _n) * _n + posmod(t.x, _n)


func _cuisson() -> void:
	if not _routes_vues and main.decor != null and main.decor.routes_pretes and _tache < 0 and _job.is_empty() and _index_routes_fini():
		_routes_vues = true
		_routes = _boite_routes[0]
		_boite_routes = []
		_cache.clear()
		_rang += 1
	if _tache >= 0:
		if not WorkerThreadPool.is_task_completed(_tache):
			return
		WorkerThreadPool.wait_for_task_completion(_tache)
		_tache = -1
		_rendre()
	elif not _job.is_empty():
		var t0: int = Time.get_ticks_usec()
		var fini: bool = _cuire(_job, t0 + 300)
		cuisson_us += Time.get_ticks_usec() - t0
		if not fini:
			return
		_rendre()
	if prof_decor <= 0.0:
		return
	if _tex == null:
		_job = {"genre": "debut", "ligne": 0, "o": PackedByteArray(), "axes": domaine._axes, "lignes": _axes_remontees(), "k": 0}
		_lancer()
		return
	var tx: float = snappedf(taux(), 0.1)
	if absf(tx - _taux_cuit) > 0.05:
		a_jour = false
		_taux_cuit = tx
		_rang += 1
	var cam: Camera3D = get_viewport().get_camera_3d()
	if cam == null:
		return
	var c: Vector2 = Vector2(cam.global_position.x, cam.global_position.z) / TUILE
	var c0: Vector2i = Vector2i(roundi(c.x), roundi(c.y))
	var mieux: float = INF
	var choix: Vector2i = Vector2i.ZERO
	for dz in range(-_n / 2, _n / 2):
		for dx in range(-_n / 2, _n / 2):
			var t: Vector2i = c0 + Vector2i(dx, dz)
			var e: Dictionary = _tuiles.get(_couche(t), {})
			if not e.is_empty() and e["t"] == t and int(e["rang"]) == _rang:
				continue
			var d: float = (Vector2(t) + Vector2(0.5, 0.5)).distance_to(c) + (100.0 if not e.is_empty() and e["t"] == t else 0.0)
			if d < mieux:
				mieux = d
				choix = t
	a_jour = mieux == INF
	if a_jour:
		return
	var k: int = _couche(choix)
	var vieux: Dictionary = _tuiles.get(k, {})
	if vieux.is_empty() or vieux["t"] != choix:
		# (l'ancien carré, à plus de 300 m, s'efface tout de suite : ses traces ne sont pas celles d'ici)
		_tex.update_layer(_image_vide(), k)
		_tuiles[k] = {"t": choix, "rang": -1}
	_job = {"genre": "tuile", "t": choix, "rang": _rang, "taux": _taux_cuit, "h": relief._h, "dx": relief._dx, "dz": relief._dz,
		"effaces": _effaces.duplicate()}
	_lancer()


func _lancer() -> void:
	if OS.has_feature("threads") and complet:
		_tache = WorkerThreadPool.add_task(_cuire.bind(_job, 0), false, "traces de neige")


func _rendre() -> void:
	var j: Dictionary = _job
	_job = {}
	if j["genre"] == "debut":
		var ims: Array[Image] = []
		for i in range(_n * _n):
			ims.append(_image_vide())
		ims.append(j["img"])
		_tex = Texture2DArray.new()
		_tex.create_from_images(ims)
		_nb_mats = -1
		return
	var k: int = _couche(j["t"])
	if (_tuiles.get(k, {}) as Dictionary).get("t", null) != j["t"]:
		return
	_tuiles[k] = {"t": j["t"], "rang": j["rang"], "o": j["o"]}
	_tex.update_layer(j["img"], k)
	tuiles_cuites += 1


var _vide: Image = null


func _image_vide() -> Image:
	if _vide == null:
		_vide = Image.create(_px, _px, false, Image.FORMAT_RGBA8)
		_vide.fill(Color8(128, 128, 0, 0))
		_vide.generate_mipmaps()
	return _vide


func _axes_remontees() -> Array:
	var r: Array = []
	for D in RemonteesDonnees.LIGNES:
		r.append(RemonteesDomaine.axe_de(D))
	return r


## Cases des routes, rangées dans un fil quand il y en a : 0,4 s d'un bloc dans une grande vallée (28/12/2026). Vrai une
## fois le rangement fini ; la cuisson garde l'ancien jusque-là.
var _tache_routes: int = -1
var _boite_routes: Array = []


func _index_routes_fini() -> bool:
	if _boite_routes.is_empty():
		_boite_routes = [null]
		if OS.has_feature("threads"):
			_tache_routes = WorkerThreadPool.add_task(_indexer_routes.bind(main.decor.routes_lues, _boite_routes), false, "routes sous la neige")
		else:
			_indexer_routes(main.decor.routes_lues, _boite_routes)
	if _tache_routes >= 0:
		if not WorkerThreadPool.is_task_completed(_tache_routes):
			return false
		WorkerThreadPool.wait_for_task_completion(_tache_routes)
		_tache_routes = -1
	return true


static func _indexer_routes(lues: Array, boite: Array) -> void:
	var routes: Dictionary = {}
	for prep in lues:
		var pts: Variant = prep[0]
		var larg: float = float(prep[3])
		for i in range(pts.size() - 1):
			var a: Vector2 = Vector2(pts[i].x, pts[i].z) if pts[i] is Vector3 else pts[i]
			var b: Vector2 = Vector2(pts[i + 1].x, pts[i + 1].z) if pts[i + 1] is Vector3 else pts[i + 1]
			var nr: Vector2 = (b - a).normalized().orthogonal() * larg * 0.5
			for s in range(int(a.distance_to(b) / 3.0) + 1):
				var q: Vector2 = a.move_toward(b, 3.0 * s)
				for w in [-1.0, 0.0, 1.0]:
					routes[Vector2i(floori((q.x + nr.x * w) / 4.0), floori((q.y + nr.y * w) / 4.0))] = true
	boite[0] = routes


## Cuisson : sur un fil (fin_us = 0 : jusqu'au bout), ou par tranches. Vrai quand c'est fini.
func _cuire(j: Dictionary, fin_us: int) -> bool:
	return _cuire_debut(j, fin_us) if j["genre"] == "debut" else _cuire_tuile(j, fin_us)


## Fréquentation par cellule (remontées, pistes), et image des boules de neige du fond des couloirs.
func _cuire_debut(j: Dictionary, fin_us: int) -> bool:
	var axes: Array = j["lignes"] + j["axes"]
	var nl: int = (j["lignes"] as Array).size()
	while int(j["k"]) < axes.size():
		var pts: PackedVector2Array = axes[j["k"]]
		var plein: float = 1.0 if int(j["k"]) < nl else 0.75
		for i in range(pts.size() - 1):
			for s in range(int(pts[i].distance_to(pts[i + 1]) / 40.0) + 1):
				var c: Vector2 = pts[i].move_toward(pts[i + 1], 40.0 * s) / CELLULE
				for dz in range(-2, 3):
					for dx in range(-2, 3):
						var v: Vector2i = Vector2i(floori(c.x) + dx, floori(c.y) + dz)
						var p: float = plein * (1.0 if maxi(absi(dx), absi(dz)) < 2 else 0.45)
						if p > float(_pres.get(v, 0.0)):
							_pres[v] = p
		j["k"] += 1
		if fin_us > 0 and Time.get_ticks_usec() > fin_us:
			return false
	if not j.has("hh"):
		var b: FastNoiseLite = FastNoiseLite.new()
		b.seed = 7
		b.noise_type = FastNoiseLite.TYPE_CELLULAR
		b.cellular_return_type = FastNoiseLite.RETURN_DISTANCE
		b.fractal_type = FastNoiseLite.FRACTAL_FBM
		b.fractal_octaves = 3
		b.frequency = 14.0 / _px
		var im: Image = b.get_seamless_image(_px, _px, true)
		im.convert(Image.FORMAT_L8)
		j["hh"] = im.get_data()
		var o0: PackedByteArray = PackedByteArray()     # (« as » rend une copie)
		o0.resize(_px * _px * 4)
		j["o"] = o0
	var h: PackedByteArray = j["hh"]
	var o: PackedByteArray = j["o"]
	j["o"] = null
	var fini: bool = true
	while int(j["ligne"]) < _px:
		var y: int = j["ligne"]
		for x in range(_px):
			var v0: int = h[y * _px + x]
			var a: int = (y * _px + x) * 4
			o[a] = clampi(128 + (h[y * _px + (x + 1) % _px] - h[y * _px + (x + _px - 1) % _px]) * 3, 0, 255)
			o[a + 1] = clampi(128 + (h[(y + 1) % _px * _px + x] - h[(y + _px - 1) % _px * _px + x]) * 3, 0, 255)
			o[a + 2] = v0
			o[a + 3] = 255
		j["ligne"] = y + 1
		if fin_us > 0 and Time.get_ticks_usec() > fin_us:
			fini = false
			break
	j["o"] = o
	if not fini:
		return false
	var img: Image = Image.create_from_data(_px, _px, false, Image.FORMAT_RGBA8, o)
	img.generate_mipmaps()
	j["img"] = img
	return true


## Descentes parties d'une cellule : [rang 0..1, points, demi-largeurs, brassage, cadre].
func _descentes(v: Vector2i, j: Dictionary) -> Array:
	if _cache.has(v):
		return _cache[v]
	var r: Array = []
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = hash(v)
	var poids: float = float(_pres.get(v, 0.05))
	var nb: int = N_CELL if complet else 8
	var pas: float = 3.0 if complet else 6.0
	for k in range(nb):
		var rang: float = (k + rng.randf()) / nb
		var q: Vector2 = (Vector2(v) + Vector2(rng.randf(), rng.randf())) * CELLULE
		var etroit: bool = rng.randf() < 0.3
		var demi: float = rng.randf_range(0.30, 0.42) if etroit else rng.randf_range(0.6, 1.4)
		var onde: float = rng.randf_range(45.0, 110.0)
		var amp: float = rng.randf_range(0.15, 0.6)
		var ph: float = rng.randf() * TAU
		var longueur: float = rng.randf_range(0.45, 1.0) * PORTEE_TRACE
		var ecart: float = demi * rng.randf_range(1.3, 2.6) * (1.0 if rng.randf() < 0.5 else -1.0) if rng.randf() < 0.45 else 0.0
		if rang >= poids:
			continue
		var pts: PackedVector2Array = PackedVector2Array()
		var ds: PackedFloat32Array = PackedFloat32Array()
		var cap: Vector2 = Vector2.ZERO
		var s: float = 0.0
		while s < longueur:
			var g: Vector2 = _pente(q, j)
			var p: float = g.length()
			if p < 0.08 or p > 0.95 or _routes.has(Vector2i(floori(q.x / 4.0), floori(q.y / 4.0))):
				break
			var but: Vector2 = (-g / p).rotated(amp * sin(TAU * s / onde + ph))
			cap = but if cap == Vector2.ZERO else cap.lerp(but, 0.35).normalized()
			pts.append(q)
			# (les couloirs s'élargissent vers le bas ; ils naissent en pointe)
			ds.append((demi if etroit else demi * (0.85 + 0.45 * s / PORTEE_TRACE)) * minf(1.0, 0.35 + s / 14.0))
			q += cap * pas
			s += pas
		if pts.size() < 4:
			continue
		var cadre: Rect2 = Rect2(pts[0], Vector2.ZERO)
		for p2 in pts:
			cadre = cadre.expand(p2)
		r.append([rang / poids, pts, ds, 0.3 if etroit else rng.randf_range(0.6, 1.0), cadre.grow(3.0)])
		if ecart != 0.0:
			# (un second passage à côté du premier, qui le recouvre par endroits)
			var pt2: PackedVector2Array = PackedVector2Array()
			for i in range(pts.size()):
				var tg: Vector2 = (pts[mini(i + 1, pts.size() - 1)] - pts[maxi(i - 1, 0)]).normalized()
				pt2.append(pts[i] + tg.orthogonal() * ecart * (0.55 + 0.45 * sin(i * pas / 17.0 + ph)))
			r.append([minf(rang / poids + 0.15, 0.99), pt2, ds, 0.8, cadre.grow(3.0 + absf(ecart))])
	_cache[v] = r
	return r


## Pente (dh/dx, dh/dz) du relief à 25 ou 50 m, lissée : la même au sol et à toutes les machines, à la maille près.
func _pente(q: Vector2, j: Dictionary) -> Vector2:
	const E: float = 14.0
	return Vector2(_haut(q.x + E, q.y, j) - _haut(q.x - E, q.y, j), _haut(q.x, q.y + E, j) - _haut(q.x, q.y - E, j)) / (2.0 * E)


func _haut(x: float, z: float, j: Dictionary) -> float:
	var h: PackedFloat32Array = j["h"]
	var nx: int = ReliefDonnees.NX
	var fx: float = clampf((x - ReliefDonnees.X_OUEST) / float(j["dx"]), 0.0, nx - 1.001)
	var fz: float = clampf((z - ReliefDonnees.Z_NORD) / float(j["dz"]), 0.0, ReliefDonnees.NZ - 1.001)
	var i: int = int(fz)
	var c: int = int(fx)
	var k: int = i * nx + c
	return lerpf(lerpf(h[k], h[k + 1], fx - c), lerpf(h[k + nx], h[k + nx + 1], fx - c), fz - i)


func _cuire_tuile(j: Dictionary, fin_us: int) -> bool:
	var o0: Vector2 = Vector2(j["t"]) * TUILE
	var u: float = float(_px - 2 * _marge) / TUILE
	var cadre: Rect2 = Rect2(o0, Vector2(TUILE, TUILE)).grow(_marge / u)
	if not j.has("cel"):
		if _cache.size() > 3000:
			_cache.clear()
		var cel: Array = []
		var r: int = ceili(PORTEE_TRACE / CELLULE)
		var v0: Vector2i = Vector2i(roundi(o0.x / CELLULE), roundi(o0.y / CELLULE))
		for dz in range(-r, r + 2):
			for dx in range(-r, r + 2):
				cel.append(v0 + Vector2i(dx, dz))
		j["cel"] = cel
		j["tr"] = []
		j["n"] = 0
		j["s"] = 0
		var o1: PackedByteArray = PackedByteArray()
		o1.resize(_px * _px * 4)
		o1.fill(128)
		for a in range(_px * _px):
			o1[a * 4 + 2] = 0
			o1[a * 4 + 3] = 0
		j["o"] = o1
	while not (j["cel"] as Array).is_empty():
		for d in _descentes((j["cel"] as Array).pop_back(), j):
			if float(d[0]) < float(j["taux"]) and cadre.intersects(d[4]):
				j["tr"].append(d)
		if fin_us > 0 and Time.get_ticks_usec() > fin_us:
			return false
	var o: PackedByteArray = j["o"]
	j["o"] = null                          # (une seule référence : pas de copie à la première écriture)
	var fini: bool = true
	while fini and int(j["n"]) < (j["tr"] as Array).size():
		var d: Array = j["tr"][j["n"]]
		var pts: PackedVector2Array = d[1]
		var ds: PackedFloat32Array = d[2]
		var brasse: int = int(float(d[3]) * 255.0)
		while int(j["s"]) < pts.size() - 1:
			var s: int = j["s"]
			j["s"] = s + 1
			_segment(o, (pts[s] - o0) * u, (pts[s + 1] - o0) * u, ds[s], ds[s + 1], brasse, u)
			if fin_us > 0 and Time.get_ticks_usec() > fin_us:
				fini = false
				break
		if fini:
			j["n"] += 1
			j["s"] = 0
	if fini:
		for e in j["effaces"]:
			_gommer(o, (e as Vector2) - o0, u)
		var img: Image = Image.create_from_data(_px, _px, false, Image.FORMAT_RGBA8, o)
		img.generate_mipmaps()
		j["img"] = img
	j["o"] = o
	return fini


## Un tronçon de couloir : distance au bord (positive dedans), gardée si elle dépasse celle d'un autre couloir. a, b en texels.
func _segment(o: PackedByteArray, a: Vector2, b: Vector2, ra: float, rb: float, brasse: int, u: float) -> void:
	var m: float = (maxf(ra, rb) + HALO) * u
	var x0: int = maxi(ceili(minf(a.x, b.x) - m + _marge - 0.5), 0)
	var x1: int = mini(floori(maxf(a.x, b.x) + m + _marge - 0.5), _px - 1)
	var y0: int = maxi(ceili(minf(a.y, b.y) - m + _marge - 0.5), 0)
	var y1: int = mini(floori(maxf(a.y, b.y) + m + _marge - 0.5), _px - 1)
	var ab: Vector2 = b - a
	var l2: float = maxf(ab.length_squared(), 1e-6)
	for y in range(y0, y1 + 1):
		var i: int = (y * _px + x0) * 4
		for x in range(x0, x1 + 1):
			var q: Vector2 = Vector2(x - _marge + 0.5, y - _marge + 0.5) - a
			var t: float = clampf(q.dot(ab) / l2, 0.0, 1.0)
			q -= ab * t
			var r: float = q.length()
			var v: int = int((ra + (rb - ra) * t - r / u) * 63.75 + 127.5)
			if v > o[i + 2] and v > 63:
				o[i + 2] = mini(v, 255)
				var f: float = 127.0 / maxf(r, 0.5)
				o[i] = int(128.0 - q.x * f)
				o[i + 1] = int(128.0 - q.y * f)
				o[i + 3] = maxi(o[i + 3], brasse)
			i += 4


## Neige damée sur 2,3 m autour de e (m, dans le carré) : plus de couloir.
func _gommer(o: PackedByteArray, e: Vector2, u: float) -> bool:
	const R: float = 2.3
	var fait: bool = false
	for y in range(maxi(int((e.y - R) * u) + _marge, 0), mini(int((e.y + R) * u) + _marge, _px - 1) + 1):
		for x in range(maxi(int((e.x - R) * u) + _marge, 0), mini(int((e.x + R) * u) + _marge, _px - 1) + 1):
			var i: int = (y * _px + x) * 4
			if o[i + 2] > 0:
				o[i] = 128
				o[i + 1] = 128
				o[i + 2] = 0
				o[i + 3] = 0
				fait = true
	return fait


func _poser_uniformes() -> void:
	if _tex == null:
		return
	var etat: Vector4 = Vector4(snappedf(prof_decor, 0.002), _rayon, _n, snappedf(Meteo.couverture(), 0.02))
	var mats: Array = relief._mats_hiver
	if mats.size() == _nb_mats and etat.is_equal_approx(_etat_pose):
		return
	var neufs: bool = mats.size() != _nb_mats
	_nb_mats = mats.size()
	_etat_pose = etat
	for m in mats:
		if neufs:
			m.set_shader_parameter("tn_carte", _tex)
			m.set_shader_parameter("tn_tex", Vector4(_px - 2 * _marge, _px, _marge, 1.0 if complet else 0.0))
		m.set_shader_parameter("tn_etat", etat)


# --- la trace du skieur ------------------------------------------------------------------------------------------------------

func _suivre_joueur(_delta: float) -> void:
	var p: Vector3 = skieur.global_position
	var libre: bool = not skieur.embarque and not skieur.assis and skieur.support == null and not skieur.en_vol \
		and not skieur.a_terre() and not skieur.sur_echelle()
	enfonce = 0.0
	if not libre:
		_pistes_joueur.erase("joueur")
		return
	# (relevée tous les 40 cm, ou deux fois par seconde à l'arrêt)
	_t_meuble -= _delta
	if _t_meuble <= 0.0 or _p_meuble.distance_to(p) > 0.4:
		_t_meuble = 0.5
		_p_meuble = p
		_meuble = neige_meuble(p)
	var h: float = _meuble
	if h <= 0.01:
		_pistes_joueur.erase("joueur")
		return
	if not skieur.chausse:
		enfonce = enfoncement_pied(h)
		_avancer("joueur", p, Vector3.ZERO, 0.16, enfonce, 0.0, 0.0, true, 0.0)
		return
	var w: Vector3 = skieur.velocity
	var v: float = w.length()
	enfonce = enfoncement_skis(h, skieur.charge_g, v)
	if v > 0.2:
		deceleration = freinage(enfonce, h)
	var skis: Vector2 = Vector2(-sin(skieur._cap_ski), -cos(skieur._cap_ski))
	var travers: float = 0.0
	if v > 0.5:
		travers = absf(skis.angle_to(Vector2(w.x, w.z)))
		travers = minf(travers, PI - travers)
	# virage : accélération latérale = v × rotation des skis ; les rejets partent vers l'extérieur
	var e: Dictionary = _pistes_joueur.get("joueur", {})
	var cap0: float = float(e.get("cap", skieur._cap_ski))
	var tourne: float = clampf(angle_difference(cap0, skieur._cap_ski) / 0.10, -1.0, 1.0)
	var frein: float = clampf(-skieur.entree.y, 0.0, 1.0) * (0.45 if v > 0.5 else 0.0)
	_avancer("joueur", p, w, 0.24 + 0.5 * SKI_L * sin(maxf(travers, frein)), enfonce, maxf(travers, frein), tourne, false, skieur._cap_ski)


## Les figurants : SkieursPistes note leurs pieds tous les 3 m (« qn ») quand il les dessine ; seulement hors du damé.
func _suivre_figurants() -> void:
	if Engine.get_process_frames() % 6 != 0 or domaine.skieurs == null:
		return
	var pj: Vector3 = skieur.global_position
	var n: int = 0
	for ag in domaine.skieurs._agents:
		if n >= (FIGURANTS if complet else 2):
			break
		if not ag.has("qn") or ag["type"] == "tombe":
			continue
		var q: Vector2 = ag["qn"]
		if q.distance_to(Vector2(pj.x, pj.z)) > R_FIGURANTS:
			continue
		n += 1
		var cle: String = "f%d" % int(ag["id"])
		var e: Dictionary = _pistes_joueur.get(cle, {})
		if not e.is_empty() and (e["q"] as Vector2).distance_to(q) < 0.5:
			continue
		var p: Vector3 = Vector3(q.x, relief.hauteur_sol(q.x, q.y), q.y)
		var h: float = neige_meuble(p)
		if h <= 0.01:
			_pistes_joueur.erase(cle)
			continue
		_avancer(cle, p, Vector3.ZERO, 0.24, enfoncement_skis(h, 1.0, float(ag["v"])), 0.0, 0.0, false, 0.0)
		if _pistes_joueur.has(cle):
			_pistes_joueur[cle]["q"] = q


func _avancer(cle: String, p: Vector3, _w: Vector3, demi: float, z: float, travers: float, tourne: float, pied: bool, cap: float) -> void:
	var q: Vector2 = Vector2(p.x, p.z)
	var e: Dictionary = _pistes_joueur.get(cle, {})
	if e.is_empty() or bool(e["pied"]) != pied or (e["q"] as Vector2).distance_to(q) > 6.0:
		_pistes_joueur[cle] = {"q": q, "pied": pied, "cap": cap, "s": 0.0, "bloc": null, "file": []}
		return
	var d: Vector2 = q - (e["q"] as Vector2)
	if d.length() < (PAS if complet else 0.9):
		return
	var s: float = float(e["s"]) + d.length()
	e["q"] = q
	e["cap"] = cap
	e["s"] = s
	# (la section attend que les talons des skis soient passés)
	var file: Array = e["file"]
	file.append([q, d.normalized(), s, demi, z + tombee, clampf(travers / 0.5, 0.0, 1.0),
		maxf(tourne, 0.0) if not pied else 0.0, maxf(-tourne, 0.0) if not pied else 0.0, pied])
	while not file.is_empty() and s - float(file[0][2]) >= (0.0 if pied else RECUL):
		_section(cle, e, file.pop_front())


func _section(cle: String, e: Dictionary, x: Array) -> void:
	var q: Vector2 = x[0]
	var t: Vector2 = Vector2(-(x[1] as Vector2).y, (x[1] as Vector2).x)      # la droite du skieur
	var large: float = float(x[3]) + 0.5
	var pts: PackedVector3Array = PackedVector3Array()
	for u in U:
		var c: Vector2 = q + t * (float(u) * large)
		pts.append(Vector3(c.x, relief.hauteur_sol(c.x, c.y), c.y))
	var av: Vector3 = Vector3((x[1] as Vector2).x, 0.0, (x[1] as Vector2).y)
	var tg: Vector3 = (pts[4] - pts[0]).normalized()
	var n: Vector3 = relief.normale_sol(q.x, q.y, 1.5)
	tg = (tg - n * tg.dot(n)).normalized()
	var sec: Array = [pts, n, tg, x[2], x[3], x[4], Color(x[5], x[6], x[7], 1.0 if x[8] else 0.0), large, av]
	var b: Variant = e["bloc"]
	if b == null or (b[1] as Array).size() >= N_BLOC:
		var mi: MeshInstance3D = MeshInstance3D.new()
		mi.name = "Trace"
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.layers = 1 | Cabin.LAYER_VOIE
		mi.set_meta("sans_collision", true)
		mi.visibility_range_end = 260.0 if complet else 140.0
		add_child(mi)
		var nb: Array = [mi, [], cle]
		if b != null:
			nb[1].append((b[1] as Array).back())
		_blocs.append(nb)
		e["bloc"] = nb
		b = nb
		if _blocs.size() > _blocs_max:
			_blocs.pop_front()[0].queue_free()
	b[1].append(sec)
	_mailler(b)


func _mailler(b: Array) -> void:
	var secs: Array = b[1]
	if secs.size() < 2:
		return
	if not is_instance_valid(b[0]):
		return
	var o: Vector3 = secs[0][0][2]
	var v: PackedVector3Array = PackedVector3Array()
	var n: PackedVector3Array = PackedVector3Array()
	var tg: PackedFloat32Array = PackedFloat32Array()
	var uv: PackedVector2Array = PackedVector2Array()
	var uv2: PackedVector2Array = PackedVector2Array()
	var co: PackedColorArray = PackedColorArray()
	var ix: PackedInt32Array = PackedInt32Array()
	var nu: int = U.size()
	for i in range(secs.size()):
		var s: Array = secs[i]
		for k in range(nu):
			v.append(s[0][k] - o)
			n.append(s[1])
			tg.append_array([s[2].x, s[2].y, s[2].z, 1.0])
			uv.append(Vector2(float(U[k]) * float(s[7]), s[3]))
			uv2.append(Vector2(s[4], s[5]))
			co.append(s[6])
			if i > 0 and k > 0:
				var a: int = i * nu + k
				ix.append_array([a - nu - 1, a - nu, a - 1, a - 1, a - nu, a])
	var arr: Array = []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v
	arr[Mesh.ARRAY_NORMAL] = n
	arr[Mesh.ARRAY_TANGENT] = tg
	arr[Mesh.ARRAY_TEX_UV] = uv
	arr[Mesh.ARRAY_TEX_UV2] = uv2
	arr[Mesh.ARRAY_COLOR] = co
	arr[Mesh.ARRAY_INDEX] = ix
	var m: ArrayMesh = ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	m.surface_set_material(0, _materiau())
	b[0].mesh = m
	b[0].global_transform = Transform3D(Basis.IDENTITY, o)


func _materiau() -> ShaderMaterial:
	if _mat == null:
		_mat = ShaderMaterial.new()
		var sh: Shader = Shader.new()
		sh.code = RUBAN
		_mat.shader = sh
		_mat.render_priority = -1
		_mat.set_shader_parameter("gamma", relief._gamma())
		_mat.set_shader_parameter("bloc", Vector4(ReliefDonnees.X_OUEST, ReliefDonnees.Z_NORD, ReliefDonnees.X_EST, ReliefDonnees.Z_SUD))
	if not _pistes_ok and relief._tex_pistes != null:
		_pistes_ok = true
		_mat.set_shader_parameter("pistes", relief._tex_pistes)
		_mat.set_shader_parameter("avec_pistes", 1.0)
	return _mat


## Neige qui comble, dameuse qui refait la surface.
func _effacer_derriere(delta: float) -> void:
	if _mat != null:
		_mat.set_shader_parameter("tombee", tombee)
	_t_efface += delta
	if _t_efface < PAUSE_EFFACE:
		return
	_t_efface = 0.0
	if _mode_neige == 1:
		for k in range(_blocs.size() - 1, -1, -1):
			var haut: float = 0.0
			for s in _blocs[k][1]:
				haut = maxf(haut, s[5])
			if haut <= tombee and not (_blocs[k][1] as Array).is_empty():
				_blocs[k][0].queue_free()
				_blocs.remove_at(k)
	var dp: Node = main.dameuse_pilote
	if dp != null and not dp._bord_prec.is_empty():
		# (fraise baissée, en marche : DameusePilote._maj_trace)
		var a: Vector3 = dp._bord_prec[0]
		var b: Vector3 = dp._bord_prec[1]
		damer(Vector2(a.x + b.x, a.z + b.z) * 0.5)


## La dameuse passe en q (4,2 m de large) : plus de trace dessous, ni du décor ni des skieurs.
func damer(q: Vector2) -> void:
	var q0: Vector2 = _effaces.back() if not _effaces.is_empty() else q
	if q0 == q and not _effaces.is_empty():
		return
	if q0.distance_to(q) > 12.0:
		q0 = q
	var touches: Dictionary = {}
	for i in range(1, int(q0.distance_to(q)) + 2):
		var p: Vector2 = q0.move_toward(q, float(i))
		_effaces.append(p)
		for dz in [-2.3, 2.3]:
			for dx in [-2.3, 2.3]:
				touches[Vector2i(floori((p.x + dx) / TUILE), floori((p.y + dz) / TUILE))] = true
		for b in _blocs:
			var change: bool = false
			for s in b[1]:
				if Vector2(s[0][2].x, s[0][2].z).distance_to(p) < 2.3 and s[5] > 0.0:
					s[5] = 0.0
					change = true
			if change:
				_mailler(b)
	while _effaces.size() > EFFACES_MAX:
		_effaces.pop_front()
	var u: float = float(_px - 2 * _marge) / TUILE
	for t in touches:
		var e: Dictionary = _tuiles.get(_couche(t), {})
		if e.is_empty() or e["t"] != t or not e.has("o"):
			continue
		var o: PackedByteArray = e["o"]
		var fait: bool = false
		for p in _effaces.slice(-14):
			fait = _gommer(o, (p as Vector2) - Vector2(t) * TUILE, u) or fait
		if fait:
			e["o"] = o
			var img: Image = Image.create_from_data(_px, _px, false, Image.FORMAT_RGBA8, o)
			img.generate_mipmaps()
			_tex.update_layer(img, _couche(t))


func n_sections() -> int:
	var n: int = 0
	for b in _blocs:
		n += (b[1] as Array).size()
	return n


func _exit_tree() -> void:
	deceleration = 0.0
	if _tache >= 0:
		FilPrincipal.attendre(_tache)
		_tache = -1
	if _tache_routes >= 0:
		FilPrincipal.attendre(_tache_routes)
		_tache_routes = -1
