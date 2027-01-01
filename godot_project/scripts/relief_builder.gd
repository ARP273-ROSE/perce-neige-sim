class_name ReliefBuilder
extends Node3D
## Vue extérieure : le VRAI massif autour du funiculaire, et le tunnel vu
## « aux rayons X » à travers la montagne.
##
## Historique : 06/10/2026, un puits autour de la rame (« 3 m après le
## départ, la vue panoramique du haut, statique, en lévitation ») ; 07/10,
## un écorché (« au lieu d'un éclaté, diminue l'opacité du sol autour du
## tunnel pour le voir en entier ») ; puis un couloir de sol translucide —
## mais à travers on voyait le vide sous la surface (« la zone marron qui
## entoure le trajet, c'est moche, et on ne voit pas les sommets juste à
## côté et au-dessus »).
##
## Maintenant le relief est OPAQUE (on voit les sommets) et c'est le tunnel
## qui se dessine à travers lui :
##  - bloc détaillé : IGN RGE ALTI à 25 m + orthophoto IGN, 8,6 × 10,2 km, du
##    sommet de la Grande Motte au lac de Tignes (tools_relief3d.py) ;
##  - anneau lointain jusqu'à l'horizon : 44 × 44 km, maille 200 m, rotondité
##    de la Terre, orthophoto IGN, brume de distance
##    (tools_relief_lointain.py) ;
##  - le tunnel EN ENTIER : un trait ambre suit son axe de bout en bout, de
##    largeur constante à l'écran, en deux passes — plein là où il est à
##    découvert, à 45 % à travers la montagne ; interrompu à la place des
##    rames et effacé près de la caméra, où l'on voit le vrai tube ;
##  - vu de dessous (caméra sous la voie, sous la montagne), le relief est
##    assombri ;
##  - les lieux nommés.
## N'existe qu'en vue extérieure (main.gd). Aucune contrainte sur la caméra.

const CHUNK: int = 64                 # mailles par côté de tuile (frustum culling)
const GAMMA_WEB: float = 0.625        # rendu Compatibility : voir MachineRoomBuilder
const Y_SOCLE: float = 1550.0
const BRUME: Color = Color(0.50, 0.62, 0.78)   # linéaire (≈ 0,73 0,81 0,90 en sRGB)
## Sol du bloc détaillé (opaque ; dessous assombri). Deux usages :
## - les tuiles du bloc (piece = 0) : percées aux emplacements des pièces
##   fines des gares (`pieces`, rectangles x0, z0, x1, z1) ;
## - les pièces fines elles-mêmes (piece = 1) : percées là où se trouvent
##   les bâtiments (masque `trous`, posé sur leur rectangle `emprise`).
const SHADER_TERRAIN: String = """shader_type spatial;
render_mode unshaded, fog_disabled, cull_disabled;
uniform sampler2D ortho : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2D trous : filter_nearest, repeat_disable;
uniform float gamma = 1.0;
uniform vec3 brume = vec3(0.50, 0.62, 0.78);
uniform vec4 pieces[12];
uniform int n_pieces = 0;
uniform sampler2D masque_tkd : filter_nearest, repeat_disable;
uniform vec4 tkd_axe[32];            // traces damées des TKD (CouloirsTkd) : origine x, z, direction x, z
uniform vec4 tkd_dim[32];            // longueur, demi-largeur de la bande, rangées de l'atlas (v0, v1)
uniform int n_tkd = 0;
uniform float perce_pieces = 0.0;   // grille fine à 5 m : percée aussi sous les pièces des gares (pieces[], masque_gares)
uniform float perce_tkd = 0.0;      // grille fine à 5 m (ReliefFin, une « pièce ») : percée aussi sous les traces des TKD
uniform sampler2D masque_gares : filter_nearest, repeat_disable;
uniform vec4 bloc_masque = vec4(0.0, 0.0, 1.0, 1.0);
uniform float avec_masque = 0.0;
uniform float piece = 0.0;
uniform vec4 emprise = vec4(0.0, 0.0, 1.0, 1.0);
uniform vec4 volumes[48];           // volumes percés (ReliefBuilder.percer_volume) : 3 lignes affines par volume
uniform int n_volumes = 0;
varying vec3 pw;
uniform float hiver = 0.0;          // skieur : neige, relief ombré
uniform vec2 limite_neige = vec2(1750.0, 1950.0);    // altitudes entre lesquelles la neige s'installe (table RELIEF de la station)
uniform float leger = 0.0;          // crans ≥ 3 : sans grain ni détail de près
uniform sampler2D pistes : filter_linear, repeat_disable;
uniform float avec_pistes = 0.0;
uniform float talus_neige = 0.0;    // terrain modelé autour d'une gare (materiau_neige_edifice) : ses talus gardent la neige
global uniform vec3 pn_soleil;      // vers la lumière du décor : Soleil ou Lune (main._maj_jour)
global uniform vec3 pn_jour;
global uniform vec4 pn_meteo;      // brume du temps (Meteo) : x densité (1/m), yzw couleur        // teinte du jour, de l'aube, du crépuscule et de la nuit (CycleJour)
#define soleil pn_soleil
varying vec3 nw;
void vertex() {
	pw = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	nw = (MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz;
}
// Hiver (skieur jouable) : neige partout sauf sur la roche raide (> ~45°)
// et sous 1 800 m ; pistes damées (masque OSM) toujours enneigées ; relief
// ombré par le soleil fixe des gares (même loi que GareAmont).
float hache(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}
float bruit(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hache(i), hache(i + vec2(1.0, 0.0)), f.x),
		mix(hache(i + vec2(0.0, 1.0)), hache(i + vec2(1.0, 1.0)), f.x), f.y);
}
vec3 en_hiver(vec3 c, vec2 uv, vec3 cam) {
	vec3 n = normalize(nw);
	vec2 masques = avec_pistes > 0.5 ? texture(pistes, uv).ra : vec2(0.0, 1.0);      // piste damée ; 0 aux abords d'un bâtiment
	float dam = masques.r;
	float neige = smoothstep(0.62, 0.80, n.y) * smoothstep(limite_neige.x, limite_neige.y, pw.y);
	neige = max(neige, max(dam, 0.94 * (1.0 - masques.g)));
	neige = max(neige, talus_neige * smoothstep(0.20, 0.45, n.y));
	// ombrage marqué (la neige ne se lit que par ses ombres)
	float l = 0.36 + 0.74 * max(dot(n, normalize(soleil)), 0.0);
	// hors-piste : gris bleuté, avec le grain de la photo (bosses, rochers
	// affleurants) ; piste damée : blanc net
	float grain = dot(c, vec3(0.30, 0.59, 0.11));
	// roche à l'ombre sur la photo aérienne (faces nord : noir pur) : le jour diffus de la neige l'éclaire encore (ESTIMÉ)
	c += vec3(0.135, 0.125, 0.12) * (1.0 - smoothstep(0.0, 0.10, grain));
	vec3 poudre = vec3(0.74, 0.79, 0.88) * (0.74 + 0.36 * grain);
	vec3 blanc = mix(poudre, vec3(0.97, 0.98, 1.0), dam);
	// grain de la neige près de l'œil (sensation de vitesse), effacé au loin
	// (12 sinus par pixel : calculé seulement à moins de 350 m, et pas en mode léger)
	float pres = clamp(1.0 - distance(pw, cam) / 350.0, 0.0, 1.0) * (1.0 - leger);
	if (pres > 0.0) {
		vec2 q = mod(pw.xz, 1024.0);
		float g = 0.5 * bruit(q * 0.5) + 0.3 * bruit(q * 2.0) + 0.2 * bruit(q * 0.07);
		blanc *= 1.0 + (g - 0.5) * 0.16 * pres;
	}
	return mix(c, mix(c * 0.80, blanc, neige) * l, hiver);
}
global uniform int pn_lampes_n;
global uniform vec4 pn_lampe_p0;
global uniform vec4 pn_lampe_c0;
global uniform vec4 pn_lampe_d0;
global uniform vec4 pn_lampe_p1;
global uniform vec4 pn_lampe_c1;
global uniform vec4 pn_lampe_d1;
global uniform vec4 pn_lampe_p2;
global uniform vec4 pn_lampe_c2;
global uniform vec4 pn_lampe_d2;
global uniform vec4 pn_lampe_p3;
global uniform vec4 pn_lampe_c3;
global uniform vec4 pn_lampe_d3;
global uniform vec4 pn_lampe_p4;
global uniform vec4 pn_lampe_c4;
global uniform vec4 pn_lampe_d4;
global uniform vec4 pn_lampe_p5;
global uniform vec4 pn_lampe_c5;
global uniform vec4 pn_lampe_d5;
global uniform vec4 pn_lampe_p6;
global uniform vec4 pn_lampe_c6;
global uniform vec4 pn_lampe_d6;
global uniform vec4 pn_lampe_p7;
global uniform vec4 pn_lampe_c7;
global uniform vec4 pn_lampe_d7;
// lampes du décor (LampesDecor) : frontales, phares des dameuses, candélabres des gares, la nuit
vec3 une_lampe(vec3 p, vec3 n, vec4 lp, vec4 lc, vec4 ld) {
	vec3 v = lp.xyz - p;
	float d = length(v);
	if (lp.w <= 0.0 || d > lp.w) {
		return vec3(0.0);
	}
	vec3 l = v / max(d, 0.01);
	float att = 1.0 - d / lp.w;
	att *= att;
	float cone = lc.w > -1.5 ? smoothstep(lc.w, mix(lc.w, 1.0, 0.6), dot(-l, ld.xyz)) : 1.0;
	return lc.rgb * (att * cone * max(dot(n, l), 0.0));
}
vec3 lampes_decor(vec3 p, vec3 n) {
	vec3 s = vec3(0.0);
	if (pn_lampes_n > 0) {
		s += une_lampe(p, n, pn_lampe_p0, pn_lampe_c0, pn_lampe_d0);
		if (pn_lampes_n > 1) s += une_lampe(p, n, pn_lampe_p1, pn_lampe_c1, pn_lampe_d1);
		if (pn_lampes_n > 2) s += une_lampe(p, n, pn_lampe_p2, pn_lampe_c2, pn_lampe_d2);
		if (pn_lampes_n > 3) s += une_lampe(p, n, pn_lampe_p3, pn_lampe_c3, pn_lampe_d3);
		if (pn_lampes_n > 4) s += une_lampe(p, n, pn_lampe_p4, pn_lampe_c4, pn_lampe_d4);
		if (pn_lampes_n > 5) s += une_lampe(p, n, pn_lampe_p5, pn_lampe_c5, pn_lampe_d5);
		if (pn_lampes_n > 6) s += une_lampe(p, n, pn_lampe_p6, pn_lampe_c6, pn_lampe_d6);
		if (pn_lampes_n > 7) s += une_lampe(p, n, pn_lampe_p7, pn_lampe_c7, pn_lampe_d7);
	}
	return s;
}
bool dans_volume(vec4 a, vec4 b, vec4 c, vec4 p4) {
	return abs(dot(a, p4)) < 1.0 && abs(dot(b, p4)) < 1.0 && abs(dot(c, p4)) < 1.0;
}
void fragment() {
	// volumes percés, déroulés à indices constants (Safari, iPad : la boucle sur volumes[3 * i] laissait le terrain
	// dans la salle amont du Funival, retour d'essai PWA du 07/12/2026 ; boucles indexées sur tableau uniforme,
	// mal traduites vers Metal, bugs WebKit 232271 et 234926)
	vec4 p4 = vec4(pw, 1.0);
	if (n_volumes > 0 && dans_volume(volumes[0], volumes[1], volumes[2], p4)) discard;
	if (n_volumes > 1 && dans_volume(volumes[3], volumes[4], volumes[5], p4)) discard;
	if (n_volumes > 2 && dans_volume(volumes[6], volumes[7], volumes[8], p4)) discard;
	if (n_volumes > 3 && dans_volume(volumes[9], volumes[10], volumes[11], p4)) discard;
	if (n_volumes > 4 && dans_volume(volumes[12], volumes[13], volumes[14], p4)) discard;
	if (n_volumes > 5 && dans_volume(volumes[15], volumes[16], volumes[17], p4)) discard;
	if (n_volumes > 6 && dans_volume(volumes[18], volumes[19], volumes[20], p4)) discard;
	if (n_volumes > 7 && dans_volume(volumes[21], volumes[22], volumes[23], p4)) discard;
	if (n_volumes > 8 && dans_volume(volumes[24], volumes[25], volumes[26], p4)) discard;
	if (n_volumes > 9 && dans_volume(volumes[27], volumes[28], volumes[29], p4)) discard;
	if (n_volumes > 10 && dans_volume(volumes[30], volumes[31], volumes[32], p4)) discard;
	if (n_volumes > 11 && dans_volume(volumes[33], volumes[34], volumes[35], p4)) discard;
	if (n_volumes > 12 && dans_volume(volumes[36], volumes[37], volumes[38], p4)) discard;
	if (n_volumes > 13 && dans_volume(volumes[39], volumes[40], volumes[41], p4)) discard;
	if (n_volumes > 14 && dans_volume(volumes[42], volumes[43], volumes[44], p4)) discard;
	if (n_volumes > 15 && dans_volume(volumes[45], volumes[46], volumes[47], p4)) discard;
	if (piece < 0.5 || perce_pieces > 0.5) {
		for (int i = 0; i < n_pieces; i++) {
			vec4 r = pieces[i];
			if (pw.x > r.x && pw.x < r.z && pw.z > r.y && pw.z < r.w) {
				discard;
			}
		}
		if (avec_masque > 0.5 && texture(masque_gares, (pw.xz - bloc_masque.xy) / (bloc_masque.zw - bloc_masque.xy)).r > 0.5) {
			discard;
		}
	}
	// sous les traces damées des TKD (déblai) : le couloir prend la place — relief, anneaux, et la grille fine du PC
	// (retour d'essai PC du 29/11/2026 : « ces doubles sols sur les tracés des TKD, on est entre deux mondes » — la
	// grille à 5 m, dessinée comme une pièce, n'était pas percée : relief fin et trace damée l'un dans l'autre)
	if (piece < 0.5 || perce_tkd > 0.5) {
		for (int i = 0; i < n_tkd; i++) {
			vec2 o = pw.xz - tkd_axe[i].xy;
			float sa = dot(o, tkd_axe[i].zw);
			float ta = dot(o, vec2(-tkd_axe[i].w, tkd_axe[i].z));
			if (sa > 0.0 && sa < tkd_dim[i].x && abs(ta) < tkd_dim[i].y) {
				vec2 uvm = vec2(sa / tkd_dim[i].x, mix(tkd_dim[i].z, tkd_dim[i].w, ta / tkd_dim[i].y * 0.5 + 0.5));
				if (texture(masque_tkd, uvm).r > 0.5) {
					discard;
				}
			}
		}
	}
	if (piece > 0.5 && texture(trous, (pw.xz - emprise.xy) / (emprise.zw - emprise.xy)).r > 0.5) {
		discard;
	}
	vec3 c = texture(ortho, UV).rgb;
	if (hiver > 0.0) {
		c = en_hiver(c, UV, CAMERA_POSITION_WORLD);
	}
	// lampes du décor : ajoutées à la lumière du jour (pn_jour), qui multiplie ensuite le tout
	c *= 1.0 + lampes_decor(pw, normalize(nw)) / max(pn_jour, vec3(0.01));
	if (!FRONT_FACING) {
		c *= 0.45;                     // dessous du relief (caméra sous la surface)
	}
	float d = distance(pw, CAMERA_POSITION_WORLD);
	ALBEDO = pow(mix(c, pn_meteo.yzw, 1.0 - exp(-d * pn_meteo.x)) * pn_jour, vec3(gamma));
}
"""
## Flancs du bloc détaillé : prolongent sa bordure (couleur de l'orthophoto
## au bord) jusque sous l'anneau lointain.
const SHADER_FLANC: String = """shader_type spatial;
render_mode unshaded, fog_disabled, cull_disabled;
uniform sampler2D ortho : source_color, filter_linear_mipmap, repeat_disable;
uniform float gamma = 1.0;
uniform vec3 brume = vec3(0.50, 0.62, 0.78);
varying vec3 pw;
void vertex() {
	pw = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}
uniform vec4 bloc;                 // emprise du bloc détaillé
global uniform vec3 pn_jour;
global uniform vec4 pn_meteo;      // brume du temps (Meteo) : x densité (1/m), yzw couleur
void fragment() {
	// caméra dans le bloc (sous la montagne) : on les verrait de l'intérieur
	vec3 cam = CAMERA_POSITION_WORLD;
	if (cam.x > bloc.x && cam.x < bloc.z && cam.z > bloc.y && cam.z < bloc.w) {
		discard;
	}
	float d = distance(pw, cam);
	ALBEDO = pow(mix(texture(ortho, UV).rgb * 0.85, pn_meteo.yzw, 1.0 - exp(-d * pn_meteo.x)) * pn_jour,
		vec3(gamma));
}
"""
const SHADER_LOINTAIN: String = """shader_type spatial;
render_mode unshaded, fog_disabled, cull_disabled;
uniform sampler2D ortho : source_color, filter_linear_mipmap, repeat_disable;
uniform vec4 bloc;                 // emprise du bloc détaillé (trou de l'anneau)
uniform vec4 anneau = vec4(-1e9, -1e9, 1e9, 1e9);   // emprise de l'anneau lointain : fondu au bord
uniform float fondu_bord = 4000.0;  // m : largeur du fondu au bord du décor
uniform float gamma = 1.0;
uniform vec3 brume = vec3(0.50, 0.62, 0.78);
varying vec3 pw;
uniform float hiver = 0.0;          // skieur : neige, relief ombré
uniform vec2 limite_neige = vec2(1750.0, 1950.0);    // altitudes entre lesquelles la neige s'installe (table RELIEF de la station)
uniform float leger = 0.0;          // crans ≥ 3 : sans grain ni détail de près
uniform sampler2D pistes : filter_linear, repeat_disable;
uniform float avec_pistes = 0.0;
global uniform vec3 pn_soleil;      // vers la lumière du décor : Soleil ou Lune (main._maj_jour)
global uniform vec3 pn_jour;
global uniform vec4 pn_meteo;      // brume du temps (Meteo) : x densité (1/m), yzw couleur        // teinte du jour, de l'aube, du crépuscule et de la nuit (CycleJour)
#define soleil pn_soleil
varying vec3 nw;
void vertex() {
	pw = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	nw = (MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz;
}
// Hiver (skieur jouable) : neige partout sauf sur la roche raide (> ~45°)
// et sous 1 800 m ; pistes damées (masque OSM) toujours enneigées ; relief
// ombré par le soleil fixe des gares (même loi que GareAmont).
float hache(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}
float bruit(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hache(i), hache(i + vec2(1.0, 0.0)), f.x),
		mix(hache(i + vec2(0.0, 1.0)), hache(i + vec2(1.0, 1.0)), f.x), f.y);
}
vec3 en_hiver(vec3 c, vec2 uv, vec3 cam) {
	vec3 n = normalize(nw);
	float dam = avec_pistes > 0.5 ? texture(pistes, uv).r : 0.0;
	float neige = smoothstep(0.62, 0.80, n.y) * smoothstep(limite_neige.x, limite_neige.y, pw.y);
	neige = max(neige, dam);
	// ombrage marqué (la neige ne se lit que par ses ombres)
	float l = 0.36 + 0.74 * max(dot(n, normalize(soleil)), 0.0);
	// hors-piste : gris bleuté, avec le grain de la photo (bosses, rochers
	// affleurants) ; piste damée : blanc net
	float grain = dot(c, vec3(0.30, 0.59, 0.11));
	// roche à l'ombre sur la photo aérienne (faces nord : noir pur) : le jour diffus de la neige l'éclaire encore (ESTIMÉ)
	c += vec3(0.135, 0.125, 0.12) * (1.0 - smoothstep(0.0, 0.10, grain));
	vec3 poudre = vec3(0.74, 0.79, 0.88) * (0.74 + 0.36 * grain);
	vec3 blanc = mix(poudre, vec3(0.97, 0.98, 1.0), dam);
	// grain de la neige près de l'œil (sensation de vitesse), effacé au loin
	// (12 sinus par pixel : calculé seulement à moins de 350 m, et pas en mode léger)
	float pres = clamp(1.0 - distance(pw, cam) / 350.0, 0.0, 1.0) * (1.0 - leger);
	if (pres > 0.0) {
		vec2 q = mod(pw.xz, 1024.0);
		float g = 0.5 * bruit(q * 0.5) + 0.3 * bruit(q * 2.0) + 0.2 * bruit(q * 0.07);
		blanc *= 1.0 + (g - 0.5) * 0.16 * pres;
	}
	return mix(c, mix(c * 0.80, blanc, neige) * l, hiver);
}
void fragment() {
	if (pw.x > bloc.x && pw.x < bloc.z && pw.z > bloc.y && pw.z < bloc.w) {
		discard;
	}
	// bord du décor : l'anneau s'efface sur fondu_bord m (tramage, sans tri des transparences) ; contraste entier
	// partout ailleurs (consigne de l'utilisateur, 09/12/2026 : « laisse le contraste à fond, tu floutes à la limite
	// de la zone du décor »)
	float bord = min(min(pw.x - anneau.x, anneau.z - pw.x), min(pw.z - anneau.y, anneau.w - pw.z));
	float garde = clamp(bord / fondu_bord, 0.0, 1.0);
	if (garde < 1.0 && fract(52.9829189 * fract(dot(FRAGCOORD.xy, vec2(0.06711056, 0.00583715)))) > garde * garde) {
		discard;
	}
	vec3 c = texture(ortho, UV).rgb;
	if (hiver > 0.0) {
		c = en_hiver(c, UV, CAMERA_POSITION_WORLD);
	}
	if (!FRONT_FACING) {
		c *= 0.45;
	}
	float d = distance(pw, CAMERA_POSITION_WORLD);
	ALBEDO = pow(mix(c, pn_meteo.yzw, 1.0 - exp(-d * pn_meteo.x)) * pn_jour, vec3(gamma));
}
"""
## Trait du tunnel : ruban tourné vers la caméra le long de l'axe (sommets
## posés sur l'axe, NORMAL = tangente, UV.x = côté, UV.y = abscisse s),
## ≈ 3 px de large. Deux passes : %s = mode de rendu (la passe « rayons X »
## ignore la profondeur), %s = opacité. Interrompu à la place des deux
## rames (on y voit leur silhouette) et effacé à moins de 40-160 m de la
## caméra (on y voit le vrai tube).
const SHADER_TRAIT: String = """shader_type spatial;
render_mode unshaded, fog_disabled, cull_disabled, depth_draw_never, world_vertex_coords%s;
uniform vec4 couleur : source_color = vec4(1.0, 0.62, 0.15, 1.0);
uniform float px_rad = 0.0022;     // demi-largeur ≈ distance × px_rad
uniform float s_rame1 = -1000.0;
uniform float s_rame2 = -1000.0;
varying float fondu;
void vertex() {
	vec3 cam = CAMERA_POSITION_WORLD;
	float d = distance(VERTEX, cam);
	vec3 cote = normalize(cross(NORMAL, normalize(cam - VERTEX)));
	VERTEX += cote * UV.x * max(0.12, d * px_rad);
	fondu = smoothstep(40.0, 160.0, d)
		* smoothstep(18.0, 26.0, min(abs(UV.y - s_rame1), abs(UV.y - s_rame2)));
}
void fragment() {
	ALBEDO = couleur.rgb;
	ALPHA = %s * fondu;
}
"""

var tunnel: TunnelBuilder = null
var _h: PackedFloat32Array = PackedFloat32Array()
var fin: ReliefFin = null               # essai : zone à 4 m, voir ReliefFin
var _cran_depart: int = 0
var _dx: float = 1.0
var _dz: float = 1.0
## Prêt à être affiché (construction terminée).
var pret: bool = false

# --- Construction EN TÂCHE DE FOND (optimisation du 06/10/2026 : « un beau
# truc qui ne consomme pas énormément de ressources ») -------------------
# 1. préparation des données (décodage des altitudes, sommets et indices de
#    chaque tuile, bloc détaillé puis anneau lointain) : sur PC dans un fil
#    parallèle (WorkerThreadPool) ; dans la PWA, qui n'a pas de fils, par
#    tranches de 3 ms par image sur le fil principal ;
# 2. maillages (appels au moteur de rendu) : fil principal, quelques
#    tuiles par image.
# Aucun gel au démarrage ; le relief apparaît en vue extérieure dès qu'il
# est prêt (≈ 1 s).
# Résolution selon la machine (cran du PerfManager) : maille de 25 m et
# orthophotos 2048 px pour une bonne carte graphique ; maille de 50 m
# (4 fois moins de triangles) et orthophotos 1024 px sinon.
const BUDGET_US: int = 3000
## Budget par image de la préparation initiale (µs). Derrière un écran d'attente, on peut le monter : sans fil
## parallèle (navigateur) et à quelques images par seconde, 3 ms par image faisaient durer la préparation des minutes.
var budget_us: int = BUDGET_US
var _pas: int = 1                     # 1 = 25 m, 2 = 50 m
var _ortho_l: int = 2048
var _etape: int = 0                   # 0 décodage, 1 tuiles, 2 maillages, 3 fini
## Avancement de l'étape 0 (0 à 1), pour l'écran d'attente : écrit par le fil de préparation, lu par le fil principal.
## Avec le décor haute définition, cette étape fait l'essentiel du chargement (prepa_hd, prepa_pas sur PREPA_PAS_HD).
var avance_prepa: float = 0.0
var prepa_hd: bool = false
var prepa_pas: int = 0
const PREPA_PAS_HD: int = 5
var _k: int = 0                       # avancement dans l'étape
var _octets: PackedByteArray = PackedByteArray()
var _octets_loin: PackedByteArray = PackedByteArray()
var _hl: PackedFloat32Array = PackedFloat32Array()   # anneau lointain
var _tuiles: Array = []               # [i0, i1, j0, j1, lointain]
var _tableaux: Array = []             # tableaux de sommets prêts
var _tache: int = -1
var _mat_terrain: ShaderMaterial = null
var _mat_loin: ShaderMaterial = null
var _tex_ortho: ImageTexture = null
var _mat_trait: ShaderMaterial = null
# --- couronne grossière d'un anneau lointain à deux mailles (table RELIEF_COURONNE, relief_couronne.f32 et .jpg,
# déduits par la porte : cimes/porte.gd, _deux_mailles) : au-delà de l'anneau fin, jusqu'au bord du relevé lointain, à
# la maille du relevé. Même nuanceur que l'anneau ; le fondu de bord passe de l'anneau fin au bord de la couronne.
# Rien sans la table. Raccord : bords de l'anneau fin et du trou confondus (porte.gd, _raccorder_couronne), plus une
# jupe de JUPE_COURONNE m sous le bord du trou contre les fentes d'arrondi. Préparée dans son fil, posée avant « prêt ».
const JUPE_COURONNE: float = 40.0
var _couronne: Dictionary = {}        # table RELIEF_COURONNE retenue ({} : pas de couronne)
var _tache_couronne: int = -1
var _tableaux_couronne: Array = []
var _img_couronne: Image = null
var _mat_couronne: ShaderMaterial = null
var _t0_couronne: int = 0
## Durée de la préparation de la couronne, de build() à sa pose (ms) : lue par les bancs. −1 sans couronne.
var couronne_ms: int = -1
var _couronne_fil_ms: float = 0.0
## Anneau fin d'un anneau à deux mailles : ses hauteurs viennent en flottants (relief_lointain_hauteurs.f32, déduit
## par la porte à la place de l'image 16 bits) — ni image à décoder, ni arrondi au raccord avec la couronne ; ses
## sommets enfouis sous le relief détaillé, qu'aucun triangle ne prend, ne sont ni calculés ni envoyés
## (_tableaux_lointain_direct). Faux pour toute autre station : chemin d'origine, inchangé.
var _hl_direct: bool = false
## Où part le temps de la construction (ms, par étape, « total » de build() à « prêt ») : lu par les bancs
## (cimes/banc_lointain.gd). Étapes de la préparation comptées dans son fil ; sans fils (par tranches), elles
## comprennent l'attente entre deux images.
var temps_ms: Dictionary = {}
var _t_build: int = 0
var _t_etape: int = 0


func _temps(nom: String) -> void:
	var t: int = Time.get_ticks_usec()
	temps_ms[nom] = float(temps_ms.get(nom, 0.0)) + (t - _t_etape) / 1000.0
	_t_etape = t

# --- aménagements des gares : pièces de terrain fines -------------------------
## Posé par main.gd avant la fin de la construction : une entrée par gare,
## {"rect": Rect2 (x, z, largeur, profondeur), "trous": [PackedVector2Array]
## (bâtiments : terrain retiré), "plats": [[PackedVector2Array, y, fondu]]
## (place, escalier : terrain aplani à y, raccordé sur `fondu` m),
## "remblais": [[PackedVector2Array, y, fondu]] (devant une porte : terrain
## remonté à y, jamais abaissé),
## "rabots": [[PackedVector2Array, y, fondu]] (terrasse : terrain rasé
## au-dessous de y),
## "rampes": [[Vector3 bas, Vector3 haut, demi_largeur, fondu(, "chemin")]] (tapis couverts : terrain mis à la pente continue
## du bas au haut dans le couloir, raccordé sur `fondu` m),
## "couloirs": [[s0, s1, demi_largeur, couverture, fondu = 10 m]] (quais
## souterrains : terrain relevé à au moins `couverture` m au-dessus du
## plafond de la salle)}. Le relief IGN maillé à 25 m traversait les bâtiments et les
## quais (« le relief rentre dans le bâtiment et les quais », 07/10/2026).
var amenagements: Array = []
var amenagements_poses: bool = false    # les gares du funiculaire y sont
## Callables appelés au fil principal juste avant les pièces fines, quand
## hauteur() répond : chacun rend un aménagement (ou {}).
var amenageurs: Array = []
var gares_plain_pied: int = 0
var pieces_groupees: int = 0
var _trait: Node3D = null
var _trait_on: bool = true
const PAS_PIECE: float = 2.0
var _rects_pieces: Array = []
var _pieces: Array = []               # [rect, nx, nz, hauteurs, masque] (bancs)


func build(t: TunnelBuilder, cran: int = 0) -> void:
	tunnel = t
	for k in range(DonneesStation.table("PALIERS").size()):
		amenageurs.append(_amenagement_palier.bind(k))
	amenageurs.append(_amenagements_gares_plain_pied)
	amenageurs.append(_amenagements_arrets_trains)
	_cran_depart = cran
	_pas = 1 if cran <= 2 else 2
	# 21 km d'emprise depuis le 09/10/2026 (Tignes – Val d'Isère) : 4096 px =
	# 5,1 m/px sur une bonne machine ; 2048 px (10 m/px) sinon et sur le web
	_ortho_l = 4096 if cran <= 2 else 2048
	# (photo au mètre du pack : celle-ci ne sert plus qu'au loin, à plus de 16 m par texel)
	if ReliefFin.voulu(cran) and ReliefFin.niveau_hd() > 0 and FileAccess.file_exists(ReliefFin.dossier_pack().path_join("ortho.pnhd")):
		_ortho_l = 2048
	_t_build = Time.get_ticks_usec()
	_t_etape = _t_build
	_octets = _octets_png("res://textures/relief_hauteurs.png")
	_temps("image_hauteurs")
	if not DonneesStation.table("RELIEF_COURONNE").is_empty():
		var hl: PackedFloat32Array = DonneesStation.octets("relief_lointain_hauteurs.f32", "").to_float32_array()
		if hl.size() == ReliefLointainDonnees.N * ReliefLointainDonnees.N:
			_hl = hl
			_hl_direct = true
	if not _hl_direct:
		_octets_loin = _octets_png("res://textures/relief_lointain_hauteurs.png")
	_temps("image_hauteurs_lointain")
	_h.resize(ReliefDonnees.NX * ReliefDonnees.NZ)
	if not _hl_direct:
		_hl.resize(ReliefLointainDonnees.N * ReliefLointainDonnees.N)
	_dx = (ReliefDonnees.X_EST - ReliefDonnees.X_OUEST) / float(ReliefDonnees.NX - 1)
	_dz = (ReliefDonnees.Z_SUD - ReliefDonnees.Z_NORD) / float(ReliefDonnees.NZ - 1)
	var i0: int = 0
	while i0 < ReliefDonnees.NZ - 1:
		var j0: int = 0
		while j0 < ReliefDonnees.NX - 1:
			_tuiles.append([i0, mini(i0 + CHUNK * _pas, ReliefDonnees.NZ - 1),
				j0, mini(j0 + CHUNK * _pas, ReliefDonnees.NX - 1), false])
			j0 = mini(j0 + CHUNK * _pas, ReliefDonnees.NX - 1)
		i0 = mini(i0 + CHUNK * _pas, ReliefDonnees.NZ - 1)
	# anneau lointain : 4 × 4 tuiles
	var nl: int = ReliefLointainDonnees.N
	var cl: int = int(ceil((nl - 1) / 4.0))
	for a in range(4):
		for b in range(4):
			_tuiles.append([a * cl, mini((a + 1) * cl, nl - 1), b * cl, mini((b + 1) * cl, nl - 1), true])
	_tableaux.resize(_tuiles.size())
	visible = false
	_couronne_lancer()
	_temps("tuiles_listees")
	if OS.has_feature("threads"):
		_tache = WorkerThreadPool.add_task(_preparer_tout, false, "relief")
	print("[Relief] maille %d m, orthophoto %d px, %d tuiles, préparation %s" % [
		25 * _pas, _ortho_l, _tuiles.size(),
		"en parallèle" if _tache >= 0 else "par tranches"])


func _octets_png(chemin: String) -> PackedByteArray:
	var img: Image = DonneesStation.image(chemin.get_file(), chemin)
	if img == null:
		return PackedByteArray()
	if img.is_compressed():
		img.decompress()
	img.convert(Image.FORMAT_RGB8)
	return img.get_data()


## Quitter pendant le chargement : le fil de préparation finit avant que le nœud disparaisse.
## (Il crée des textures : ces appels attendent le fil principal, qu'une attente simple figerait
## pour toujours. D'où la boucle, qui les laisse passer.)
func _exit_tree() -> void:
	amenagements_poses = true
	if _piece_en_cours:
		_pieces_abandon = true
		if get_tree().process_frame.is_connected(_emettre_image_piece):
			get_tree().process_frame.disconnect(_emettre_image_piece)
		_image_piece.emit()
	# (les pièces 0 à _k_fin − 1 ont déjà été attendues : leur tâche n'existe plus, l'attendre encore ne finirait jamais)
	for k in range(_k_fin, _pieces_taches.size()):
		FilPrincipal.attendre(_pieces_taches[k])
	_pieces_taches.clear()
	if _fin_flux != null:
		_fin_flux.flux_abandon = true
	if _tache >= 0:
		while not WorkerThreadPool.is_task_completed(_tache):
			RenderingServer.force_sync()
			OS.delay_msec(1)
		FilPrincipal.attendre(_tache)
		_tache = -1
	if _fin_flux != null and not _fin_flux.is_inside_tree():
		_fin_flux.rendre_textures()
	if _tache_bandes >= 0:
		FilPrincipal.attendre(_tache_bandes)
		_tache_bandes = -1
	if _tache_couronne >= 0:
		FilPrincipal.attendre(_tache_couronne)
		_tache_couronne = -1


func _process(delta: float) -> void:
	if Prof.actif:
		var t0_prof: int = Time.get_ticks_usec()
		_process_corps(delta)
		Prof.ajouter("relief_builder", t0_prof)
	else:
		_process_corps(delta)


func _process_corps(_delta: float) -> void:
	if _etape >= 3:
		if _f_active:
			_fenetre_pas(_delta)
		else:
			set_process(false)
		return
	if _tache >= 0:
		if not WorkerThreadPool.is_task_completed(_tache):
			# (décor haute définition : les couches de normales et de photo partent vers la carte à mesure)
			if _fin_flux != null:
				_fin_flux.pomper(Time.get_ticks_usec() + budget_us)
			return
		WorkerThreadPool.wait_for_task_completion(_tache)
		_tache = -1
	elif _etape < 2:
		_preparer(Time.get_ticks_usec() + budget_us)
		return
	_creer_maillages(Time.get_ticks_usec() + budget_us)


## Fil parallèle : toute la préparation d'un coup.
func _preparer_tout() -> void:
	while _etape < 2:
		_preparer(1 << 62)


## Avance la préparation jusqu'à l'échéance `fin_us` (ou la fin).
func _preparer(fin_us: int) -> void:
	var nx: int = ReliefDonnees.NX
	var nz: int = ReliefDonnees.NZ
	while _etape < 2:
		if _etape == 0:
			# décodage, une ligne de la grille à la fois : bloc détaillé,
			# puis anneau lointain
			if _k < nz:
				var base: int = _k * nx
				# (lues une fois par ligne de grille : ce sont des variables depuis que l'emprise vient de la station,
				# et 580 000 lectures de plus ralentissaient assez le décodage pour déplacer la suite — voir l'audit)
				var h_base: float = ReliefDonnees.H_BASE
				var h_echelle: float = ReliefDonnees.H_ECHELLE
				for j in range(nx):
					var o: int = 3 * (base + j)
					_h[base + j] = h_base + float(int(_octets[o]) * 256 + int(_octets[o + 1])) * h_echelle
			elif _hl_direct:
				_raccorder_anneau_direct()
				_k = nz + ReliefLointainDonnees.N - 1
			else:
				_decoder_ligne_lointaine(_k - nz)
			_k += 1
			if _k == nz:
				_temps("decodage")
				avance_prepa = 0.04
			if _k >= nz + ReliefLointainDonnees.N:
				_temps("decodage_lointain")
				var seules: bool = ReliefFin.normales_voulues(_cran_depart)
				var h0: PackedFloat32Array = _h.duplicate() if ReliefFin.voulu(_cran_depart) or seules else PackedFloat32Array()
				# (les gares du funiculaire s'annoncent au fil principal après le départ de ce fil : sans les attendre,
				# le déblai des gares voisines — sauté à moins de 30 m d'elles, _creuser_gare — était fait ou non
				# selon la vitesse de la machine, 2,3 m d'écart à l'arrivée de la Vanoise ; audit du 05/12/2026)
				if OS.get_thread_caller_id() != OS.get_main_thread_id():
					var attente: int = Time.get_ticks_msec() + 20000
					while not amenagements_poses and Time.get_ticks_msec() < attente:
						OS.delay_msec(2)
				_creuser_gares()
				if seules:
					var rn: ReliefFin = ReliefFin.new()
					rn.preparer_normales(self, h0)
					if rn.pret:
						_normales_seules = rn
				elif not h0.is_empty():
					var rf: ReliefFin = ReliefFin.new()
					_fin_flux = rf
					rf.preparer(self, h0)
					if rf.pret:
						fin = rf
				_etape = 1
				_k = 0
				_octets = PackedByteArray()
				_octets_loin = PackedByteArray()
				_temps("gares_et_relief_fin")
		else:
			var t: Array = _tuiles[_k]
			_tableaux[_k] = (_tableaux_lointain_direct(t) if _hl_direct else _tableaux_lointain(t)) if t[4] else _tableaux_tuile(t)
			_temps("tuiles_lointaines" if t[4] else "tuiles")
			_k += 1
			if _k >= _tuiles.size():
				# images de l'orthophoto préparées ici (fil de travail quand il
				# y en a un) : au fil principal, l'envoi seul
				_img_ortho = _image_ortho("res://textures/relief_ortho.jpg")
				_temps("photo")
				_img_loin = _image_ortho("res://textures/relief_lointain.jpg")
				_temps("photo_lointaine")
				_etape = 2
				_k = 0
		if Time.get_ticks_usec() > fin_us:
			return


## Ligne i de l'anneau lointain ; dans le bloc détaillé et sur une maille
## autour, ses sommets prennent l'altitude du bloc (raccord sans marche).
func _decoder_ligne_lointaine(i: int) -> void:
	var n: int = ReliefLointainDonnees.N
	var pas: float = ReliefLointainDonnees.PAS
	var z: float = ReliefLointainDonnees.Z_NORD + i * pas
	var x_ouest: float = ReliefLointainDonnees.X_OUEST
	var h_echelle: float = ReliefLointainDonnees.H_ECHELLE
	for j in range(n):
		var o: int = 3 * (i * n + j)
		var x: float = x_ouest + j * pas
		var hh: float = float(int(_octets_loin[o]) * 256 + int(_octets_loin[o + 1])) * h_echelle
		if x > ReliefDonnees.X_OUEST - pas and x < ReliefDonnees.X_EST + pas \
				and z > ReliefDonnees.Z_NORD - pas and z < ReliefDonnees.Z_SUD + pas:
			hh = _hauteur_bloc(x, z)
		_hl[i * n + j] = hh


## Anneau en flottants (_hl_direct) : hauteurs déjà dans _hl ; les non finies mises à 0, et seuls les nœuds à deux
## mailles au plus du bord du bloc détaillé (dedans, et une maille dehors) prennent l'altitude du bloc, comme
## _decoder_ligne_lointaine — plus au cœur, aucun triangle : la valeur déduite par la porte (le même relief) reste.
func _raccorder_anneau_direct() -> void:
	var n: int = ReliefLointainDonnees.N
	var pas: float = ReliefLointainDonnees.PAS
	var xo: float = ReliefLointainDonnees.X_OUEST
	var zn: float = ReliefLointainDonnees.Z_NORD
	for q in range(n * n):
		if not is_finite(_hl[q]):
			_hl[q] = 0.0
	# (nœuds strictement à moins d'une maille hors du bloc, comme la condition d'origine)
	var j_a: int = maxi(int(floor((ReliefDonnees.X_OUEST - pas - xo) / pas)) + 1, 0)
	var j_b: int = mini(int(ceil((ReliefDonnees.X_EST + pas - xo) / pas)) - 1, n - 1)
	var i_a: int = maxi(int(floor((ReliefDonnees.Z_NORD - pas - zn) / pas)) + 1, 0)
	var i_b: int = mini(int(ceil((ReliefDonnees.Z_SUD + pas - zn) / pas)) - 1, n - 1)
	# (au cœur d'une rangée : de la bande ouest on saute à la bande est)
	var j_c: int = int(ceil((ReliefDonnees.X_OUEST + 2.0 * pas - xo) / pas))
	var j_d: int = int(floor((ReliefDonnees.X_EST - 2.0 * pas - xo) / pas))
	for i in range(i_a, i_b + 1):
		var z: float = zn + i * pas
		var au_coeur: bool = z > ReliefDonnees.Z_NORD + 2.0 * pas and z < ReliefDonnees.Z_SUD - 2.0 * pas and j_d > j_c
		var j: int = j_a
		while j <= j_b:
			if au_coeur and j > j_c and j < j_d:
				j = j_d
			var x: float = xo + j * pas
			if x > ReliefDonnees.X_OUEST - pas and x < ReliefDonnees.X_EST + pas \
					and z > ReliefDonnees.Z_NORD - pas and z < ReliefDonnees.Z_SUD + pas:
				_hl[i * n + j] = _hauteur_bloc(x, z)
			j += 1


func _tableaux_tuile(t: Array) -> Array:
	var st: Dictionary = _tuile_debut(t)
	_tuile_pas(st, 1 << 62)
	return _tuile_fin(st)


## Tuile du bloc détaillé en étapes reprenables (fenêtre fine de la PWA : par tranches de BUDGET_US) :
## _tuile_debut, puis _tuile_pas jusqu'à vrai, puis _tuile_fin.
func _tuile_debut(t: Array) -> Dictionary:
	var lignes: Array = []
	var cols: Array = []
	var i: int = t[0]
	while true:
		lignes.append(i)
		if i >= t[1]:
			break
		i = mini(i + _pas, t[1])
	var j: int = t[2]
	while true:
		cols.append(j)
		if j >= t[3]:
			break
		j = mini(j + _pas, t[3])
	return {"lignes": lignes, "cols": cols, "verts": PackedVector3Array(), "uvs": PackedVector2Array(),
		"normales": PackedVector3Array(), "idx": PackedInt32Array(), "extra": {}, "ph": 0, "r": 0}


func _tuile_pas(st: Dictionary, fin_us: int) -> bool:
	var nx: int = ReliefDonnees.NX
	var nz: int = ReliefDonnees.NZ
	var lignes: Array = st["lignes"]
	var cols: Array = st["cols"]
	var w: int = cols.size()
	var verts: PackedVector3Array = st["verts"]
	var uvs: PackedVector2Array = st["uvs"]
	var normales: PackedVector3Array = st["normales"]
	var idx: PackedInt32Array = st["idx"]
	var extra: Dictionary = st["extra"]          # nœud intermédiaire (mailles redécoupées) → sommet
	# (sorties de l'état le temps du pas : sinon chaque ajout recopiait le tableau partagé)
	st["verts"] = null
	st["uvs"] = null
	st["normales"] = null
	st["idx"] = null
	var fini: bool = false
	while true:
		if st["ph"] == 0:
			# sommets de la grille de la tuile, une ligne à la fois
			var ii: int = lignes[st["r"]]
			for jj in cols:
				verts.append(Vector3(ReliefDonnees.X_OUEST + jj * _dx, _h[ii * nx + jj],
					ReliefDonnees.Z_NORD + ii * _dz))
				uvs.append(Vector2(float(jj) / (nx - 1), float(ii) / (nz - 1)))
				normales.append(_normale_grille(_h, nx, nz, ii, jj, _dx, _dz))
			st["r"] += 1
			if st["r"] >= lignes.size():
				st["ph"] = 1
				st["r"] = 0
		else:
			if st["r"] >= lignes.size() - 1:
				fini = true
				break
			var a_i: int = st["r"]
			for a_j in range(w - 1):
				var a: int = a_i * w + a_j
				var ia: int = lignes[a_i]
				var ja: int = cols[a_j]
				if _pas > 1 and lignes[a_i + 1] - ia == _pas and cols[a_j + 1] - ja == _pas \
						and raffine_maille(ia / _pas, ja / _pas):
					# maille redécoupée : quatre carrés de 25 m, même découpe
					var ids: Array = []
					for di in range(_pas + 1):
						for dj in range(_pas + 1):
							if di % _pas == 0 and dj % _pas == 0:
								ids.append(a + (di / _pas) * w + dj / _pas)
								continue
							var kk: int = (ia + di) * nx + ja + dj
							if not extra.has(kk):
								extra[kk] = verts.size()
								verts.append(Vector3(ReliefDonnees.X_OUEST + (ja + dj) * _dx, _h[kk], ReliefDonnees.Z_NORD + (ia + di) * _dz))
								uvs.append(Vector2(float(ja + dj) / (nx - 1), float(ia + di) / (nz - 1)))
								normales.append(_normale_grille(_h, nx, nz, ia + di, ja + dj, _dx, _dz))
							ids.append(extra[kk])
					var m: int = _pas + 1
					for si in range(_pas):
						for sj in range(_pas):
							var q0: int = ids[si * m + sj]
							var q1: int = ids[si * m + sj + 1]
							var q2: int = ids[(si + 1) * m + sj]
							var q3: int = ids[(si + 1) * m + sj + 1]
							idx.append_array(PackedInt32Array([q0, q1, q2, q1, q3, q2]))
					continue
				idx.append_array(PackedInt32Array([a, a + 1, a + w, a + 1, a + w + 1, a + w]))
			st["r"] += 1
		if Time.get_ticks_usec() > fin_us:
			break
	st["verts"] = verts
	st["uvs"] = uvs
	st["normales"] = normales
	st["idx"] = idx
	return fini


func _tuile_fin(st: Dictionary) -> Array:
	var arr: Array = []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = st["verts"]
	arr[Mesh.ARRAY_NORMAL] = st["normales"]
	arr[Mesh.ARRAY_TEX_UV] = st["uvs"]
	arr[Mesh.ARRAY_INDEX] = st["idx"]
	return arr


## Normale (lissée) d'un nœud de grille d'altitudes, par différences
## centrées : ombrage du relief en hiver (skieur).
static func _normale_grille(h: PackedFloat32Array, nx: int, nz: int, i: int, j: int,
		dx: float, dz: float) -> Vector3:
	var j0: int = maxi(j - 1, 0)
	var j1: int = mini(j + 1, nx - 1)
	var i0: int = maxi(i - 1, 0)
	var i1: int = mini(i + 1, nz - 1)
	var gx: float = (h[i * nx + j1] - h[i * nx + j0]) / (dx * (j1 - j0))
	var gz: float = (h[i1 * nx + j] - h[i0 * nx + j]) / (dz * (i1 - i0))
	return Vector3(-gx, 1.0, -gz).normalized()


## Tuile de l'anneau lointain : les carrés entièrement dans le bloc détaillé
## sont sautés (le nuanceur découpe exactement le bord).
func _tableaux_lointain(t: Array) -> Array:
	var n: int = ReliefLointainDonnees.N
	var pas: float = ReliefLointainDonnees.PAS
	var verts: PackedVector3Array = PackedVector3Array()
	var uvs: PackedVector2Array = PackedVector2Array()
	var idx: PackedInt32Array = PackedInt32Array()
	var w: int = t[3] - t[2] + 1
	var normales: PackedVector3Array = PackedVector3Array()
	for ii in range(t[0], t[1] + 1):
		for jj in range(t[2], t[3] + 1):
			verts.append(Vector3(ReliefLointainDonnees.X_OUEST + jj * pas, _hl[ii * n + jj],
				ReliefLointainDonnees.Z_NORD + ii * pas))
			uvs.append(Vector2(float(jj) / (n - 1), float(ii) / (n - 1)))
			normales.append(_normale_grille(_hl, n, n, ii, jj, pas, pas))
	for a_i in range(t[1] - t[0]):
		for a_j in range(w - 1):
			var x0: float = ReliefLointainDonnees.X_OUEST + (t[2] + a_j) * pas
			var z0: float = ReliefLointainDonnees.Z_NORD + (t[0] + a_i) * pas
			if x0 >= ReliefDonnees.X_OUEST and x0 + pas <= ReliefDonnees.X_EST \
					and z0 >= ReliefDonnees.Z_NORD and z0 + pas <= ReliefDonnees.Z_SUD:
				continue
			var a: int = a_i * w + a_j
			idx.append_array(PackedInt32Array([a, a + 1, a + w, a + 1, a + w + 1, a + w]))
	var arr: Array = []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = verts
	arr[Mesh.ARRAY_NORMAL] = normales
	arr[Mesh.ARRAY_TEX_UV] = uvs
	arr[Mesh.ARRAY_INDEX] = idx
	return arr


## _tableaux_lointain pour l'anneau en flottants (_hl_direct) : mêmes triangles, mais les sommets enfouis sous le
## bloc détaillé (toutes leurs mailles sautées) ne sont pas faits — 40 % des sommets de l'anneau fin de Chamonix —,
## tableaux remplis en place et normale calculée sur place (même formule que _normale_grille).
func _tableaux_lointain_direct(t: Array) -> Array:
	var n: int = ReliefLointainDonnees.N
	var pas: float = ReliefLointainDonnees.PAS
	var xo: float = ReliefLointainDonnees.X_OUEST
	var zn: float = ReliefLointainDonnees.Z_NORD
	var w: int = t[3] - t[2] + 1
	var ht: int = t[1] - t[0] + 1
	var verts: PackedVector3Array = PackedVector3Array()
	var uvs: PackedVector2Array = PackedVector2Array()
	var normales: PackedVector3Array = PackedVector3Array()
	var idx: PackedInt32Array = PackedInt32Array()
	var carte: PackedInt32Array = PackedInt32Array()     # nœud de la tuile → sommet (−1 : enfoui)
	verts.resize(w * ht)
	uvs.resize(w * ht)
	normales.resize(w * ht)
	carte.resize(w * ht)
	idx.resize((w - 1) * (ht - 1) * 6)
	# enfoui : les quatre mailles autour du nœud sont entièrement dans le bloc détaillé
	var x_a: float = ReliefDonnees.X_OUEST + pas
	var x_b: float = ReliefDonnees.X_EST - pas
	var z_a: float = ReliefDonnees.Z_NORD + pas
	var z_b: float = ReliefDonnees.Z_SUD - pas
	var inv: float = 1.0 / (n - 1)
	var m: int = 0
	var c: int = 0
	for ii in range(t[0], t[1] + 1):
		var z: float = zn + ii * pas
		var dans_z: bool = z >= z_a and z <= z_b
		var i0: int = maxi(ii - 1, 0)
		var i1: int = mini(ii + 1, n - 1)
		var dz: float = pas * (i1 - i0)
		var v: float = float(ii) * inv
		var base: int = ii * n
		for jj in range(t[2], t[3] + 1):
			var x: float = xo + jj * pas
			if dans_z and x >= x_a and x <= x_b:
				carte[c] = -1
				c += 1
				continue
			var j0: int = maxi(jj - 1, 0)
			var j1: int = mini(jj + 1, n - 1)
			carte[c] = m
			c += 1
			verts[m] = Vector3(x, _hl[base + jj], z)
			uvs[m] = Vector2(float(jj) * inv, v)
			normales[m] = Vector3(-(_hl[base + j1] - _hl[base + j0]) / (pas * (j1 - j0)), 1.0,
				-(_hl[i1 * n + jj] - _hl[i0 * n + jj]) / dz).normalized()
			m += 1
	verts.resize(m)
	uvs.resize(m)
	normales.resize(m)
	var k: int = 0
	for a_i in range(ht - 1):
		var z0: float = zn + (t[0] + a_i) * pas
		var maille_z: bool = z0 >= ReliefDonnees.Z_NORD and z0 + pas <= ReliefDonnees.Z_SUD
		for a_j in range(w - 1):
			var x0: float = xo + (t[2] + a_j) * pas
			if maille_z and x0 >= ReliefDonnees.X_OUEST and x0 + pas <= ReliefDonnees.X_EST:
				continue
			var a: int = a_i * w + a_j
			var q1: int = carte[a + 1]
			var q2: int = carte[a + w]
			idx[k] = carte[a]; idx[k + 1] = q1; idx[k + 2] = q2
			idx[k + 3] = q1; idx[k + 4] = carte[a + w + 1]; idx[k + 5] = q2
			k += 6
	idx.resize(k)
	var arr: Array = []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = verts
	arr[Mesh.ARRAY_NORMAL] = normales
	arr[Mesh.ARRAY_TEX_UV] = uvs
	arr[Mesh.ARRAY_INDEX] = idx
	return arr


var _img_ortho: Image = null
var _img_loin: Image = null


func _image_ortho(chemin: String) -> Image:
	# web : fichier déjà réduit, chargé comme image (ni envoi à la carte
	# graphique ni relecture) — cf. tools_textures_web.py
	var img: Image
	if OS.has_feature("web"):
		img = load(chemin.replace("res://textures/", "res://textures/web/")) as Image
	else:
		img = DonneesStation.image(chemin.get_file(), chemin)
	if img == null:
		img = Image.create(4, 4, false, Image.FORMAT_RGB8)
	if img.is_compressed():
		img.decompress()
	# (mode allégé de la PWA : 25 Mo de moins, 03/11/2026)
	var larg: int = mini(_ortho_l, 1024) if PerfManager.secours_web > 0 else _ortho_l
	if img.get_width() > larg:
		img.resize(larg, int(img.get_height() * float(larg) / img.get_width()),
			Image.INTERPOLATE_LANCZOS)
	img.generate_mipmaps()
	return img


## Fil principal : quelques tuiles par image, puis flancs, trait du
## tunnel, lieux.
func _creer_maillages(fin_us: int) -> void:
	if _pas_mat <= PAS_MAT_DERNIER:
		_materiaux_pas()
		return
	if fin != null and fin.hd and not fin.envoyer_couches(fin_us):
		return
	if _normales_seules != null and not _normales_seules.envoyer_couches(fin_us):
		return
	while _k < _tableaux.size():
		var arr: Array = _tableaux[_k]
		if (arr[Mesh.ARRAY_INDEX] as PackedInt32Array).size() > 0:
			var mesh: ArrayMesh = ArrayMesh.new()
			mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
			mesh.surface_set_material(0, _mat_loin if _tuiles[_k][4] else _mat_terrain)
			var mi: MeshInstance3D = MeshInstance3D.new()
			mi.mesh = mesh
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			mi.layers = 1 | Cabin.LAYER_RELIEF
			add_child(mi)
			if FENETRE > 0.0:
				if _mi_tuiles.size() != _tuiles.size():
					_mi_tuiles.resize(_tuiles.size())
				_mi_tuiles[_k] = mi
		_tableaux[_k] = null
		_k += 1
		if Time.get_ticks_usec() > fin_us:
			return
	if not _couronne.is_empty() and not _couronne_poser():
		return
	while not _finition_pas():
		if Time.get_ticks_usec() > fin_us:
			return
	_tableaux.clear()
	_etape = 3
	pret = true
	_temps("maillages_et_finitions")
	temps_ms["total"] = (Time.get_ticks_usec() - _t_build) / 1000.0
	print("[Relief] prêt")


var _tex_normales: Texture2DArrayRD = null
## Banc du chargement sans écran (--tranches) : domaine et remontées se posent par tranches, une image entre deux,
## comme avec un écran (sans écran, ils se posent d'un trait).
static var tranches_forcees: bool = false
var _tache_bandes: int = -1              # maillages des traces damées des téléskis, hors du fil principal
var _fin_flux: ReliefFin = null          # relief fin en préparation, dont le fil principal envoie les couches
var _tex_ortho_hd: Texture2DArrayRD = null
var _h0_ref: PackedFloat32Array = PackedFloat32Array()   # banc du sol au mètre
var _hn5_ref: PackedFloat32Array = PackedFloat32Array()


## Une étape par image : réunies, elles faisaient une image de 250 ms en fin de chargement.
const PAS_MAT_DERNIER: int = 6
var _normales_seules: ReliefFin = null
var _detail_seul: bool = false
var _pas_mat: int = 0


func _materiaux_pas() -> void:
	match _pas_mat:
		0:
			_tex_ortho = ImageTexture.create_from_image(_img_ortho if _img_ortho != null
				else _image_ortho("res://textures/relief_ortho.jpg"))
		1:
			_detail_seul = (fin == null or not fin.hd) and _normales_seules == null and not OS.has_feature("web") and ClassDB.class_exists("ReliefHD")
			if _detail_seul:
				ReliefAnneaux.preparer_detail()
			_mat_terrain = _shader(ReliefAnneaux.code_hd(SHADER_TERRAIN) if (fin != null and fin.hd) or _normales_seules != null
				else ReliefAnneaux.code_detail(SHADER_TERRAIN) if _detail_seul else SHADER_TERRAIN)
			if _detail_seul:
				ReliefAnneaux.regler_detail_seul(_mat_terrain)
			_mat_terrain.set_shader_parameter("ortho", _tex_ortho)
		2:
			if fin != null and fin.hd:
				ReliefAnneaux.preparer_detail()
				_tex_normales = fin.normales_texture()
				_tex_ortho_hd = fin.ortho_texture()
				ReliefAnneaux.regler_hd(_mat_terrain, _tex_normales, _tex_ortho_hd)
			elif _normales_seules != null:
				ReliefAnneaux.preparer_detail()
				_tex_normales = _normales_seules.normales_texture()
				ReliefAnneaux.regler_hd(_mat_terrain, _tex_normales, null)
		3:
			_mat_loin = _shader(SHADER_LOINTAIN)
		4:
			_mat_loin.set_shader_parameter("ortho", ImageTexture.create_from_image(_img_loin if _img_loin != null
				else _image_ortho("res://textures/relief_lointain.jpg")))
			_img_ortho = null
			_img_loin = null
			_mat_loin.set_shader_parameter("bloc", Vector4(ReliefDonnees.X_OUEST, ReliefDonnees.Z_NORD,
				ReliefDonnees.X_EST, ReliefDonnees.Z_SUD))
			var cote_l: float = (ReliefLointainDonnees.N - 1) * ReliefLointainDonnees.PAS
			# (anneau à deux mailles : l'anneau fin ne s'efface pas à son bord, c'est la couronne qui s'efface au sien)
			_mat_loin.set_shader_parameter("anneau", Vector4(ReliefLointainDonnees.X_OUEST, ReliefLointainDonnees.Z_NORD,
				ReliefLointainDonnees.X_OUEST + cote_l, ReliefLointainDonnees.Z_NORD + cote_l) if _couronne.is_empty()
				else _couronne_cadre())
		5:
			_hiver_mat(_mat_terrain, true)
		6:
			_hiver_mat(_mat_loin, false)
	_pas_mat += 1


## Couronne de l'anneau à deux mailles : table lue et vérifiée, maillage préparé dans son fil (sans fils : à la pose).
func _couronne_lancer() -> void:
	var t: Dictionary = DonneesStation.table("RELIEF_COURONNE")
	if t.is_empty():
		return
	var n: int = int(t["n"])
	var a: int = int(t["trou"][0])
	var b: int = int(t["trou"][1])
	var h: PackedFloat32Array = DonneesStation.octets("relief_couronne.f32", "").to_float32_array()
	if n < 4 or n > 16384 or not (float(t["pas"]) > 0.0) or h.size() != n * n or a < 1 or b <= a or b >= n - 1:
		push_warning("Relief : couronne du relief lointain illisible, laissée")
		return
	_couronne = t
	_t0_couronne = Time.get_ticks_msec()
	if OS.has_feature("threads"):
		_tache_couronne = WorkerThreadPool.add_task(_couronne_preparer.bind(h), false, "couronne")
	else:
		_couronne_preparer(h)


## Emprise de la couronne (x ouest, z nord, x est, z sud).
func _couronne_cadre() -> Vector4:
	var cote: float = (int(_couronne["n"]) - 1) * float(_couronne["pas"])
	return Vector4(float(_couronne["x_ouest"]), float(_couronne["z_nord"]), float(_couronne["x_ouest"]) + cote,
		float(_couronne["z_nord"]) + cote)


## Fil de la couronne : sommets (n × n, plus la jupe), normales, coordonnées de la photo, triangles hors du trou ; et
## sa photo décodée (relief_couronne.jpg, cadre « uv » de la table).
func _couronne_preparer(h: PackedFloat32Array) -> void:
	var n: int = int(_couronne["n"])
	var pas: float = float(_couronne["pas"])
	var xo: float = float(_couronne["x_ouest"])
	var zn: float = float(_couronne["z_nord"])
	var a: int = int(_couronne["trou"][0])
	var b: int = int(_couronne["trou"][1])
	var uv0: Vector2 = Vector2(float(_couronne["uv"][0]), float(_couronne["uv"][1]))
	var uv1: Vector2 = Vector2(float(_couronne["uv"][2]), float(_couronne["uv"][3])) - uv0
	var verts: PackedVector3Array = PackedVector3Array()
	var normales: PackedVector3Array = PackedVector3Array()
	var uvs: PackedVector2Array = PackedVector2Array()
	var nb: int = n * n
	var nj: int = 4 * (b - a)                  # sommets de la jupe : le tour du trou
	verts.resize(nb + nj)
	normales.resize(nb + nj)
	uvs.resize(nb + nj)
	var inv: float = 1.0 / (n - 1)
	for q in range(nb):
		if not is_finite(h[q]):
			h[q] = 0.0
	for j in range(n):
		var j0: int = maxi(j - 1, 0)
		var j1: int = mini(j + 1, n - 1)
		var z: float = zn + j * pas
		for i in range(n):
			var i0: int = maxi(i - 1, 0)
			var i1: int = mini(i + 1, n - 1)
			var q: int = j * n + i
			verts[q] = Vector3(xo + i * pas, h[q], z)
			normales[q] = Vector3(-(h[j * n + i1] - h[j * n + i0]) / (pas * (i1 - i0)), 1.0,
				-(h[j1 * n + i] - h[j0 * n + i]) / (pas * (j1 - j0))).normalized()
			uvs[q] = uv0 + uv1 * Vector2(i * inv, j * inv)
	var idx: PackedInt32Array = PackedInt32Array()
	idx.resize(((n - 1) * (n - 1) - (b - a) * (b - a)) * 6 + nj * 6)
	var m: int = 0
	for j in range(n - 1):
		var dans_j: bool = j >= a and j < b
		for i in range(n - 1):
			if dans_j and i >= a and i < b:
				continue
			var c: int = j * n + i
			idx[m] = c; idx[m + 1] = c + 1; idx[m + 2] = c + n
			idx[m + 3] = c + 1; idx[m + 4] = c + n + 1; idx[m + 5] = c + n
			m += 6
	# jupe : tour du trou (nord, est, sud, ouest), chaque sommet du bord recopié JUPE_COURONNE m plus bas
	var tour: PackedInt32Array = PackedInt32Array()
	for i in range(a, b):
		tour.append(a * n + i)
	for j in range(a, b):
		tour.append(j * n + b)
	for i in range(b, a, -1):
		tour.append(b * n + i)
	for j in range(b, a, -1):
		tour.append(j * n + a)
	for t in range(nj):
		verts[nb + t] = verts[tour[t]] - Vector3(0.0, JUPE_COURONNE, 0.0)
		normales[nb + t] = normales[tour[t]]
		uvs[nb + t] = uvs[tour[t]]
	for t in range(nj):
		var u: int = (t + 1) % nj
		idx[m] = tour[t]; idx[m + 1] = tour[u]; idx[m + 2] = nb + t
		idx[m + 3] = tour[u]; idx[m + 4] = nb + u; idx[m + 5] = nb + t
		m += 6
	var arr: Array = []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = verts
	arr[Mesh.ARRAY_NORMAL] = normales
	arr[Mesh.ARRAY_TEX_UV] = uvs
	arr[Mesh.ARRAY_INDEX] = idx
	_img_couronne = _image_ortho("res://textures/relief_couronne.jpg")
	_tableaux_couronne = arr
	_couronne_fil_ms = float(Time.get_ticks_msec() - _t0_couronne)


## Fil principal : pose la couronne sous le relief dès que son fil a fini. Vrai quand elle est posée.
func _couronne_poser() -> bool:
	if couronne_ms >= 0:
		return true
	if _tache_couronne >= 0:
		if not WorkerThreadPool.is_task_completed(_tache_couronne):
			return false
		WorkerThreadPool.wait_for_task_completion(_tache_couronne)
		_tache_couronne = -1
	_mat_couronne = _shader(SHADER_LOINTAIN)
	_mat_couronne.set_shader_parameter("ortho", ImageTexture.create_from_image(_img_couronne))
	_img_couronne = null
	# (aucun trou découpé au nuanceur : le maillage n'a pas de triangle dans l'anneau fin, la jupe reste entière)
	_mat_couronne.set_shader_parameter("bloc", Vector4(1e9, 1e9, -1e9, -1e9))
	_mat_couronne.set_shader_parameter("anneau", _couronne_cadre())
	_hiver_mat(_mat_couronne, false)
	var am: ArrayMesh = ArrayMesh.new()
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, _tableaux_couronne)
	am.surface_set_material(0, _mat_couronne)
	_tableaux_couronne = []
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.name = "Couronne"
	mi.mesh = am
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.layers = 1 | Cabin.LAYER_RELIEF
	add_child(mi)
	couronne_ms = Time.get_ticks_msec() - _t0_couronne
	temps_ms["couronne_fil"] = _couronne_fil_ms
	print("COURONNE ", JSON.stringify({"sommets": am.surface_get_array_len(0),
		"triangles": am.surface_get_array_index_len(0) / 3, "pret_ms": couronne_ms}))
	return true


## Fin du chargement, un morceau à la fois (ensemble : une image de 430 ms). Vrai quand tout est posé.
var _pas_fin: int = 0
var _pieces_us: int = 0
var _pieces_pire_us: int = 0
var _piece_en_cours: bool = false
var _t_piece: int = 0
const PIECE_US: int = 6000
## Pièces fines sur les autres cœurs (16/12/2026) : chaque pièce calculée par une tâche (_piece_donnees, sans pause),
## posée sur le fil principal dans l'ordre des aménagements, une par image, dès qu'elle est prête ; mêmes tableaux
## qu'en une fois sur le fil principal (banc_pieces_fils). Page web, machine à un cœur ou --pieces-fils=1 : comme
## avant, étalées sur le fil principal.
const FILS_PIECES_MAX: int = 8
static var fils_pieces_imposes: int = -1
var _pieces_taches: PackedInt64Array = PackedInt64Array()
var _pieces_boites: Array = []
var _pieces_lancees: int = 0


static func fils_pieces() -> int:
	if fils_pieces_imposes > 0:
		return fils_pieces_imposes
	for mot in OS.get_cmdline_user_args():
		if mot.begins_with("--pieces-fils="):
			return maxi(1, int(mot.trim_prefix("--pieces-fils=")))
	if OS.has_feature("web") or OS.get_processor_count() < 2:
		return 1
	return clampi(OS.get_processor_count() - 1, 1, FILS_PIECES_MAX)


## Lance les tâches des pièces suivantes (au plus fils_pieces() en cours) ; pose la prochaine dans l'ordre si elle
## est prête. Vrai quand toutes sont posées.
func _pieces_en_fond() -> bool:
	while _pieces_lancees < amenagements.size() and _pieces_lancees - _k_fin < fils_pieces():
		var boite: Array = [null]
		_pieces_boites.append(boite)
		_pieces_taches.append(WorkerThreadPool.add_task(_piece_donnees.bind(amenagements[_pieces_lancees], Callable(),
			boite), false, "relief : pièce fine"))
		_pieces_lancees += 1
	if _k_fin >= amenagements.size():
		return true
	if not WorkerThreadPool.is_task_completed(_pieces_taches[_k_fin]):
		return false
	var t0: int = Time.get_ticks_usec()
	WorkerThreadPool.wait_for_task_completion(_pieces_taches[_k_fin])
	var d: Variant = (_pieces_boites[_k_fin] as Array)[0]
	_pieces_boites[_k_fin] = null
	if d != null:
		_poser_piece(d)
	var dt: int = Time.get_ticks_usec() - t0
	_pieces_us += dt
	_pieces_pire_us = maxi(_pieces_pire_us, dt)
	_k_fin += 1
	if _k_fin >= amenagements.size():
		_pieces_taches.clear()
		_pieces_boites.clear()
		return true
	return false


var couloirs: CouloirsTkd = null
var _rects_couloirs: Array = []          # emprises des tronçons de trace (collisions : maillage fin à 2 m)
var _bandes_couloirs: Array = []
var _couloirs_us: int = 0
var _couloirs_pire_us: int = 0


## Une bande de trace damée (CouloirsTkd.maillages) : même matériau que les pièces fines.
func _build_bande_couloir(bd: Array) -> void:
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var verts: PackedVector3Array = bd[0]
	var uvs: PackedVector2Array = bd[1]
	for i in range(verts.size()):
		st.set_uv(uvs[i])
		st.add_vertex(verts[i])
	for k in (bd[2] as PackedInt32Array):
		st.add_index(k)
	st.generate_normals()
	var mesh: ArrayMesh = st.commit()
	var r: Rect2 = bd[3]
	mesh.surface_set_material(0, _materiau_piece(r, Image.create(1, 1, false, Image.FORMAT_L8)))
	var mi_c: MeshInstance3D = _instance(mesh, "TraceTkd")
	_rects_couloirs.append_array(bd[4])
	if FENETRE > 0.0 and _pas > 1:
		# (trace damée : chaque sommet suit le couloir sur le sol affiché — recalée avec la fenêtre fine)
		var b0: PackedFloat32Array = PackedFloat32Array()
		for v in verts:
			b0.append(_hauteur_tri(v.x, v.z))
		_recalables.append({"mi": mi_c, "couloir": [verts, uvs, bd[2]], "b0": b0, "rect": r})


func _piece_etalee(am: Dictionary) -> void:
	await _build_piece(am, _pause_piece)
	_pieces_us += Time.get_ticks_usec() - _t_piece
	_pieces_pire_us = maxi(_pieces_pire_us, Time.get_ticks_usec() - _t_piece)
	_piece_en_cours = false


func _pause_piece() -> void:
	if _pieces_abandon:
		return
	if Time.get_ticks_usec() - _t_piece > maxi(PIECE_US, budget_us):
		_pieces_us += Time.get_ticks_usec() - _t_piece
		_pieces_pire_us = maxi(_pieces_pire_us, Time.get_ticks_usec() - _t_piece)
		if not get_tree().process_frame.is_connected(_emettre_image_piece):
			get_tree().process_frame.connect(_emettre_image_piece, CONNECT_ONE_SHOT)
		await _image_piece
		_t_piece = Time.get_ticks_usec()


## Pièce fine en cours à la fermeture : comme LigneRemontee._image_suivante, l'image suivante est attendue par un
## signal du relief, que _exit_tree déclenche pour finir la chaîne (_build_piece → _pause_piece) sans poser la
## pièce — une chaîne de coroutines suspendue à la libération du nœud fuit dans Godot 4.6, et la sortie du
## processus plantait sous Windows (banc pupitre, 17/11/2026).
signal _image_piece
var _pieces_abandon: bool = false


func _emettre_image_piece() -> void:
	# (en différé : émis pendant l'émission du signal relayé, la reprise attendait de nouveau avant que la connexion
	# à un coup soit retirée — « already connected », et la coroutine restait en plan)
	_image_piece.emit.call_deferred()
var _k_fin: int = 0


func _finition_pas() -> bool:
	match _pas_fin:
		0:
			# aménagements qui dépendent des altitudes (SortieSecours), avant les pièces
			if _k_fin < amenageurs.size():
				var am: Variant = (amenageurs[_k_fin] as Callable).call()
				if am is Dictionary and not (am as Dictionary).is_empty():
					amenagements.append(am)
				_k_fin += 1
				return false
			amenageurs.clear()
			_rects_pieces.clear()
			_rects_masque.clear()
			# traces damées des TKD (couloirs le long de leur axe) ; dans les pièces des gares, c'est la pièce qui les porte
			var t0_c: int = Time.get_ticks_usec()
			couloirs = CouloirsTkd.new()
			couloirs.preparer(self, amenagements)
			_couloirs_us = Time.get_ticks_usec() - t0_c
			_couloirs_pire_us = _couloirs_us
			_k_fin = 0
			_pas_fin = 1
		1:
			if _tache_bandes >= 0:
				# (maillages des traces damées, calculés à côté : 3,2 s d'une seule image sur un grand domaine)
				if not WorkerThreadPool.is_task_completed(_tache_bandes):
					return false
				WorkerThreadPool.wait_for_task_completion(_tache_bandes)
				_tache_bandes = -1
				_k_fin = 0
				_pas_fin = 7
				return false
			if _piece_en_cours:
				return false
			if fils_pieces() > 1 and not _pieces_en_fond():
				return false
			if _k_fin < amenagements.size():
				# étalée sur plusieurs images (PIECE_US au plus par image) : la pièce commune de cinq gares voisines
				# prenait 109 ms d'un bloc sur ce PC
				_piece_en_cours = true
				_t_piece = Time.get_ticks_usec()
				_piece_etalee(amenagements[_k_fin])
				_k_fin += 1
				return false
			print("[Relief] pièces fines : %d, %.0f ms en tout, pire tranche %.1f ms%s" % [amenagements.size(),
				_pieces_us / 1000.0, _pieces_pire_us / 1000.0,
				(" (pose sur le fil principal ; calcul sur %d fils)" % fils_pieces()) if fils_pieces() > 1 else ""])
			_poser_trous()
			_bandes_couloirs = []
			if couloirs != null and fils_pieces() > 1:
				_tache_bandes = WorkerThreadPool.add_task(func() -> void: _bandes_couloirs = couloirs.maillages(), true, "traces damées")
				return false
			if couloirs != null:
				_bandes_couloirs = couloirs.maillages()
			_k_fin = 0
			_pas_fin = 7
		7:
			# un tronçon de trace damée par image
			if _k_fin < _bandes_couloirs.size():
				var t0_b: int = Time.get_ticks_usec()
				_build_bande_couloir(_bandes_couloirs[_k_fin])
				var dt_b: int = Time.get_ticks_usec() - t0_b
				_couloirs_us += dt_b
				_couloirs_pire_us = maxi(_couloirs_pire_us, dt_b)
				_k_fin += 1
				return false
			if couloirs != null:
				print("[Relief] traces damées des TKD : %d maillages, %d tronçons, %d sommets, %.0f ms en tout, pire tranche %.1f ms" % [
					couloirs.n_pieces, couloirs.n_troncons, couloirs.n_sommets, _couloirs_us / 1000.0, _couloirs_pire_us / 1000.0])
			_bandes_couloirs = []
			_poser_masque_tkd()
			_pas_fin = 2
		2:
			_build_flancs()
			_pas_fin = 3
		3:
			if tunnel != null:      # (station sans funiculaire : pas de trait de tunnel)
				_build_trait()
			_pas_fin = 4
		4:
			_build_lieux()
			_pas_fin = 5
		5:
			if fin != null and fin.get_parent() == null:
				add_child(fin)
			if _normales_seules != null and _normales_seules.get_parent() == null:
				add_child(_normales_seules)
			_pas_fin = 6
		_:
			return true
	return false


## Altitude sur les triangles du maillage du bloc (comme les tuiles) : les
## pièces fines s'y raccordent sans marche.
func _hauteur_tri(x: float, z: float) -> float:
	if fin != null and fin.fine_ici(x, z):
		return fin.hauteur(x, z)
	if not _raffine.is_empty() and raffine_ici(x, z):
		return _tri_sur(_h, x, z, 1)
	return _tri_sur(_h, x, z)


## Maille à 50 m (PWA, crans bas) autour des gares de remontées : ses mailles y sont redécoupées à 25 m et
## prennent le sol pour lequel gares, quais et lignes sont réglés (grille à 25 m). À 50 m seulement, le sol
## affiché bombait de plusieurs mètres sous les gares : terrain dans la salle du 3S, sièges et cabines sous
## terre à quai, terrassements absurdes (retours d'utilisateur sur la PWA, 10/11/2026). Les nœuds au bord de
## la zone gardent le sol à 50 m : pas de fente avec les mailles voisines.
const RAFFINE_PLEIN: float = 8.0       # m autour de l'emprise de la gare : sol à 25 m
const RAFFINE_FONDU: float = 30.0
## Sous les lignes : écart toléré entre sol affiché à 50 m et sol à 25 m (m), pas d'échantillonnage (m).
const RAFFINE_ECART: float = 0.5
const RAFFINE_ECHANT: float = 10.0      # m de raccord vers le sol à 50 m
var _raffine: PackedByteArray = PackedByteArray()     # par maille de 50 m : 1 si redécoupée
var _raff_nx: int = 0


## --- Fenêtre fine autour du point de vue (PWA, maille à 50 m) -----------------------------------------------
## Demande d'utilisateur (16/11/2026) : « plus de détail du relief au moins autour de la position sur la PWA ». Les
## mailles de 50 m à moins de FENETRE m de la caméra sont redécoupées à 25 m comme autour des gares (même
## coutures : sol fondu vers la grille à 25 m, poids nul au bord, pas de fente), les tuiles touchées refaites
## par tranches de BUDGET_US quand la caméra s'est déplacée de plus d'un tiers du rayon. PWA : FENETRE_WEB par défaut ;
## --relief-fenetre=R (PC, maille à 50 m : crans ≥ 3) ou window.__pn_relief_fenetre = R (PWA).
static var FENETRE: float = _fenetre_voulue()
## Sol affiché changé dans `rect` (monde, x/z) : les objets posés au sol une fois pour toutes (jalons, panneaux) s'y
## reposent, d'après ecart_sol.
signal sol_modifie(rect: Rect2)
const FENETRE_FONDU: float = 150.0
const FENETRE_WEB: int = 800
## Bancs : point visé au lieu de la caméra (Vector3.INF : la caméra).
static var cible_fenetre: Vector3 = Vector3.INF
var _f_active: bool = false
var _h_aff0: PackedFloat32Array = PackedFloat32Array()     # sol affiché après les gares (référence)
var _raffine0: PackedByteArray = PackedByteArray()
var _mi_tuiles: Array = []
var _f_centre: Vector2 = Vector2.INF
var _f_cellules: PackedInt32Array = PackedInt32Array()       # mailles de 50 m de la fenêtre en place
var _f_job: Dictionary = {}
var _f_t: float = 0.0
## Relevés (bancs) : dernière reconstruction.
var fenetre_stats: Dictionary = {}


static func _fenetre_voulue() -> float:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--relief-fenetre="):
			return maxf(0.0, float(a.substr(17)))
	if OS.has_feature("web"):
		# (800 m par défaut depuis le 16/11/2026 : essai WebKit tactile à 1 000 m, 106 Mo de tampons avec comme sans,
		# aucune perte de contexte ; window.__pn_relief_fenetre = 0 la coupe)
		return maxf(0.0, float(JavaScriptBridge.eval("window.__pn_relief_fenetre ?? %d" % FENETRE_WEB, true)))
	return 0.0


func _fenetre_initialiser() -> void:
	var p: int = _pas
	_raff_nx = (ReliefDonnees.NX - 1) / p
	var raff_nz: int = (ReliefDonnees.NZ - 1) / p
	if _raffine.size() != _raff_nx * raff_nz:
		_raffine = PackedByteArray()
		_raffine.resize(_raff_nx * raff_nz)
	_h_aff0 = _h.duplicate()
	_raffine0 = _raffine.duplicate()
	_f_active = true


func _cible_fenetre() -> Vector2:
	if cible_fenetre != Vector3.INF:
		return Vector2(cible_fenetre.x, cible_fenetre.z)
	var cam: Camera3D = get_viewport().get_camera_3d() if get_viewport() != null else null
	if cam == null:
		return Vector2.INF
	return Vector2(cam.global_position.x, cam.global_position.z)


func _fenetre_pas(delta: float) -> void:
	var fin: int = Time.get_ticks_usec() + BUDGET_US
	if _f_job.is_empty():
		_f_t += delta
		if _f_t < 0.5 and cible_fenetre == Vector3.INF:
			return
		_f_t = 0.0
		var c: Vector2 = _cible_fenetre()
		if c == Vector2.INF or (_f_centre != Vector2.INF and c.distance_to(_f_centre) < FENETRE / 3.0):
			return
		_f_job = _fenetre_preparer(c)
	var t0: int = Time.get_ticks_usec()
	_fenetre_avancer(fin)
	var dt: float = (Time.get_ticks_usec() - t0) / 1000.0
	if not _f_job.is_empty():
		_f_job["pire_ms"] = maxf(float(_f_job["pire_ms"]), dt)
		_f_job["images"] = int(_f_job["images"]) + 1


func _fenetre_preparer(c: Vector2) -> Dictionary:
	var t0: int = Time.get_ticks_usec()
	var p: int = _pas
	var raff_nz: int = (ReliefDonnees.NZ - 1) / p
	var taille: float = _dx * p
	var r: float = FENETRE + taille
	var ci0: int = clampi(int((c.y - r - ReliefDonnees.Z_NORD) / (_dz * p)), 0, raff_nz - 1)
	var ci1: int = clampi(int((c.y + r - ReliefDonnees.Z_NORD) / (_dz * p)), 0, raff_nz - 1)
	var cj0: int = clampi(int((c.x - r - ReliefDonnees.X_OUEST) / taille), 0, _raff_nx - 1)
	var cj1: int = clampi(int((c.x + r - ReliefDonnees.X_OUEST) / taille), 0, _raff_nx - 1)
	var nouv: PackedInt32Array = PackedInt32Array()
	for ci in range(ci0, ci1 + 1):
		for cj in range(cj0, cj1 + 1):
			var cc: Vector2 = Vector2(ReliefDonnees.X_OUEST + (cj + 0.5) * taille, ReliefDonnees.Z_NORD + (ci + 0.5) * _dz * p)
			if cc.distance_to(c) < FENETRE + taille * 0.75:
				nouv.append(ci * _raff_nx + cj)
	# mailles à reprendre : l'ancienne fenêtre et la nouvelle
	var dans_nouv: Dictionary = {}
	for k in nouv:
		dans_nouv[k] = true
	var toutes: Dictionary = dans_nouv.duplicate()
	for k2 in _f_cellules:
		toutes[k2] = true
	# (altitudes et marques de la nouvelle fenêtre dans des copies, et tuiles refaites gardées à part : tout est
	# échangé d'un coup à la fin — voir _fenetre_avancer)
	return {"centre": c, "nouv": nouv, "dans_nouv": dans_nouv, "cellules": PackedInt32Array(toutes.keys()),
		"h": _h.duplicate(), "raff": _raffine.duplicate(), "maillages": [],
		"i": 0, "tuiles": [], "it": 0, "st": {}, "pire_ms": (Time.get_ticks_usec() - t0) / 1000.0, "images": 1,
		"t0": t0, "noeuds": 0, "imin": 1 << 30, "imax": -1, "jmin": 1 << 30, "jmax": -1}


## Altitude affichée d'un nœud d'une maille de la nouvelle fenêtre : sol de référence (gares comprises, sinon
## sol à 50 m sous ses triangles) fondu vers la grille à 25 m ; poids nul au bord de la fenêtre.
func _fenetre_noeud(i: int, j: int, c: Vector2) -> float:
	var n: int = ReliefDonnees.NX
	var p: int = _pas
	var k: int = i * n + j
	var x: float = ReliefDonnees.X_OUEST + j * _dx
	var z: float = ReliefDonnees.Z_NORD + i * _dz
	var poids: float = 1.0 - smoothstep(FENETRE - FENETRE_FONDU, FENETRE, Vector2(x, z).distance_to(c))
	var base: float = _h_aff0[k]
	if not (i % p == 0 and j % p == 0) and not _noeud_raffine0(i, j):
		base = _tri_sur(_h_aff0, x, z, p)
	return lerpf(base, _h25[k], poids)


func _noeud_raffine0(i: int, j: int) -> bool:
	var p: int = _pas
	var raff_nz: int = (ReliefDonnees.NZ - 1) / p
	for ci in [i / p, (i - 1) / p]:
		for cj in [j / p, (j - 1) / p]:
			if ci >= 0 and cj >= 0 and ci < raff_nz and cj < _raff_nx and _raffine0[ci * _raff_nx + cj] == 1:
				return true
	return false


## Double tampon (retour d'essai du 19/11/2026, PWA sur tablette : « des trous partout autour de Borsat /
## Marmottes ») : les tuiles touchées étaient refaites une à une, chacune affichée dès qu'elle était prête, et les
## altitudes (_h, le sol du skieur) changées dès l'étape 1. Pendant la reprise, une tuile refaite et sa voisine pas
## encore ne partageaient plus les hauteurs de leur bord : des fentes jusqu'à 1,7 m de haut (sonde
## _sonde_ski_trous, à 10 m/s de Tovière à Borsat et aux Marmottes), d'autant plus longues que l'appareil est lent,
## à chaque reprise (tous les ~270 m). Maintenant les altitudes et marques nouvelles vont dans des copies, les tuiles
## sont bâties sur elles et gardées à part, et le tout est échangé dans la même image à la fin : le sol affiché et
## celui du skieur restent ceux de l'ancienne fenêtre jusque-là, sans fente.
func _fenetre_avancer(fin_us: int) -> void:
	var job: Dictionary = _f_job
	var n: int = ReliefDonnees.NX
	var p: int = _pas
	var c: Vector2 = job["centre"]
	var cellules: PackedInt32Array = job["cellules"]
	var dans_nouv: Dictionary = job["dans_nouv"]
	var h_job: PackedFloat32Array = job["h"]
	var raff_job: PackedByteArray = job["raff"]
	# (sortis du travail le temps du pas : sinon la première écriture recopiait tout le tableau partagé)
	job["h"] = null
	job["raff"] = null
	# 1. altitudes et marques des mailles reprises (dans les copies du travail)
	while job["i"] < cellules.size():
		var kc: int = cellules[job["i"]]
		job["i"] += 1
		var ci: int = kc / _raff_nx
		var cj: int = kc % _raff_nx
		var garder: bool = dans_nouv.has(kc)
		for di in range(p + 1):
			for dj in range(p + 1):
				var i: int = ci * p + di
				var j: int = cj * p + dj
				if i >= ReliefDonnees.NZ or j >= n:
					continue
				# (nœud partagé avec une maille de la nouvelle fenêtre : c'est elle qui décide)
				var dedans: bool = garder or _noeud_dans(i, j, dans_nouv)
				h_job[i * n + j] = _fenetre_noeud(i, j, c) if dedans else _h_aff0[i * n + j]
				job["noeuds"] += 1
		raff_job[kc] = 1 if garder else _raffine0[kc]
		job["imin"] = mini(int(job["imin"]), ci * p)
		job["imax"] = maxi(int(job["imax"]), ci * p + p)
		job["jmin"] = mini(int(job["jmin"]), cj * p)
		job["jmax"] = maxi(int(job["jmax"]), cj * p + p)
		if Time.get_ticks_usec() > fin_us:
			job["h"] = h_job
			job["raff"] = raff_job
			return
	job["h"] = h_job
	job["raff"] = raff_job
	# 2. tuiles touchées, refaites une à une par tranches
	if job["tuiles"].is_empty() and job["it"] == 0:
		# tuiles du bloc qui croisent l'étendue des nœuds repris (bornes comprises : une tuile voisine partage
		# ses nœuds de bord) — la recherche maille par maille faisait une image de 30 ms
		var tl: Dictionary = {}
		for k in range(_tuiles.size()):
			var t: Array = _tuiles[k]
			if not t[4] and int(job["imin"]) <= t[1] and int(job["imax"]) >= t[0] and int(job["jmin"]) <= t[3] and int(job["jmax"]) >= t[2]:
				tl[k] = true
		job["tuiles"] = tl.keys()
	# (tuiles bâties sur les altitudes du travail : _h et _raffine le temps du pas, puis rendus)
	var h_vu: PackedFloat32Array = _h
	var raff_vu: PackedByteArray = _raffine
	_h = h_job
	_raffine = raff_job
	while job["it"] < (job["tuiles"] as Array).size():
		var kt: int = job["tuiles"][job["it"]]
		if (job["st"] as Dictionary).is_empty():
			job["st"] = _tuile_debut(_tuiles[kt])
		if not _tuile_pas(job["st"], fin_us):
			_h = h_vu
			_raffine = raff_vu
			return
		var arr: Array = _tuile_fin(job["st"])
		job["st"] = {}
		job["it"] += 1
		if kt < _mi_tuiles.size() and _mi_tuiles[kt] != null:
			var mesh: ArrayMesh = ArrayMesh.new()
			mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
			mesh.surface_set_material(0, _mat_terrain)
			(job["maillages"] as Array).append([kt, mesh])
		if Time.get_ticks_usec() > fin_us:
			_h = h_vu
			_raffine = raff_vu
			return
	# 2 bis. pièces fines et traces damées recalées sur le sol du travail (encore _h le temps du pas)
	if not _recalage_pas(job, fin_us):
		_h = h_vu
		_raffine = raff_vu
		return
	# 3. fini : tuiles, altitudes et marques échangées dans la même image (_h et _raffine sont déjà ceux du travail)
	for km in job["maillages"]:
		(_mi_tuiles[int(km[0])] as MeshInstance3D).mesh = km[1]
	for rc in job["recal"]:
		var e: Dictionary = _recalables[int(rc[0])]
		if is_instance_valid(e["mi"]):
			(e["mi"] as MeshInstance3D).mesh = rc[1]
		if e.has("piece"):
			# (hauteurs d'origine gardées en 6e place : le sol de référence, hauteur_sol_ref)
			var pc: Array = _pieces[int(e["piece"])]
			if pc.size() < 6:
				pc.append(pc[3])
			pc[3] = rc[2]
	_f_centre = c
	_f_cellules = job["nouv"]
	var tri: int = 0
	for mi in _mi_tuiles:
		if mi != null and (mi as MeshInstance3D).mesh != null:
			tri += (mi as MeshInstance3D).mesh.surface_get_array_index_len(0) / 3
	fenetre_stats = {"mailles": (job["nouv"] as PackedInt32Array).size(), "reprises": cellules.size(),
		"noeuds": job["noeuds"], "tuiles": (job["tuiles"] as Array).size(), "images": job["images"],
		"pire_ms": job["pire_ms"], "total_ms": (Time.get_ticks_usec() - int(job["t0"])) / 1000.0, "triangles_bloc": tri}
	print("[Relief] fenêtre à 25 m autour de (%.0f, %.0f) : %d mailles de 50 m redécoupées, %d tuiles refaites en %d images (pire %.1f ms), %d triangles dans le bloc" % [
		c.x, c.y, fenetre_stats["mailles"], fenetre_stats["tuiles"], fenetre_stats["images"], fenetre_stats["pire_ms"], tri])
	var r0: Vector2 = Vector2(ReliefDonnees.X_OUEST + int(job["jmin"]) * _dx, ReliefDonnees.Z_NORD + int(job["imin"]) * _dz)
	var r1: Vector2 = Vector2(ReliefDonnees.X_OUEST + int(job["jmax"]) * _dx, ReliefDonnees.Z_NORD + int(job["imax"]) * _dz)
	_f_job = {}
	sol_modifie.emit(Rect2(r0, r1 - r0).grow(_dx))


## Pièces fines et traces damées des TKD recalées sur le sol de la fenêtre fine (retours d'utilisateur, iPad du
## 26/11/2026 : « un trou après le pylône 2 des Boisses », « les lignes sous les TKD sont bourrées de trous ») : leur
## bord a été posé sur le sol affiché à leur construction ; la fenêtre refait ce sol (grille à 25 m) et le bord se
## décollait — fentes le long des gares et des traces. Chaque sommet qui dépend du sol affiché le suit : pièce, de sa
## part k (1 au bord, 0 au-delà de FONDU_PIECE) ; trace, par le même calcul que sa construction (CouloirsTkd.hauteur).
## Par tranches (budget de la fenêtre) ; les maillages refaits sont posés à l'échange, avec les tuiles. Vrai : fini.
var _recalables: Array = []


func _recalage_pas(job: Dictionary, fin_us: int) -> bool:
	if not job.has("recal_l"):
		var p: int = _pas
		var zr: Rect2 = Rect2(ReliefDonnees.X_OUEST + int(job["jmin"]) * _dx, ReliefDonnees.Z_NORD + int(job["imin"]) * _dz,
			(int(job["jmax"]) - int(job["jmin"])) * _dx, (int(job["imax"]) - int(job["imin"])) * _dz).grow(_dx * p)
		var l: PackedInt32Array = PackedInt32Array()
		for k in range(_recalables.size()):
			if (_recalables[k]["rect"] as Rect2).intersects(zr):
				l.append(k)
		job["recal_l"] = l
		job["ir"] = 0
		job["recal"] = []
	var l2: PackedInt32Array = job["recal_l"]
	while int(job["ir"]) < l2.size():
		var e: Dictionary = _recalables[l2[int(job["ir"])]]
		var piece: bool = e.has("piece")
		if not job.has("rv"):
			var v0: PackedVector3Array = (e["arr"] as Array)[Mesh.ARRAY_VERTEX] if piece else (e["couloir"] as Array)[0]
			job["rv"] = v0.duplicate()
			job["iv"] = 0
		var rv: PackedVector3Array = job["rv"]
		job["rv"] = null
		var iv: int = job["iv"]
		var b0: PackedFloat32Array = e["b0"]
		if piece:
			var idx: PackedInt32Array = e["iv"]
			var kk: PackedFloat32Array = e["k"]
			var v0p: PackedVector3Array = (e["arr"] as Array)[Mesh.ARRAY_VERTEX]
			while iv < idx.size():
				var t: int = idx[iv]
				var q: Vector3 = v0p[t]
				rv[t] = Vector3(q.x, q.y + (_hauteur_tri(q.x, q.z) - b0[iv]) * kk[iv], q.z)
				iv += 1
				if iv % 128 == 0 and Time.get_ticks_usec() > fin_us:
					job["rv"] = rv
					job["iv"] = iv
					return false
		else:
			var v0c: PackedVector3Array = (e["couloir"] as Array)[0]
			while iv < v0c.size():
				var q2: Vector3 = v0c[iv]
				var bn: float = _hauteur_tri(q2.x, q2.z)
				var hn: float = couloirs.hauteur(q2.x, q2.z, bn) if couloirs != null else NAN
				var ho: float = couloirs.hauteur(q2.x, q2.z, b0[iv]) if couloirs != null else NAN
				rv[iv] = Vector3(q2.x, q2.y + (bn if is_nan(hn) else hn) - (b0[iv] if is_nan(ho) else ho), q2.z)
				iv += 1
				if iv % 128 == 0 and Time.get_ticks_usec() > fin_us:
					job["rv"] = rv
					job["iv"] = iv
					return false
		# maillage refait
		var old: Mesh = (e["mi"] as MeshInstance3D).mesh if is_instance_valid(e["mi"]) else null
		var mat: Material = old.surface_get_material(0) if old != null and old.get_surface_count() > 0 else null
		var mesh: ArrayMesh
		var hs: PackedFloat32Array = PackedFloat32Array()
		if piece:
			var a2: Array = (e["arr"] as Array).duplicate()
			a2[Mesh.ARRAY_VERTEX] = rv
			mesh = ArrayMesh.new()
			mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a2)
			hs.resize(rv.size())
			for i in range(rv.size()):
				hs[i] = rv[i].y
		else:
			var st: SurfaceTool = SurfaceTool.new()
			st.begin(Mesh.PRIMITIVE_TRIANGLES)
			var uvs: PackedVector2Array = (e["couloir"] as Array)[1]
			for i2 in range(rv.size()):
				st.set_uv(uvs[i2])
				st.add_vertex(rv[i2])
			for k3 in ((e["couloir"] as Array)[2] as PackedInt32Array):
				st.add_index(k3)
			st.generate_normals()
			mesh = st.commit()
		if mat != null:
			mesh.surface_set_material(0, mat)
		(job["recal"] as Array).append([l2[int(job["ir"])], mesh, hs])
		job.erase("rv")
		job["ir"] = int(job["ir"]) + 1
		if Time.get_ticks_usec() > fin_us:
			return int(job["ir"]) >= l2.size()
	return true


## Sol sans la fenêtre fine (celui sur lequel les objets du domaine sont posés au chargement).
func hauteur_sol_ref(x: float, z: float) -> float:
	if not _f_active or _h_aff0.is_empty():
		return hauteur_relief(x, z)
	for k in _pieces_case(x, z):
		if (_pieces[k][0] as Rect2).has_point(Vector2(x, z)):
			var tp: Array = terrain_piece(x, z, true)
			if not is_nan(float(tp[0])):
				return float(tp[0])
	if fin != null and fin.fine_ici(x, z):
		return fin.hauteur(x, z)
	var cj: int = int((x - ReliefDonnees.X_OUEST) / (_dx * _pas))
	var ci: int = int((z - ReliefDonnees.Z_NORD) / (_dz * _pas))
	if ci >= 0 and cj >= 0 and cj < _raff_nx and ci * _raff_nx + cj < _raffine0.size() and _raffine0[ci * _raff_nx + cj] == 1:
		return _tri_sur(_h_aff0, x, z, 1)
	return _tri_sur(_h_aff0, x, z)


## Écart du sol affiché au sol de référence (0 hors de la fenêtre fine et des terrains posés par les édifices).
func ecart_sol(x: float, z: float) -> float:
	if (not _f_active or _h_aff0.is_empty()) and (_sols_edifices.is_empty() or is_nan(sol_edifices(x, z))):
		return 0.0
	return hauteur_sol(x, z) - hauteur_sol_ref(x, z)


## Rectangle (monde) de la fenêtre en place, ou vide.
func rect_fenetre() -> Rect2:
	if _f_centre == Vector2.INF:
		return Rect2()
	return Rect2(_f_centre - Vector2.ONE * (FENETRE + 60.0), Vector2.ONE * 2.0 * (FENETRE + 60.0))


func _noeud_dans(i: int, j: int, dans_nouv: Dictionary) -> bool:
	var p: int = _pas
	for ci in [i / p, (i - 1) / p]:
		for cj in [j / p, (j - 1) / p]:
			if ci >= 0 and cj >= 0 and cj < _raff_nx and dans_nouv.has(ci * _raff_nx + cj):
				return true
	return false


func raffine_ici(x: float, z: float) -> bool:
	var cj: int = int((x - ReliefDonnees.X_OUEST) / (_dx * _pas))
	var ci: int = int((z - ReliefDonnees.Z_NORD) / (_dz * _pas))
	return raffine_maille(ci, cj)


func raffine_maille(ci: int, cj: int) -> bool:
	if _raffine.is_empty() or ci < 0 or cj < 0 or cj >= _raff_nx:
		return false
	var k: int = ci * _raff_nx + cj
	return k < _raffine.size() and _raffine[k] == 1


func _raffiner_gares() -> void:
	var t_us: int = Time.get_ticks_usec()
	var n: int = ReliefDonnees.NX
	var nz: int = ReliefDonnees.NZ
	var p: int = _pas
	var w: PackedFloat32Array = PackedFloat32Array()
	w.resize(n * nz)
	# mailles de 50 m entières (la dernière colonne, d'une seule maille à 25 m, reste telle quelle),
	# marquées par _marquer_raffine dès qu'un de leurs nœuds a un poids
	_raff_nx = (n - 1) / p
	var raff_nz: int = (nz - 1) / p
	_raffine = PackedByteArray()
	_raffine.resize(_raff_nx * raff_nz)
	var exclus: Array = []
	var nb_l: int = 0
	for am in amenagements:
		exclus.append((am["rect"] as Rect2).grow(60.0))
	for D in RemonteesDonnees.LIGNES:
		var a: Vector2 = RemonteesDomaine.monde(float(D["aval"][0]), float(D["aval"][1]))
		var b: Vector2 = RemonteesDomaine.monde(float(D["amont"][0]), float(D["amont"][1]))
		if a.distance_to(b) < 10.0:
			continue
		var u: Vector2 = (b - a).normalized()
		var lg: float = LigneRemontee.l_gare_pour(String(D["famille"])) + 2.0
		var demi: float = float(D["voie"]) * 0.5 + RAFFINE_PLEIN
		for bout in [[a, -u], [b, u]]:
			var o: Vector2 = bout[0]
			var vers: Vector2 = bout[1]               # vers l'arrière de la gare
			_marquer_raffine(w, o - vers * 12.0, o + vers * (lg + 12.0), demi, exclus)
		# TKD : toute la trace et ses talus à 25 m, quelle que soit la caméra. Le couloir (CouloirsTkd) est maillé une
		# fois pour toutes sur le relief à 25 m ; à 50 m autour, ou fenêtre fine passée ou non selon la caméra, ses
		# bords tombaient en falaises et la ligne sur un autre sol (« avec tes doubles sols on skie quasiment en haut
		# du pylône » à la Combe Folle, PWA, 28/11/2026)
		if String(D["famille"]) == "perche_debrayable":
			var axe: PackedVector2Array = RemonteesDomaine.axe_de(D)          # (virages compris)
			for k in range(1, axe.size()):
				_marquer_raffine(w, axe[k - 1], axe[k], CouloirsTkd.DEMI_TRACE + CouloirsTkd.TALUS + RAFFINE_PLEIN, exclus)
		# sous la ligne : la ligne est calée sur le sol à 25 m (hauteur_ligne) ; là où le sol affiché à 50 m
		# passe au-dessus, la cabine frôle le sol (3S : 1,70 m de garde au lieu de 3 m). Redécoupé là seulement.
		var L: float = a.distance_to(b)
		var nrm: Vector2 = Vector2(-u.y, u.x)
		var bord: float = float(D["voie"]) * 0.5 + 3.0
		var n_s: int = maxi(int(L / RAFFINE_ECHANT), 2)
		var debut: Vector2 = Vector2.INF                # points consécutifs au-dessus : un seul segment
		var fin: Vector2 = Vector2.INF
		var coude: Array = RemonteesDomaine.coude_de(D)
		for k in range(1, n_s + 1):
			var dk: float = L * float(k) / float(n_s)
			var c: Vector2 = a + u * dk + nrm * RemonteesDomaine._x_coude(coude, dk)
			var au_dessus: bool = false
			if k < n_s:
				for off in [-bord, 0.0, bord]:
					var q2: Vector2 = c + nrm * float(off)
					if _tri_sur(_h, q2.x, q2.y, p) - _tri_sur(_h25, q2.x, q2.y, 1) > RAFFINE_ECART:
						au_dessus = true
						break
			if au_dessus:
				nb_l += 1
				if debut == Vector2.INF:
					debut = c
				fin = c
			elif debut != Vector2.INF:
				_marquer_raffine(w, debut, fin, demi, exclus)
				debut = Vector2.INF
	var nb: int = _raffine.count(1)
	# altitudes : sol à 50 m d'origine (ses triangles) fondu vers la grille à 25 m ; les nœuds d'une maille
	# restée à 50 m ont un poids nul, donc le bord de la zone reste exactement sur le sol à 50 m
	var h0: PackedFloat32Array = _h.duplicate()
	for ci in range(raff_nz):
		for cj in range(_raff_nx):
			if _raffine[ci * _raff_nx + cj] != 1:
				continue
			for di in range(p + 1):
				for dj in range(p + 1):
					var i: int = ci * p + di
					var j: int = cj * p + dj
					var k: int = i * n + j
					var base: float = h0[k] if (di % p == 0 and dj % p == 0) else \
						_tri_sur(h0, ReliefDonnees.X_OUEST + j * _dx, ReliefDonnees.Z_NORD + i * _dz, p)
					_h[k] = lerpf(base, _h25[k], w[k])
	print("[Relief] maille 50 m : %d mailles redécoupées à 25 m autour des gares et sous les lignes (%d points de ligne), %.0f ms" % [nb, nb_l, (Time.get_ticks_usec() - t_us) / 1000.0])



## Poids de redécoupage (0..1) des nœuds autour du segment p0-p1 : plein jusqu'à `demi`, fondu sur RAFFINE_FONDU.
func _marquer_raffine(w: PackedFloat32Array, p0: Vector2, p1: Vector2, demi: float, exclus: Array) -> void:
	var n: int = ReliefDonnees.NX
	var nz: int = ReliefDonnees.NZ
	var r: float = demi + RAFFINE_FONDU
	var rz: int = (nz - 1) / _pas
	var j0: int = clampi(int((minf(p0.x, p1.x) - r - ReliefDonnees.X_OUEST) / _dx), 0, n - 1)
	var j1: int = clampi(int((maxf(p0.x, p1.x) + r - ReliefDonnees.X_OUEST) / _dx) + 1, 0, n - 1)
	var i0: int = clampi(int((minf(p0.y, p1.y) - r - ReliefDonnees.Z_NORD) / _dz), 0, nz - 1)
	var i1: int = clampi(int((maxf(p0.y, p1.y) + r - ReliefDonnees.Z_NORD) / _dz) + 1, 0, nz - 1)
	for i in range(i0, i1 + 1):
		for j in range(j0, j1 + 1):
			var q: Vector2 = Vector2(ReliefDonnees.X_OUEST + j * _dx, ReliefDonnees.Z_NORD + i * _dz)
			var t: float = clampf((q - p0).dot(p1 - p0) / maxf((p1 - p0).length_squared(), 1.0), 0.0, 1.0)
			var dist: float = q.distance_to(p0.lerp(p1, t)) - demi
			var poids: float = 1.0 - smoothstep(0.0, RAFFINE_FONDU, dist)
			if poids <= 0.0:
				continue
			var hors: bool = false
			for ex in exclus:
				if (ex as Rect2).has_point(q):
					hors = true
					break
			if not hors:
				w[i * n + j] = maxf(w[i * n + j], poids)
				for ci in range(maxi((i - 1) / _pas, 0), mini(i / _pas, rz - 1) + 1):
					for cj in range(maxi((j - 1) / _pas, 0), mini(j / _pas, _raff_nx - 1) + 1):
						_raffine[ci * _raff_nx + cj] = 1


func _tri_sur(grille: PackedFloat32Array, x: float, z: float, pas: int = 0) -> float:
	if pas <= 0:
		pas = _pas
	var lim_x: int = ReliefDonnees.NX - 1
	var lim_z: int = ReliefDonnees.NZ - 1
	var fx: float = clampf((x - ReliefDonnees.X_OUEST) / _dx, 0.0, lim_x - 0.001) / pas
	var fz: float = clampf((z - ReliefDonnees.Z_NORD) / _dz, 0.0, lim_z - 0.001) / pas
	var j0: int = int(fx) * pas
	var i0: int = int(fz) * pas
	var wx: float = fx - int(fx)
	var wz: float = fz - int(fz)
	var j1: int = mini(j0 + pas, lim_x)
	var i1: int = mini(i0 + pas, lim_z)
	var n: int = ReliefDonnees.NX
	var a: float = grille[i0 * n + j0]
	var b: float = grille[i0 * n + j1]
	var c: float = grille[i1 * n + j0]
	var d: float = grille[i1 * n + j1]
	# même découpe que les tuiles : (a, a+1, a+w) puis (a+1, a+w+1, a+w)
	if wx + wz <= 1.0:
		return a + (b - a) * wx + (c - a) * wz
	return d + (c - d) * (1.0 - wx) + (b - d) * (1.0 - wz)


## Déblai des gares de remontées (retour d'utilisateur, 02/11/2026 : « creuser la montagne en
## amont plutôt que relever l'aval ») : la gare était posée au plus haut du terrain sous
## son emprise, jusqu'à 18 m au-dessus du sol côté aval (médiane 2,9 m). On abaisse la
## grille sous l'emprise à DEBLAI_PART de la dénivelée, talus raide autour. Le sol
## affiché, la collision et le profil des lignes (lu sur hauteur_sol) suivent.
const DEBLAI_PART: float = 0.35
const DEBLAI_TALUS: float = 1.0        # hauteur par mètre, autour de l'emprise
## Couloir de sortie, devant le nez, dans l'axe de la ligne (retour d'essai PC/PWA du 01/12/2026 : « Tovière, au départ
## en bas, les cabines traînent par terre » — le talus de 1 m par mètre devant le nez montait plus vite que le câble :
## bas des cabines 0,1 à 0,3 m sous le sol sur les 10 premiers mètres) : sol au niveau du quai sur SORTIE_PLAT m, puis
## en pente douce, jusqu'à SORTIE_L m du nez ; sur la largeur de la voie et un peu plus. Télécabines seulement.
const SORTIE_PLAT: float = 8.0
const SORTIE_PENTE: float = 0.25
const SORTIE_L: float = 40.0
## (télécabines seulement : les cabines roulent en gare entre des quais surélevés, leur bas sous le niveau du quai ;
## dehors, le sol du couloir est d'autant plus bas)
const SORTIE_FOSSE: float = 1.2
## Funitel, gare du haut : le câble plonge dès le nez, le sol aussi (m du nez, m sous le quai) — à Pic Blanc et aux
## 3 Vallées, les cabines passaient 1 à 1,6 m sous la neige à 11 m du nez (retour d'utilisateur, 30/12/2026).
const SORTIE_LOIN: float = 26.0
const SORTIE_FOSSE_LOIN: float = 2.9
## … et, si le versant tombe déjà plus bas que cela à 18 m, le bord du remblai de la gare est rasé en gradins jusqu'à lui.
const SORTIE_BORDS: Array = [[13.0, 3.9], [17.0, 5.5]]
# bâtiments existants ; 3S : machinerie en fosse, gare posée à son niveau (creux de 10 m, PC 03/11/2026)
## Gares amont sans déblai : TKD du 3000, posée devant la bouche est du tunnel de la piste (RemonteesDomaine
## ._amont_impose) — son déblai creusait la bouche de 7 m (bench_tunnel_piste, 29/11/2026).


## Maille à 50 m : le déblai couvre des mailles entières, plus large qu'à 25 m (4 m de trop au pied de
## l'escalier de la terrasse). Les pièces des gares lisent une copie creusée comme à 25 m.
func _creuser_gares() -> void:
	if _pas > 1:
		var h_aff: PackedFloat32Array = _h
		var pas_aff: int = _pas
		_h = _h.duplicate()
		_pas = 1
		_creuser_gares_corps()
		_plafonner_grille()
		_h25 = _h
		_h = h_aff
		_pas = pas_aff
	_creuser_gares_corps()
	if _pas > 1 and not _h25.is_empty() and not "--sans-raffine" in OS.get_cmdline_user_args():
		_raffiner_gares()
	if FENETRE > 0.0 and _pas > 1 and not _h25.is_empty():
		_fenetre_initialiser()
	# (relief fin : il a son propre sol. Maille à 50 m : seule sa copie à 25 m est plafonnée, plus haut)
	if _pas == 1 and not ReliefFin.voulu(_cran_depart):
		_plafonner_grille()


## Gare d'un pulsé à un seul câble, bâtie par la station avec son terrain relevé et le niveau de son quai : ni déblai ni
## plate-forme du moteur. Le déblai général visait le sol au nez, souvent au-dessus d'une pente : 9,6 m sous le quai pour une
## gare en porte-à-faux, et la gare restait perchée sur une butte (31/12/2026).
func _sol_a_elle(cle: String, aval: bool) -> bool:
	var r: Dictionary = (DonneesStation.table("REGLAGES") as Dictionary).get(cle, {})
	var bout: String = "aval" if aval else "amont"
	return r.get("pulse") is Dictionary and bool((r["pulse"] as Dictionary).get("monocable", false)) \
		and String(r.get("gare_batie", "")) in ["les_deux", bout] and (r.get("quai_" + bout) is float or r.get("quai_" + bout) is int)


func _creuser_gares_corps() -> void:
	var liste: bool = "--liste-deblais" in OS.get_cmdline_user_args()
	var faits: Array = []
	var chantier: Array = []        # [clé, aval ?, nez, sens vers l'arrière, demi-largeur, longueur, fosse de sortie, famille]
	var interieur: Dictionary = {}
	for j in DonneesStation.table("JUMELAGES"):
		interieur[[j[0], false]] = true    # (tronçon bas : gare amont intermédiaire)
		interieur[[j[1], true]] = true
	for D in RemonteesDonnees.LIGNES:
		var cle: String = String(D["cle"])
		if cle not in DonneesStation.table("DEBLAI_NON"):
			var a: Vector2 = RemonteesDomaine.monde(float(D["aval"][0]), float(D["aval"][1]))
			var b: Vector2 = RemonteesDomaine.monde(float(D["amont"][0]), float(D["amont"][1]))
			if a.distance_to(b) < 10.0:
				continue
			var dirh: Vector2 = (b - a).normalized()
			a += dirh * float(DonneesStation.table("AVANCES_AVAL").get(cle, 0.0))
			b -= dirh * float(DonneesStation.table("RECULS_AMONT").get(cle, 0.0))
			var demi: float = float(D["voie"]) * 0.5 + 1.5
			var lg: float = LigneRemontee.l_gare_pour(String(D["famille"])) + 2.0
			for bout in [[true, a, -dirh], [false, b, dirh]]:
				if interieur.has([cle, bout[0]]) or _sur_replat(cle, bout[0]) or (not bool(bout[0]) and cle in DonneesStation.table("DEBLAI_NON_AMONT")):
					continue
				# gare accrochée au versant : son rabot suffit. Le déblai à 25 m éteignait le relevé au mètre (lidar) sur
				# deux mailles autour (fusion_relief, mailles « tenues ») — jusqu'au quai du train du Montenvers, 09/12/2026
				if "%s:%s" % [cle, "aval" if bool(bout[0]) else "amont"] in DonneesStation.table("GARES_ACCROCHEES"):
					continue
				if _sol_a_elle(cle, bool(bout[0])):
					continue
				chantier.append([cle, bool(bout[0]), bout[1], bout[2], demi, lg, SORTIE_FOSSE if _a_fosse(String(D["famille"])) else 0.0, String(D["famille"])])
	# (quai au relevé : niveaux visés par toutes les gares pris sur le relief d'origine, avant le premier déblai)
	var premier: bool = _quai_releve_voulu() and _viser_gares(chantier)
	for c in chantier:
		var cle_b: Array = [c[0], c[1]]
		var vise: Array = _vise0.get(cle_b, [])
		var voisines: Array = []
		if not vise.is_empty():
			for c2 in chantier:
				if int((_vise0[[c2[0], c2[1]]] as Array)[3]) == int(vise[3]) or (c2[2] as Vector2).distance_to(c[2]) > VOISINE_PORTEE:
					continue
				# (gares liées : même sol, le plus bas l'emporte comme avant)
				if not _liees(c, c2):
					voisines.append(c2)
				elif premier and float((_vise0[[c2[0], c2[1]]] as Array)[2]) < float(vise[2]) and (String(c2[7]).begins_with("perche") or String(c2[7]) == "cabine_tph"):
					# liée à un téléski ou à un téléphérique plus bas (sans pièce : posé sur celle de la gare) : la pièce
					# vise le sol tel qu'il est à son tour, comme avant — à son propre relevé, elle le soulevait (téléski
					# de Truche sous l'arrivée de Chaux, +1,5 m ; téléphérique de la Saulire, +0,8 m)
					_y_nez0[cle_b] = _hauteur_tri((c[2] as Vector2).x, (c[2] as Vector2).y)
		var fait: Array = _creuser_gare(c[2], c[3], c[4], c[5], c[6], float(_y_nez0.get(cle_b, NAN)), vise, voisines)
		if liste:
			faits.append([c[0], c[1], c[2], c[3], c[4], c[5], fait, voisines])
	_chantier0 = chantier
	if liste:
		_lister_deblais(faits)
	_araser_cretes()
	_poser_replats()
	_creuser_couloirs_cable()


## Replats communs à plusieurs gares (remarque d'utilisateur, iPad du 08/11/2026 : « le socle de la gare amont du 3S
## est complètement délirant et irréaliste, elle est posée au sol, c'est level avec l'arrivée de Fontaine Froide ») :
## sommet de Bellevarde, arrivées du 3S (2690 m) et de Fontaine Froide (2688,2 m) de plain-pied. Le relief y descendait
## de 2 à 6 m sous la gare du 3S (remblai blanc de 10 m de haut) et le déblai de Fontaine Froide l'avait mise à 2677 m.
## [[clé, aval ?, recul derrière la gare (m)]..., altitude du replat, demi-largeur ajoutée, raccord (m)]
## Gare aval du 3S (« le sol rentre à l'intérieur de la gare aval », 09/11/2026) : le relief y dépassait de 0,2 m la dalle,
## qui suit son altitude au nez de la gare (DEBLAI_NON : pas de déblai).


static func _bb_poly(poly: PackedVector2Array) -> Rect2:
	var bb: Rect2 = Rect2(poly[0], Vector2.ZERO)
	for v in poly:
		bb = bb.expand(v)
	return bb


func _y_replat(cle: String, aval: bool) -> float:
	for rp in DonneesStation.table("REPLATS"):
		for g in rp[0]:
			if String(g[0]) == cle and bool(g[1]) == aval:
				return float(rp[1])
	return NAN


func _sur_replat(cle: String, aval: bool) -> bool:
	for rp in DonneesStation.table("REPLATS"):
		for g in rp[0]:
			if String(g[0]) == cle and bool(g[1]) == aval:
				return true
	return false


## Paliers fins (pièce à 2 m) communs à des gares de plain-pied, quand l'une d'elles est au bord d'un à-pic : la
## grille de 25 m d'un replat (REPLATS) relevait la neige jusqu'à 50 m devant son nez. Le Fornet : arrivée du
## téléphérique et départ du Vallon (retour d'utilisateur, iPad du 13/11/2026 : « le TCD Vallon est au même niveau
## que le Fornet, ça passe tout seul sans monter » ; données : 2321,9 et 2324,8 m). Le relief mettait le quai du
## Fornet à 2316,6 m et celui du Vallon, sur son éperon, à 2322,9 m ; on y montait par un escalier.
## [[clé, aval ?, recul derrière la gare (m), à pic ?]..., altitude, demi-largeur ajoutée, raccord (m)]. À pic : le
## palier commence à un raccord derrière le nez, le terrain d'origine reste devant (les cabines en sortent).
## Arrivée du TCD Brévières et départ du TCD Boisses, dos à dos (retour d'utilisateur du 19/11/2026 : « un step de
## la mort entre la gare amont de Brévières et l'aval de Boisses alors que c'est level » ; données : 1772 et 1770 m) :
## le relief les mettait à 7,8 m d'écart, sur une rampe à 35 % ; palier commun au niveau du quai de Brévières (au niveau des
## Boisses, le dernier pylône de Brévières passait en creux : bench_profil_lignes).


## Gares de plain-pied (retour d'utilisateur du 16/11/2026 : « tes terrassements où on est super haut ; en vrai on
## arrive de plain-pied ») : la gare était posée au plus haut du terrain sous son quai et le reste comblé par un
## remblai de neige (jusqu'à 10 m aux Boisses, plus de 3 m sur une vingtaine de gares). Quand le terrain varie de plus
## de SEUIL_PLAIN_PIED sous l'emprise, une pièce fine le met à plat à mi-hauteur (autant de déblai que de remblai)
## sous toute la largeur du quai, l'aire d'attente, le débarquement et l'aire d'arrivée à pied (plus de rampe),
## raccordée à la pente sur 12 à 30 m. Gares voisines : une seule pièce.
## Pas pour : téléskis (pas de quai), téléphériques et Funival (bâtiments), replats et paliers communs, gares
## intermédiaires des lignes jumelées (une pièce pour les deux).
const SEUIL_PLAIN_PIED: float = 2.0
const SEUIL_TPH: float = 0.8           # sol au-dessus du niveau visé sous l'emprise d'un téléphérique : pièce à lui
const FONDU_TPH: float = 12.0
const SEUIL_REBORD: float = 0.6        # dévers sous une gare à partir duquel ses abords sont raccordés
const SEUIL_CREUX: float = 1.2          # terrain des abords (à 8 m) au-dessus de la gare
## Longueur de l'aire d'arrivée à pied, à plat, derrière le bout du quai (m).
const ACCES_PLAIN_PIED: float = 12.0


## Gares des trains d'une station (Cimes, trains.json), sans relief au mètre (pack HD absent) : terrasse au niveau du rail sous la voie, le quai et le
## bâtiment de chaque arrêt nommé, raccordée à la pente — « les bons trucs au bon niveau » (essai à l'écran du
## 09/12/2026, Montenvers : la gare était dans la pente, la voie sous la neige). Pièce fine, comme les gares de
## plain-pied des remontées.
const TERRASSE_LONG: float = 60.0      # m le long de la voie
const TERRASSE_LARGE: float = 32.0     # m en travers (voie, quai, bâtiment, abords)
const TERRASSE_RACCORD: float = 20.0
const CHEMIN_MAX: float = 200.0        # gare de remontée reliée à pied au plus à cette distance (m)
const CHEMIN_DEMI: float = 4.0
const CHEMIN_RACCORD: float = 15.0


func _amenagements_arrets_trains() -> Dictionary:
	if not ResourceLoader.exists("res://cimes/trains_donnees.gd"):
		return {}
	var td: GDScript = load("res://cimes/trains_donnees.gd")
	var n: int = 0
	for l in td.lire():
		var pts: PackedVector3Array = l["points"]
		for a in l["arrets"]:
			var d: float = float(a["d"])
			var cumul: float = 0.0
			for k in range(1, pts.size()):
				var pas: float = Vector2(pts[k].x - pts[k - 1].x, pts[k].z - pts[k - 1].z).length()
				if cumul + pas < d and k < pts.size() - 1:
					cumul += pas
					continue
				var q: Vector3 = pts[k - 1].lerp(pts[k], clampf((d - cumul) / maxf(pas, 0.001), 0.0, 1.0))
				var u: Vector2 = Vector2(pts[k].x - pts[k - 1].x, pts[k].z - pts[k - 1].z).normalized()
				var v: Vector2 = Vector2(-u.y, u.x)
				var c: Vector2 = Vector2(q.x, q.z)
				var poly: PackedVector2Array = PackedVector2Array([
					c - u * TERRASSE_LONG * 0.5 - v * TERRASSE_LARGE * 0.5, c + u * TERRASSE_LONG * 0.5 - v * TERRASSE_LARGE * 0.5,
					c + u * TERRASSE_LONG * 0.5 + v * TERRASSE_LARGE * 0.5, c - u * TERRASSE_LONG * 0.5 + v * TERRASSE_LARGE * 0.5])
				if Geometry2D.is_polygon_clockwise(poly):
					poly.reverse()
				# relief au mètre (lidar) sous la gare : le vrai terrain y est déjà, rien à terrasser (remarque d'utilisateur
				# du 09/12/2026 : « avec lidar si t'es au bon endroit t'as pas besoin de faire du remblai »)
				# (releve_ici, pas fine_ici : la gare accrochée voisine éteint fine_ici autour d'elle — Montenvers, 09/12/2026)
				if fin != null and fin.releve_ici(c.x, c.y):
					break
				var bb: Rect2 = _bb_poly(poly)
				if bb.position.x < ReliefDonnees.X_OUEST or bb.end.x > ReliefDonnees.X_EST \
						or bb.position.y < ReliefDonnees.Z_NORD or bb.end.y > ReliefDonnees.Z_SUD:
					break
				# (le tracé relevé est la plateforme ; la terrasse 5 cm dessous)
				var terrasse: Dictionary = {"rect": bb.grow(TERRASSE_RACCORD + 6.0), "plats": [[poly, q.y - 0.05, TERRASSE_RACCORD]], "masque": true}
				amenagements.append(terrasse)
				n += 1
				# chemin à pied vers une gare de remontée voisine (Montenvers → TC Mer de Glace, 09/12/2026 : « tellement
				# abrupt que j'y arrive pas ») : rampe continue du bord de la terrasse au quai de la gare
				for D in RemonteesDonnees.LIGNES:
					var prof: Array = D["profil"]
					for bout in [[D["aval"], 0.0], [D["amont"], float(prof[prof.size() - 1][1])]]:
						var g: Vector2 = RemonteesDomaine.monde(float(bout[0][0]), float(bout[0][1]))
						var dg: float = g.distance_to(c)
						if dg > CHEMIN_MAX:
							continue
						# quai de la gare : altitude des données (profil relatif à l'aval), sinon le relief
						var y_quai_g: float = float(D["altitude_aval"]) + float(bout[1]) if D.has("altitude_aval") else hauteur_ligne(g.x, g.y)
						if absf(y_quai_g - q.y) < 3.0:
							continue
						var vers: Vector2 = (g - c) / maxf(dg, 0.01)
						var bord: Vector2 = c + vers * minf(TERRASSE_LARGE * 0.5, dg * 0.5)
						var bas: Vector3 = Vector3(g.x, y_quai_g, g.y)
						# gare accrochée au versant (bâtiment en encorbellement, rien dessous) : la rampe part de derrière le
						# bâtiment, au niveau du quai — partie du nez, elle montait dans la gare et laissait le vide derrière
						# (TC Mer de Glace, retour d'essai du 13/12/2026 : « face à une falaise sans accès »)
						if "%s:%s" % [String(D["cle"]), "aval" if bout[0] == D["aval"] else "amont"] in DonneesStation.table("GARES_ACCROCHEES"):
							var pied: Vector2 = g - vers * minf(LigneRemontee.l_gare_pour(String(D["famille"])) + 2.0, dg * 0.5)
							bas = Vector3(pied.x, y_quai_g, pied.y)
						var haut: Vector3 = Vector3(bord.x, q.y - 0.05, bord.y)
						if bas.y > haut.y:
							var t: Vector3 = bas
							bas = haut
							haut = t
						var rr: Rect2 = Rect2(g, Vector2.ZERO).expand(bord).grow(CHEMIN_DEMI + CHEMIN_RACCORD + 6.0)
						# (dans la pièce de la gare quand elle en a une : une seule pièce compte en un point, la première)
						var hote: Dictionary = {}
						for am0 in amenagements:
							if ((am0 as Dictionary)["rect"] as Rect2).has_point(g):
								hote = am0
								break
						# (la pièce de la gare, posée avant, s'étend alors jusqu'à l'arrêt et y cachait la terrasse du train :
						# le relief d'origine y remontait 1,7 m au-dessus de la voie, Montenvers, 13/12/2026 — la terrasse
						# est reprise dans cette pièce ; sans pièce de gare, la rampe va dans celle de la terrasse)
						if hote.is_empty() or hote == terrasse:
							hote = terrasse
						else:
							if not hote.has("plats"):
								hote["plats"] = []
							if not (terrasse["plats"][0] in (hote["plats"] as Array)):
								(hote["plats"] as Array).append(terrasse["plats"][0])
							hote["rect"] = (hote["rect"] as Rect2).merge(terrasse["rect"])
						if not hote.has("rampes"):
							hote["rampes"] = []
						# (« chemin » : à pied, il traverse la trace damée d'un TKD à son niveau — CouloirsTkd)
						(hote["rampes"] as Array).append([bas, haut, CHEMIN_DEMI, CHEMIN_RACCORD, "chemin"])
						hote["rect"] = (hote["rect"] as Rect2).merge(rr)
						print("[Relief] chemin gare de train → %s : %.0f m, %.1f m de dénivelé" % [String(D["cle"]), dg, absf(bas.y - haut.y)])
				break
	if n > 0:
		print("[Relief] terrasses des gares de train : %d" % n)
	return {}


const FONDU_CRETE: float = 14.0         # m, raccord du replat au versant — ESTIMÉ (photos : talus raide au bord)


## Gare à demi enterrée avec son garage (table GARAGES, clé « terrain ») : le sol relevé autour d'elle — terrasse sur le toit,
## piste devant la façade — remplace le replat des gares de plain-pied.
func _plats_garages(hors: Dictionary, cands: Array) -> void:
	var t: Dictionary = DonneesStation.table("GARAGES")
	for D in RemonteesDonnees.LIGNES:
		var cle: String = String(D["cle"])
		for bout in t.get(cle, {}):
			var aval: bool = bout == "aval"
			var fi: Dictionary = t[cle][bout]
			if not fi.has("terrain"):
				continue
			hors[[cle, aval]] = true
			var a: Vector2 = RemonteesDomaine.monde(float(D["aval"][0]), float(D["aval"][1]))
			var b: Vector2 = RemonteesDomaine.monde(float(D["amont"][0]), float(D["amont"][1]))
			var u: Vector2 = (b - a).normalized()
			var o: Vector2 = a + u * float(DonneesStation.table("AVANCES_AVAL").get(cle, 0.0)) if aval else b - u * float(DonneesStation.table("RECULS_AMONT").get(cle, 0.0))
			var vers: Vector2 = -u if aval else u
			var lat: Vector2 = Vector2(-vers.y, vers.x)
			for p in fi["terrain"]:                # [altitude, raccord, x0, d0, x1, d1]
				var poly: PackedVector2Array = PackedVector2Array([o + lat * float(p[2]) + vers * float(p[3]), o + lat * float(p[4]) + vers * float(p[3]),
					o + lat * float(p[4]) + vers * float(p[5]), o + lat * float(p[2]) + vers * float(p[5])])
				var bb: Rect2 = _bb_poly(poly).grow(float(p[1]) + 6.0)
				cands.append({"rect": bb, "plat": [poly, float(p[0]), float(p[1])], "seul": true, "y_gare": float(p[0]), "replat": false, "rabot": [],
					"r_seule": bb, "emprise": PackedVector2Array(), "point": o, "nom": "%-26s %-5s garage enterré, sol à %.1f m" % [cle, bout, p[0]]})


func _amenagements_gares_plain_pied() -> Dictionary:
	var hors: Dictionary = {}
	# gare intermédiaire de deux lignes jumelées : une seule pièce, sous les deux gares dos à dos
	var double: Dictionary = {}
	for j in DonneesStation.table("JUMELAGES"):
		double[[j[0], false]] = true
		hors[[j[1], true]] = true
	for pl in DonneesStation.table("PALIERS"):
		for g in pl[0]:
			hors[[String(g[0]), bool(g[1])]] = true
	var liste: bool = "--liste-plain-pied" in OS.get_cmdline_user_args()
	var cands: Array = []           # {rect, plat, seul} : `seul` faux = posée seulement si une voisine l'atteint
	_plats_garages(hors, cands)
	for D in RemonteesDonnees.LIGNES:
		var cle: String = String(D["cle"])
		var fam: String = String(D["famille"])
		if fam == "cabine_tph":
			# (quai au relevé : le téléphérique garde son niveau visé sous son emprise — plat tenu, que ceux des voisines
			# n'entament pas ; pièce à lui seulement quand le sol des voisines y dépasse ce niveau)
			for c in _chantier0:
				if String(c[0]) != cle or hors.has([cle, bool(c[1])]) or not _vise0.has([cle, bool(c[1])]):
					continue
				# (liée à une voisine : même sol qu'elle, comme avant)
				if _chantier0.any(func(c2: Array) -> bool: return c2 != c and (c2[2] as Vector2).distance_to(c[2]) < VOISINE_PORTEE and _liees(c, c2)):
					continue
				var poly_t: PackedVector2Array = _poly_emprise(c)
				var bb_t: Rect2 = _bb_poly(poly_t)
				var e_t: Vector2 = _sol_emprise(c[2], c[3], c[4], c[5])
				var v_t: Array = _vise0[[cle, bool(c[1])]]
				var y_v: float = float(v_t[2]) - 0.3
				if float(v_t[1]) - float(v_t[0]) < 1.0 or e_t.y - y_v <= SEUIL_TPH:
					y_v = e_t.y                # (au plus haut du sol sous l'emprise, comme RemonteesDomaine la pose sans pièce)
				cands.append({"rect": bb_t.grow(FONDU_TPH + 6.0), "plat": [poly_t, y_v, FONDU_TPH], "seul": e_t.y - y_v > SEUIL_TPH, "y_gare": e_t.y,
					"replat": false, "rabot": [], "r_seule": bb_t.grow(FONDU_TPH + 6.0), "tient": true,
					"nom": "%-26s %-5s sol %.1f à %.1f m → %.1f (téléphérique), raccord %.0f m" % [cle, "aval" if bool(c[1]) else "amont", e_t.x, e_t.y, y_v, FONDU_TPH]})
			continue
		if fam.begins_with("perche") or fam == "cabine_funi":
			continue
		var a: Vector2 = RemonteesDomaine.monde(float(D["aval"][0]), float(D["aval"][1]))
		var b: Vector2 = RemonteesDomaine.monde(float(D["amont"][0]), float(D["amont"][1]))
		if a.distance_to(b) < 10.0:
			continue
		var u: Vector2 = (b - a).normalized()
		var lat: Vector2 = Vector2(-u.y, u.x)
		a += u * float(DonneesStation.table("AVANCES_AVAL").get(cle, 0.0))
		b -= u * float(DonneesStation.table("RECULS_AMONT").get(cle, 0.0))
		# toute la largeur du quai et de ses talus (quai : voie / 2 + 5 m, plus le contour extérieur du double
		# embarquement), et derrière, l'aire d'arrivée à pied côté portillons : à voie / 2 + 4 m et l_gare + 10 m, les
		# bords du quai et la rampe d'accès des télésièges (jusqu'à 40 m) sortaient de la pièce, sur des remblais de
		# 2 à 7 m (retour d'utilisateur : « tes terrassements où on est super haut ; en vrai on arrive de plain-pied »)
		var jum: bool = false
		for jg in DonneesStation.table("JUMELAGES"):
			jum = jum or cle in jg
		var hl: float = float(D["voie"]) * 0.5 + 8.0 + (LigneRemontee.DECAL_CONTOUR if jum else 0.0)
		var t0: float = -6.0
		var lgg: float = LigneRemontee.l_gare_pour(fam)
		var bq: float = lgg + float(D["voie"]) * 0.25 + 8.25          # bout du quai (RemonteesDomaine, rampes)
		var t1: float = maxf(lgg + 10.0, bq + ACCES_PLAIN_PIED)
		var hln: float = float(D["voie"]) * 0.5 + 4.0                # emprise de la gare seule
		var t1n: float = lgg + 10.0
		# télésiège qui passe une crête : replat du sommet, comme une gare de plain-pied
		var rs: Array = LigneRemontee.TelesiegeCrete.replat(D, a, b, _hauteur_tri)
		if not rs.is_empty():
			var bb_s: Rect2 = _bb_poly(rs[0]).grow(FONDU_CRETE + 6.0)
			cands.append({"rect": bb_s, "plat": [rs[0], rs[1], FONDU_CRETE], "seul": true, "y_gare": rs[1], "replat": true, "rabot": [], "r_seule": bb_s,
				"emprise": PackedVector2Array(), "point": rs[2], "nom": "%-26s sommet → %.1f m, raccord %.0f m" % [cle, rs[1], FONDU_CRETE]})
		for aval in [true, false]:
			if hors.has([cle, aval]) or _sol_a_elle(cle, aval):
				continue
			var o: Vector2 = a if aval else b
			var vers: Vector2 = -u if aval else u
			var mn: float = INF
			var mx: float = -INF
			var t0g: float = -t1 if double.has([cle, aval]) else t0
			# niveau mesuré sous l'emprise de la gare seule (quai, poulie) : la mettre à plat sur l'aire d'arrivée suffit à
			# supprimer la rampe ; l'abaisser vers cette aire raidissait la sortie du câble (Cugnai aval, 19,5°) et changeait
			# le sens de déviation de pylônes voisins (bench_profil_lignes)
			var t0n: float = -t1n if double.has([cle, aval]) else t0
			var t: float = t0n
			while t <= t1n:
				for kx in range(-2, 3):
					var q: Vector2 = o + vers * t + lat * (hln * kx * 0.5)
					var h: float = _hauteur_tri(q.x, q.y)
					mn = minf(mn, h)
					mx = maxf(mx, h)
				t += 3.0
			# à mi-hauteur (autant de déblai que de remblai) ; gares sans déblai (DEBLAI_NON) : au plus haut, comme avant
			var y_plat: float = (mn + mx) * 0.5
			# gare sur un replat (sommet de Bellevarde) : à son niveau, posée seulement si une voisine l'atteint, pour
			# que le raccord de celle-ci ne creuse pas le replat (Olympique : 1,8 m de remblai sinon)
			var y_rp: float = _y_replat(cle, aval)
			var denivelee: float = mx - mn
			var seul: bool = denivelee >= SEUIL_PLAIN_PIED and cle not in DonneesStation.table("DEBLAI_NON") and is_nan(y_rp)
			if not is_nan(y_rp):
				y_plat = y_rp
			elif _y_nez0.has([cle, aval]) and denivelee >= SEUIL_PLAIN_PIED and not double.has([cle, aval]):
				y_plat = clampf(float(_y_nez0[[cle, aval]]), minf(y_plat, mx - TERRASSE_MAX), maxf(y_plat, mn + TERRASSE_MAX))
			elif cle in DonneesStation.table("DEBLAI_NON"):
				y_plat = mx
			elif denivelee < SEUIL_PLAIN_PIED:
				# gare en creux (retour d'utilisateur du 16/11/2026 : « le bas de l'Aiguille Percée m'a l'air sous
				# terre ») : sol presque plat sous la gare, mais terrain plus haut autour (versant en travers, déblai de
				# la grille) — la gare garde son niveau, les abords sont raccordés en pente douce
				var haut: float = -INF
				var ta: float = t0n - 8.0
				while ta <= t1n + 8.0:
					for sx in [-1.0, 1.0]:
						var qa: Vector2 = o + vers * ta + lat * (sx * (hln + 8.0))
						haut = maxf(haut, _hauteur_tri(qa.x, qa.y))
					ta += 4.0
				for kx2 in range(-2, 3):
					for tb in [t0n - 8.0, t1n + 8.0]:
						var qb: Vector2 = o + vers * tb + lat * ((hln + 8.0) * kx2 * 0.5)
						haut = maxf(haut, _hauteur_tri(qb.x, qb.y))
				y_plat = mx
				if haut - mx >= SEUIL_CREUX:
					seul = true
					denivelee = haut - mx
				elif denivelee >= SEUIL_REBORD:
					# sol en léger dévers sous la gare (bas de l'Aiguille Percée, tour des gares du 16/11/2026 : gare
					# sur un plateau au rebord franc d'un mètre) : la gare garde son niveau, le terrain monte jusqu'à
					# elle et se raccorde en pente douce
					seul = true
			# raccord en racine de la dénivelée : courbure bornée (à 1,5 fois la dénivelée, un raccord de 10 m pour 5 m
			# de haut laissait 6 cm entre le sol affiché et la collision, au pas de 2 m — bench_ski)
			var fondu: float = clampf(8.5 * sqrt(maxf(denivelee, 0.0)), 12.0, 30.0)
			var poly: PackedVector2Array = PackedVector2Array([o + vers * t0g - lat * hl, o + vers * t0g + lat * hl,
				o + vers * t1 + lat * hl, o + vers * t1 - lat * hl])
			var bb: Rect2 = Rect2(poly[0], Vector2.ZERO)
			for v in poly:
				bb = bb.expand(v)
			# niveau de la gare telle que RemonteesDomaine la pose sans pièce : au plus haut du sol des lignes sous le quai
			var y_gare: float = -INF
			var tg: float = -2.0
			while tg <= lgg + 2.0:
				for xg in [-1.0, 0.0, 1.0]:
					var qg: Vector2 = o + vers * tg + lat * (xg * (float(D["voie"]) * 0.5 + 1.5))
					y_gare = maxf(y_gare, hauteur_ligne(qg.x, qg.y))
				tg += 3.0
			# rectangle de la pièce de la gare seule (règle d'origine : emprise de la gare, premier arrivé)
			# gare accrochée au versant (TC Mer de Glace au Montenvers, vue aérienne d'utilisateur du 09/12/2026 :
			# plateforme en encorbellement) : ni plat ni remblai ; seul le terrain au-dessus du quai est rasé sous le
			# bâtiment, la pente reste en dessous
			if "%s:%s" % [cle, "aval" if aval else "amont"] in DonneesStation.table("GARES_ACCROCHEES"):
				var prof_a: Array = D["profil"]
				var y_q: float = float(D.get("altitude_aval", y_gare)) + (0.0 if aval else float(prof_a[prof_a.size() - 1][1]))
				# (quai imposé par la station : le terrain est rasé à ce niveau, pas à celui du profil relevé)
				var q_imp: Variant = (DonneesStation.table("REGLAGES") as Dictionary).get(cle, {}).get("quai_aval" if aval else "quai_amont")
				if q_imp is float:
					y_q = q_imp
				var emprise: PackedVector2Array = PackedVector2Array([o + vers * t0n - lat * hln, o + vers * t1n - lat * hln,
					o + vers * t1n + lat * hln, o + vers * t0n + lat * hln])
				if Geometry2D.is_polygon_clockwise(emprise):
					emprise.reverse()
				amenagements.append({"rect": _bb_poly(emprise).grow(12.0), "rabots": [[emprise, y_q - 0.3, 6.0]], "masque": true})
				print("[Relief] gare accrochée : %s %s à %.1f m" % [cle, "aval" if aval else "amont", y_q])
				continue
			var pn: Rect2 = Rect2(o + vers * t0n, Vector2.ZERO).expand(o + vers * t0n + lat * hln).expand(o + vers * t0n - lat * hln) 				.expand(o + vers * t1n + lat * hln).expand(o + vers * t1n - lat * hln)
			# télécabines : couloir de sortie rasé sous le quai devant le nez (voir SORTIE_FOSSE)
			var rabot: Array = []
			var rabot2: Array = []
			if _a_fosse(fam):
				var hs: float = float(D["voie"]) * 0.5 + 1.5
				rabot = [PackedVector2Array([o - vers * 0.5 - lat * hs, o - vers * 0.5 + lat * hs,
					o - vers * (SORTIE_PLAT + 2.0) + lat * hs, o - vers * (SORTIE_PLAT + 2.0) - lat * hs]),
					y_plat - SORTIE_FOSSE, 6.0]
				if fam == "cabine_funitel" and not aval:
					rabot2 = _rabot_loin(o, vers, lat, hs, y_plat)
			cands.append({"rect": bb.grow(fondu + 6.0), "plat": [poly, y_plat, fondu], "seul": seul, "y_gare": y_gare, "replat": not is_nan(y_rp), "rabot": rabot, "rabot2": rabot2,
				"r_seule": pn.grow(fondu + 6.0),
				"emprise": _poly_emprise([cle, aval, o, vers, float(D["voie"]) * 0.5 + 1.5, lgg + 2.0]) if _vise0.has([cle, aval]) and is_nan(y_rp) else PackedVector2Array(),
				"point": o,
				"nom": "%-26s %-5s sol %.1f à %.1f m → %.1f, raccord %.0f m" % [cle, "aval" if aval else "amont", mn, mx, y_plat, fondu]})
	# gares dont les emprises se recouvrent en plan (quai au relevé) : une seule plate-forme, un seul niveau de pièce,
	# la moyenne des leurs. Avec deux niveaux, la plate-forme de l'une couvrait le quai de l'autre (télésiège des
	# 3 Vallées, à 21 m et 26° du funitel voisin, 1,6 m au-dessus du plancher de ses cabines : on ne pouvait pas y
	# embarquer — banc_station)
	var g_emp: Array = range(cands.size())
	for i in range(cands.size()):
		if (cands[i].get("emprise", PackedVector2Array()) as PackedVector2Array).is_empty():
			continue
		for j in range(i):
			if (cands[j].get("emprise", PackedVector2Array()) as PackedVector2Array).is_empty() or g_emp[i] == g_emp[j]:
				continue
			# (pas les gares au même point : déjà posées au plus haut de leurs deux plats, comme avant)
			if (cands[i]["rect"] as Rect2).intersects(cands[j]["rect"]) and (cands[i]["point"] as Vector2).distance_to(cands[j]["point"]) > MEME_POINT \
					and not Geometry2D.intersect_polygons(cands[i]["emprise"], cands[j]["emprise"]).is_empty():
				var g_i: int = g_emp[i]
				for k in range(cands.size()):
					if g_emp[k] == g_i:
						g_emp[k] = g_emp[j]
	var y_groupe: Dictionary = {}
	for i in range(cands.size()):
		var yg: Array = y_groupe.get(g_emp[i], [0.0, 0])
		y_groupe[g_emp[i]] = [float(yg[0]) + float(cands[i]["plat"][1]), int(yg[1]) + 1]
	for i in range(cands.size()):
		var c: Dictionary = cands[i]
		if int(y_groupe[g_emp[i]][1]) > 1:
			c["plat"][1] = float(y_groupe[g_emp[i]][0]) / float(y_groupe[g_emp[i]][1])
			if not (c["rabot"] as Array).is_empty():
				c["rabot"][1] = float(c["plat"][1]) - SORTIE_FOSSE
				for rl in c.get("rabot2", []):
					rl[1] = float(c["plat"][1]) - float(rl[3])
	# pas sur un aménagement déjà posé (palier du Fornet à côté du départ des Pyramides : le socle du Vallon se
	# retrouvait à nu, 35 bords ouverts à bench_garde_fous)
	var deja: Array = amenagements.duplicate()
	# gares qui avaient déjà leur pièce seules (premier arrivé, sans recouvrement) : à mi-hauteur. Les autres (sur un
	# aménagement, sur une voisine) gardent le niveau où RemonteesDomaine les posait, et c'est le terrain qui monte
	# jusqu'au quai : les câbles ne bougent pas (abaissées à mi-hauteur, Tufs, Marais, Pyramides changeaient le sens
	# de déviation de pylônes voisins — bench_profil_lignes)
	var seules: Array = []
	for c in cands:
		var accepte: bool = bool(c["seul"])
		if accepte:
			for am0 in deja:
				if ((am0 as Dictionary)["rect"] as Rect2).grow(GRANDI_PIECE).intersects(c["r_seule"]):
					accepte = false
					break
		if accepte:
			for r0 in seules:
				if (r0 as Rect2).grow(GRANDI_PIECE).intersects(c["r_seule"]):
					accepte = false
					break
		if accepte:
			seules.append(c["r_seule"])
		c["seule"] = accepte
	var ecartees: Array = []        # emprises (rectangle du plat) des gares laissées comme avant
	# ni sur le haut du Funival, aménagé plus tard en jeu par la ligne elle-même (salle rasée, bâtiment : 7 bords
	# ouverts à bench_garde_fous quand la pièce commune du sommet de Bellevarde l'atteignait)
	for D2 in RemonteesDonnees.LIGNES:
		# (pas un funiculaire tout souterrain : rien de lui ne touche le relief au-dessus de sa gare amont)
		if String(D2["famille"]) == "cabine_funi" and not bool(LigneRemontee.reglages_de(String(D2["cle"])).get("souterrain", false)):
			var bf: Vector2 = RemonteesDomaine.monde(float(D2["amont"][0]), float(D2["amont"][1]))
			cands = cands.filter(func(c: Dictionary) -> bool:
				var hors_funi: bool = not Rect2(bf - Vector2.ONE * 75.0, Vector2.ONE * 150.0).grow(GRANDI_PIECE).intersects(c["rect"])
				if not hors_funi:
					ecartees.append(_bb_poly(c["plat"][0]))
					if liste and bool(c["seul"]):
						print("PLAIN_PIED_NON %s : sur le haut du Funival" % c["nom"])
				return hors_funi)
	# … sauf sur un aménagement fait seulement de plats (palier du Fornet et départ des Pyramides, 6,8 m de remblai) :
	# la gare y ajoute le sien, mêlé comme entre gares voisines
	for c in cands:
		if not bool(c["seul"]):
			continue
		var touche: Array = deja.filter(func(am0: Dictionary) -> bool: return (am0["rect"] as Rect2).grow(GRANDI_PIECE).intersects(c["rect"]))
		if touche.size() != 1 or not (touche[0] as Dictionary).has("plats") or not (touche[0] as Dictionary).keys().all(func(k2) -> bool: return k2 in ["rect", "plats", "rabots", "masque", "melange"]):
			continue
		var am1: Dictionary = touche[0]
		var r1: Rect2 = (am1["rect"] as Rect2).merge(c["rect"])
		if deja.any(func(am0: Dictionary) -> bool: return am0 != am1 and (am0["rect"] as Rect2).grow(GRANDI_PIECE).intersects(r1)):
			continue
		am1["rect"] = r1
		(am1["plats"] as Array).append(c["plat"])
		if not (c["rabot"] as Array).is_empty():
			am1["rabots"] = (am1.get("rabots", []) as Array) + _rabots(c)
		am1["melange"] = true
		c["fondue"] = true
		gares_plain_pied += 1
		if liste:
			print("PLAIN_PIED %s, mêlée à l'aménagement voisin" % c["nom"])
	cands = cands.filter(func(c: Dictionary) -> bool:
		if c.has("fondue"):
			return false
		for am0 in deja:
			if ((am0 as Dictionary)["rect"] as Rect2).grow(GRANDI_PIECE).intersects(c["rect"]):
				ecartees.append(_bb_poly(c["plat"][0]))
				if liste and bool(c["seul"]):
					print("PLAIN_PIED_NON %s : sur un autre aménagement" % c["nom"])
				return false
		return true)
	# ni sur l'emprise d'une gare écartée : son raccord la mettait en remblai (Marmottes amont, 2,2 m, à côté du groupe
	# du sommet de Bellevarde)
	cands = cands.filter(func(c: Dictionary) -> bool:
		for re in ecartees:
			if (re as Rect2).grow(2.0).intersects(c["rect"]):
				if liste and bool(c["seul"]):
					print("PLAIN_PIED_NON %s : touche une gare écartée" % c["nom"])
				return false
		return true)
	# gares voisines (sommet de Bellevarde, Marais et Leissières…) : une seule pièce, un plat par gare, mêlés
	# par l'inverse de la distance (chaque quai reste à son niveau) ; avant, la première posée gardait sa pièce et
	# les autres restaient sur leur remblai, et une voisine sans pièce voyait son sol bouger sous le raccord
	var grp: Array = range(cands.size())
	var racine := func(i: int) -> int:
		while grp[i] != i:
			i = grp[i]
		return i
	for i in range(cands.size()):
		for j in range(i + 1, cands.size()):
			if (cands[i]["rect"] as Rect2).grow(GRANDI_PIECE).intersects(cands[j]["rect"]):
				grp[racine.call(j)] = racine.call(i)
	var groupes: Dictionary = {}
	for i in range(cands.size()):
		var k: int = racine.call(i)
		if not groupes.has(k):
			groupes[k] = []
		groupes[k].append(cands[i])
	var n_pieces: int = 0
	for k in groupes:
		var membres: Array = groupes[k]
		if not membres.any(func(c: Dictionary) -> bool: return bool(c["seul"])):
			continue
		if liste:
			for c in membres:
				print("PLAIN_PIED %s%s" % [c["nom"], "" if membres.size() == 1 else " (groupe de %d)" % membres.size()])
		if membres.size() == 1:
			var am_s: Dictionary = {"rect": membres[0]["rect"], "plats": [membres[0]["plat"]], "masque": true}
			if not (membres[0]["rabot"] as Array).is_empty():
				am_s["rabots"] = _rabots(membres[0])       # (clé absente sinon : elle empêche les fusions de pièces)
			amenagements.append(am_s)
			gares_plain_pied += 1
			n_pieces += 1
			continue
		# plats qui se recouvrent (gares dos à dos : Brévières amont et Boisses aval, 7,8 m d'écart) : celui de la gare qui
		# avait déjà sa pièce reste entier, l'autre est rogné ; mêlés, les deux quais restaient sur 4 m de remblai, et au
		# même niveau, le câble de l'une changeait de profil (bench_profil_lignes)
		for i in range(membres.size()):
			if not bool(membres[i]["seule"]) and not membres[i].has("tient"):
				continue
			for j in range(membres.size()):
				if i == j or membres[j].has("tient") or (bool(membres[j]["seule"]) and not membres[i].has("tient")):
					continue
				var pj: PackedVector2Array = membres[j]["plat"][0]
				if Geometry2D.intersect_polygons(membres[i]["plat"][0], pj).is_empty():
					continue
				var reste: Array = Geometry2D.clip_polygons(pj, membres[i]["plat"][0])
				var meilleur: PackedVector2Array = PackedVector2Array()
				var aire: float = 0.0
				for rp in reste:
					if Geometry2D.is_polygon_clockwise(rp):
						continue
					var bbr: Rect2 = _bb_poly(rp)
					if bbr.get_area() > aire:
						aire = bbr.get_area()
						meilleur = rp
				if not meilleur.is_empty():
					membres[j]["plat"][0] = meilleur
		var r_g: Rect2 = membres[0]["rect"]
		var plats: Array = []
		for c in membres:
			r_g = r_g.merge(c["rect"])
			plats.append(c["plat"])
		var libre: bool = true
		for am0 in deja:
			if ((am0 as Dictionary)["rect"] as Rect2).grow(GRANDI_PIECE).intersects(r_g):
				libre = false
		if not libre:
			# (rectangle commun sur un autre aménagement : comme avant, la première gare garde sa pièce)
			var poses: Array = []
			for c in membres:
				if not bool(c["seul"]) or poses.any(func(r0: Rect2) -> bool: return r0.grow(GRANDI_PIECE).intersects(c["rect"])):
					continue
				poses.append(c["rect"])
				var am_c: Dictionary = {"rect": c["rect"], "plats": [c["plat"]], "masque": true}
				if not (c["rabot"] as Array).is_empty():
					am_c["rabots"] = _rabots(c)
				amenagements.append(am_c)
				gares_plain_pied += 1
				n_pieces += 1
			continue
		var rabots_g: Array = []
		for c in membres:
			if not (c["rabot"] as Array).is_empty():
				rabots_g.append_array(_rabots(c))
		var am_g: Dictionary = {"rect": r_g, "plats": plats, "masque": true, "melange": true}
		if not rabots_g.is_empty():
			am_g["rabots"] = rabots_g
		amenagements.append(am_g)
		gares_plain_pied += membres.size()
		n_pieces += 1
		pieces_groupees += 1
	print("[Relief] gares de plain-pied : %d gares, %d pièces (%d groupées)" % [gares_plain_pied, n_pieces, pieces_groupees])
	return {}


## Le relief d'un palier est aplani SOUS_PALIER m sous le niveau de ses gares : au niveau exact du quai, relief et
## dalles (caillebotis, quai, bandeau) étaient confondus sur des mètres carrés et se disputaient l'affichage
## (banc_sols_gares). Les gares gardent l'altitude de la table (RemonteesDomaine la lit par niveau_palier).
const SOUS_PALIER: float = 0.06


## Altitude du palier commun (table PALIERS) où la gare est posée ; NAN si elle n'est sur aucun.
static func niveau_palier(cle: String, aval: bool) -> float:
	for pl in DonneesStation.table("PALIERS"):
		for g in pl[0]:
			if String(g[0]) == cle and bool(g[1]) == aval:
				return float(pl[1])
	return NAN


## La gare est-elle sur un palier commun (table PALIERS) ?
static func sur_palier(cle: String, aval: bool) -> bool:
	return not is_nan(niveau_palier(cle, aval))


func _amenagement_palier(k: int) -> Dictionary:
	var pl: Array = DonneesStation.table("PALIERS")[k]
	var y: float = float(pl[1])
	var fondu: float = float(pl[3])
	var coins: PackedVector2Array = PackedVector2Array()
	var rabots: Array = []
	for g in pl[0]:
		for D in RemonteesDonnees.LIGNES:
			if String(D["cle"]) != String(g[0]):
				continue
			var a: Vector2 = RemonteesDomaine.monde(float(D["aval"][0]), float(D["aval"][1]))
			var b: Vector2 = RemonteesDomaine.monde(float(D["amont"][0]), float(D["amont"][1]))
			var u: Vector2 = (b - a).normalized()
			var lat: Vector2 = Vector2(-u.y, u.x)
			# (gares avancées ou reculées sur leur axe : le Vallon, 42 m)
			var o: Vector2 = a + u * float(DonneesStation.table("AVANCES_AVAL").get(String(g[0]), 0.0)) if bool(g[1]) \
					else b - u * float(DonneesStation.table("RECULS_AMONT").get(String(g[0]), 0.0))
			var vers: Vector2 = -u if bool(g[1]) else u          # vers l'arrière de la gare
			var t0: float = fondu if bool(g[3]) else -8.0
			var t1: float = LigneRemontee.l_gare_pour(String(D["famille"])) + 2.0 + float(g[2])
			var hl: float = float(D["voie"]) * 0.5 + float(pl[2])
			if String(D["famille"]) == "cabine_funitel":
				# (tronçons en jumelage : le nez y est reculé, comme RemonteesDomaine pose la ligne)
				for j in DonneesStation.table("JUMELAGES"):
					if String(j[1]) == String(g[0]) and bool(g[1]):
						o += u * (LigneRemontee.L_GARE + 7.0)
					elif String(j[0]) == String(g[0]) and not bool(g[1]):
						o -= u * (LigneRemontee.L_GARE + (0.0 if (j as Array).size() > 2 and String(j[2]) == "continu" else LigneRemontee.ALLONGE_BAS) + 7.0)
				var hs: float = float(D["voie"]) * 0.5 + 1.5
				rabots.append([PackedVector2Array([o - vers * 0.5 - lat * hs, o - vers * 0.5 + lat * hs,
					o - vers * (SORTIE_PLAT + 2.0) + lat * hs, o - vers * (SORTIE_PLAT + 2.0) - lat * hs]), y - SORTIE_FOSSE, 6.0])
				if not bool(g[1]):
					rabots.append_array(_rabot_loin(o, vers, lat, hs, y))
			for t in [t0, t1]:
				for sx in [-1.0, 1.0]:
					coins.append(o + vers * t + lat * (sx * hl))
	if coins.size() < 3:
		return {}
	var poly: PackedVector2Array = Geometry2D.convex_hull(coins)
	var bb: Rect2 = Rect2(poly[0], Vector2.ZERO)
	for v in poly:
		bb = bb.expand(v)
	var am: Dictionary = {"rect": bb.grow(fondu + 6.0), "plats": [[poly, y - SOUS_PALIER, fondu]]}
	if not rabots.is_empty():
		am["rabots"] = rabots                    # (clé absente sinon : elle empêche les fusions de pièces)
	return am


## Terrain mis au niveau du replat sous l'emprise de chaque gare (remblai comme déblai), raccord doux autour.
func _poser_replats() -> void:
	for rp in DonneesStation.table("REPLATS"):
		var rects: Array = []        # [centre, axe, demi-longueur, demi-largeur]
		for g in rp[0]:
			for D in RemonteesDonnees.LIGNES:
				if String(D["cle"]) != String(g[0]):
					continue
				var a: Vector2 = RemonteesDomaine.monde(float(D["aval"][0]), float(D["aval"][1]))
				var b: Vector2 = RemonteesDomaine.monde(float(D["amont"][0]), float(D["amont"][1]))
				var u: Vector2 = (b - a).normalized()
				var o: Vector2 = a if bool(g[1]) else b
				var vers: Vector2 = -u if bool(g[1]) else u          # vers l'arrière de la gare
				var lg: float = LigneRemontee.l_gare_pour(String(D["famille"])) + 2.0
				var arr: float = float(g[2])
				var devant: float = 8.0                            # (devant le quai : la maille de 25 m y mêlait la pente)
				var c: Vector2 = o + vers * ((lg + arr - devant) * 0.5)
				rects.append([c, u, (lg + arr + devant) * 0.5, float(D["voie"]) * 0.5 + float(rp[2])])
		if rects.is_empty():
			continue
		var y: float = float(rp[1])
		var fondu: float = float(rp[3])
		var r_max: float = 0.0
		var bb: Rect2 = Rect2(rects[0][0], Vector2.ZERO)
		for rc in rects:
			r_max = maxf(r_max, maxf(rc[2], rc[3]))
			bb = bb.expand(rc[0])
		bb = bb.grow(r_max + fondu + maxf(_dx, _dz) * _pas)
		var n: int = ReliefDonnees.NX
		var j0: int = clampi(int((bb.position.x - ReliefDonnees.X_OUEST) / _dx), 0, n - 1)
		var j1: int = clampi(int((bb.end.x - ReliefDonnees.X_OUEST) / _dx) + 1, 0, n - 1)
		var i0: int = clampi(int((bb.position.y - ReliefDonnees.Z_NORD) / _dz), 0, ReliefDonnees.NZ - 1)
		var i1: int = clampi(int((bb.end.y - ReliefDonnees.Z_NORD) / _dz) + 1, 0, ReliefDonnees.NZ - 1)
		var m_c: float = maxf(_dx, _dz) * _pas
		for i in range(i0, i1 + 1):
			for j in range(j0, j1 + 1):
				var q: Vector2 = Vector2(ReliefDonnees.X_OUEST + j * _dx, ReliefDonnees.Z_NORD + i * _dz)
				var dist: float = INF
				for rc in rects:
					var v: Vector2 = q - (rc[0] as Vector2)
					var uu: Vector2 = rc[1]
					var lat: Vector2 = Vector2(-uu.y, uu.x)
					dist = minf(dist, Vector2(maxf(absf(v.dot(uu)) - float(rc[2]), 0.0), maxf(absf(v.dot(lat)) - float(rc[3]), 0.0)).length())
				# (toute la maille qui touche l'emprise est au niveau, puis le raccord)
				var w: float = 1.0 - smoothstep(0.0, fondu, maxf(dist - m_c, 0.0))
				if w > 0.0:
					var k: int = i * n + j
					_h[k] = lerpf(_h[k], y, w)


## Crêtes terrassées pour une ligne : sommet pointu du relevé remplacé par un replat (retour
## d'utilisateur, 04/11/2026 : la montagne a été creusée, replat de 30 m). Déblai côté haut, remblai
## côté bas. [clé, d du centre, demi-longueur le long de la ligne, demi-largeur en travers,
## abaissement sous le point le plus haut du replat]
const ARASEMENT_RACCORD: float = 18.0


## Buttes de la seule grille à 25 m : sur une falaise, ses triangles passent jusqu'à 8 m au-dessus du sol
## du relevé fin, et la cabine du 3S les traversait à l'approche de l'ouvrage (l'altitude du câble vient du
## document, on ne la touche pas). [clé, d début, d fin, demi-largeur, altitude maximale]. Plafond resté
## au-dessus du sol fin (2708,7 m à d=1785).


func _plafonner_grille() -> void:
	for pl in DonneesStation.table("PLAFONDS_25"):
		for D in RemonteesDonnees.LIGNES:
			if String(D["cle"]) == pl[0]:
				var a: Vector2 = RemonteesDomaine.monde(float(D["aval"][0]), float(D["aval"][1]))
				var b: Vector2 = RemonteesDomaine.monde(float(D["amont"][0]), float(D["amont"][1]))
				var u: Vector2 = (b - a).normalized()
				var demi_l: float = (float(pl[2]) - float(pl[1])) * 0.5
				var c: Vector2 = a + u * (float(pl[1]) + demi_l)
				var lat: Vector2 = Vector2(-u.y, u.x)
				var demi_x: float = pl[3]
				var r: float = maxf(demi_l, demi_x) + ARASEMENT_RACCORD + maxf(_dx, _dz)
				var n: int = ReliefDonnees.NX
				var j0: int = clampi(int((c.x - r - ReliefDonnees.X_OUEST) / _dx), 0, n - 1)
				var j1: int = clampi(int((c.x + r - ReliefDonnees.X_OUEST) / _dx) + 1, 0, n - 1)
				var i0: int = clampi(int((c.y - r - ReliefDonnees.Z_NORD) / _dz), 0, ReliefDonnees.NZ - 1)
				var i1: int = clampi(int((c.y + r - ReliefDonnees.Z_NORD) / _dz) + 1, 0, ReliefDonnees.NZ - 1)
				for i in range(i0, i1 + 1):
					for j in range(j0, j1 + 1):
						var v: Vector2 = Vector2(ReliefDonnees.X_OUEST + j * _dx, ReliefDonnees.Z_NORD + i * _dz) - c
						var dist: float = Vector2(maxf(absf(v.dot(u)) - demi_l, 0.0), maxf(absf(v.dot(lat)) - demi_x, 0.0)).length()
						var poids: float = 1.0 - smoothstep(0.0, ARASEMENT_RACCORD, dist)
						if poids > 0.0:
							var k: int = i * n + j
							_h[k] = minf(_h[k], lerpf(_h[k], float(pl[4]), poids))


func _araser_cretes() -> void:
	for ar in DonneesStation.table("ARASEMENTS"):
		for D in RemonteesDonnees.LIGNES:
			if String(D["cle"]) == ar[0]:
				var a: Vector2 = RemonteesDomaine.monde(float(D["aval"][0]), float(D["aval"][1]))
				var b: Vector2 = RemonteesDomaine.monde(float(D["amont"][0]), float(D["amont"][1]))
				_araser(a, (b - a).normalized(), ar)


func _araser(a: Vector2, u: Vector2, ar: Array) -> void:
	var c: Vector2 = a + u * float(ar[1])
	var lat: Vector2 = Vector2(-u.y, u.x)
	var demi_l: float = ar[2]
	var demi_x: float = ar[3]
	var haut: float = -INF
	var t: float = -demi_l
	while t <= demi_l:
		haut = maxf(haut, _hauteur_tri((c + u * t).x, (c + u * t).y))
		t += 2.0
	var y0: float = haut - float(ar[4])
	var r: float = maxf(demi_l, demi_x) + ARASEMENT_RACCORD + maxf(_dx, _dz)
	var n: int = ReliefDonnees.NX
	var j0: int = clampi(int((c.x - r - ReliefDonnees.X_OUEST) / _dx), 0, n - 1)
	var j1: int = clampi(int((c.x + r - ReliefDonnees.X_OUEST) / _dx) + 1, 0, n - 1)
	var i0: int = clampi(int((c.y - r - ReliefDonnees.Z_NORD) / _dz), 0, ReliefDonnees.NZ - 1)
	var i1: int = clampi(int((c.y + r - ReliefDonnees.Z_NORD) / _dz) + 1, 0, ReliefDonnees.NZ - 1)
	for i in range(i0, i1 + 1):
		for j in range(j0, j1 + 1):
			var v: Vector2 = Vector2(ReliefDonnees.X_OUEST + j * _dx, ReliefDonnees.Z_NORD + i * _dz) - c
			var tv: float = v.dot(u)
			var xv: float = v.dot(lat)
			var dist: float = Vector2(maxf(absf(tv) - demi_l, 0.0), maxf(absf(xv) - demi_x, 0.0)).length()
			var poids: float = 1.0 - smoothstep(0.0, ARASEMENT_RACCORD, dist)
			if poids <= 0.0:
				continue
			var k: int = i * n + j
			_h[k] = lerpf(_h[k], y0, poids)


## Télécabine débrayable (couloir de sortie des gares) : ni téléphérique, ni 3S, ni funiculaire.
static func _telecabine(fam: String) -> bool:
	return fam.begins_with("cabine") and not fam in ["cabine_tph", "cabine_3s", "cabine_funi", "cabine_funitel"]


## Gares où le bas des cabines passe sous le niveau du quai, dans une fosse : le sol devant le nez est rasé d'autant.
static func _a_fosse(fam: String) -> bool:
	return _telecabine(fam) or fam == "cabine_funitel"


## Rabots au-delà du premier couloir : [emprise, niveau, raccord, m sous le quai].
func _rabot_loin(o: Vector2, vers: Vector2, lat: Vector2, hs: float, y: float) -> Array:
	var out: Array = []
	var q18: Vector2 = o - vers * 18.0
	for e in [[SORTIE_PLAT, SORTIE_FOSSE_LOIN]] + (SORTIE_BORDS if _hauteur_tri(q18.x, q18.y) < y - SORTIE_FOSSE_LOIN else []):
		out.append([PackedVector2Array([o - vers * float(e[0]) - lat * hs, o - vers * float(e[0]) + lat * hs,
			o - vers * SORTIE_LOIN + lat * hs, o - vers * SORTIE_LOIN - lat * hs]), y - float(e[1]), 8.0 if e[0] == SORTIE_PLAT else 4.0, float(e[1])])
	return out


static func _rabots(c: Dictionary) -> Array:
	return [c["rabot"]] + (c.get("rabot2", []) as Array)


## Quai au relevé (table TERRASSEMENT_GARES, « quai_au_releve » ; mise par la porte pour les stations dont les données
## 3D sont déduites du paquet, absente à Tignes) : sur un versant, le déblai à DEBLAI_PART puis le plat à mi-hauteur
## mettaient presque toutes les gares 5 à 7 m sous le profil relevé au nez (banc_altitude_gares, 12/12/2026 :
## 20 gares sur 282 aux 3 Vallées, 17/198 à Chamonix). Le déblai et le plat visent alors le relief d'origine au nez,
## avec au plus TERRASSE_MAX m de remblai (ou de déblai) sous l'emprise — la moitié de la dénivelée si elle est plus
## grande, comme avant : au nez sans borne, le remblai sous l'aire d'arrivée allait jusqu'à 18,7 m aux 3 Vallées
## (90 % des gares sous 7,2 m, contre 2,6 m avant) — les « terrassements où on est super haut » du 16/11/2026.
const TERRASSE_MAX: float = 4.0
var _y_nez0: Dictionary = {}        # [clé, aval ?] → relief au nez avant tout déblai


static func _quai_releve_voulu() -> bool:
	return bool((DonneesStation.table("TERRASSEMENT_GARES") as Dictionary).get("quai_au_releve", false))


## Gares voisines (quai au relevé seulement ; banc_altitude_gares et `--liste-deblais`, 12/12/2026) : les déblais se
## faisaient l'un après l'autre, chaque gare mesurant son emprise et son nez sur le sol déjà creusé par les précédentes,
## et le plus bas l'emportait partout — toute la maille de 25 m autour d'une emprise est mise à son niveau. Une gare à
## 20-40 m d'une voisine plus basse se retrouvait 5 à 7 m sous le relevé (Furi : le départ du Matterhorn Express 2, à
## 1 854 m, abaissait les deux téléphériques relevés à 1 860-1 861 m ; Trockener Steg, Blauherd, Plan Maison), et le sol
## abaissé derrière elle faisait descendre sa pièce de plain-pied (Rosaël, derrière l'arrivée de la télécabine d'Orelle).
## Désormais : 1. le niveau visé par chaque gare est pris sur le relief d'origine, avant le premier déblai ; 2. les
## gares au même point de la carte (gare d'angle ou de passage : à moins de MEME_POINT m) visent un seul niveau, la
## moyenne des leurs ; 3. un nœud de la grille n'est creusé que par la gare dont l'emprise est la plus proche — sauf
## entre gares liées (quais et aires d'arrivée qui se recouvrent, _poly_large : elles partagent le même sol, le plus bas
## l'emporte comme avant ; les séparer relevait l'une au niveau de l'autre — _liees). Le couloir de sortie des télécabines reste
## creusé partout : garde des cabines. 4. un téléphérique (sans pièce de plain-pied) garde son niveau visé sous son
## emprise dans la pièce d'une voisine, ou dans la sienne quand le sol y dépasse ce niveau (_amenagements_gares_plain_pied).
const MEME_POINT: float = 2.0
const VOISINE_PORTEE: float = 250.0
var _vise0: Dictionary = {}         # [clé, aval ?] → [sol le plus bas, le plus haut sous l'emprise, niveau visé, groupe]
var _chantier0: Array = []          # gares creusées (voir _creuser_gares_corps)


func _viser_gares(chantier: Array) -> bool:
	var nouvelles: Array = []
	for c in chantier:
		var cle_b: Array = [c[0], c[1]]
		if _vise0.has(cle_b):
			continue
		var o: Vector2 = c[2]
		var e: Vector2 = _sol_emprise(o, c[3], c[4], c[5])
		_y_nez0[cle_b] = _hauteur_tri(o.x, o.y)
		var y: float = e.x + (e.y - e.x) * DEBLAI_PART
		y = clampf(float(_y_nez0[cle_b]), maxf(e.x, minf(y, e.y - TERRASSE_MAX)), minf(e.y, maxf(y, e.x + TERRASSE_MAX)))
		_vise0[cle_b] = [e.x, e.y, y, _vise0.size()]
		nouvelles.append(c)
	for i in range(nouvelles.size()):
		for j in range(i):
			var vi: Array = _vise0[[nouvelles[i][0], nouvelles[i][1]]]
			var vj: Array = _vise0[[nouvelles[j][0], nouvelles[j][1]]]
			if vi[3] != vj[3] and (nouvelles[i][2] as Vector2).distance_to(nouvelles[j][2]) <= MEME_POINT:
				var g_i: int = int(vi[3])
				for c in nouvelles:
					var vc: Array = _vise0[[c[0], c[1]]]
					if int(vc[3]) == g_i:
						vc[3] = vj[3]
	var somme: Dictionary = {}
	for c in nouvelles:
		var v: Array = _vise0[[c[0], c[1]]]
		var sg: Array = somme.get(v[3], [0.0, 0])
		somme[v[3]] = [float(sg[0]) + float(v[2]), int(sg[1]) + 1]
	for c in nouvelles:
		var v: Array = _vise0[[c[0], c[1]]]
		if int(somme[v[3]][1]) > 1:
			v[2] = float(somme[v[3]][0]) / float(somme[v[3]][1])
	return not nouvelles.is_empty()


## Sol le plus bas (x) et le plus haut (y) sous l'emprise d'une gare.
func _sol_emprise(o: Vector2, u: Vector2, demi: float, long_g: float) -> Vector2:
	var lat: Vector2 = Vector2(-u.y, u.x)
	var mi: float = INF
	var ma: float = -INF
	var t: float = -2.0
	while t <= long_g:
		for x in [-demi, 0.0, demi]:
			var q: Vector2 = o + u * t + lat * x
			var h: float = _hauteur_tri(q.x, q.y)
			mi = minf(mi, h)
			ma = maxf(ma, h)
		t += 3.0
	return Vector2(mi, ma)


## Emprise d'une gare du chantier (celle de son déblai), sens direct.
static func _poly_emprise(c: Array) -> PackedVector2Array:
	var o: Vector2 = c[2]
	var u: Vector2 = c[3]
	var lat: Vector2 = Vector2(-u.y, u.x) * float(c[4])
	var poly: PackedVector2Array = PackedVector2Array([o - u * 2.0 - lat, o + u * float(c[5]) - lat, o + u * float(c[5]) + lat, o - u * 2.0 + lat])
	if Geometry2D.is_polygon_clockwise(poly):
		poly.reverse()
	return poly


## Gares liées : le quai de l'une est sur le quai ou l'aire d'arrivée de l'autre (même sol) ; un téléski (ni quai ni
## pièce), dès qu'il est à portée du raccord de l'autre (MARGE_TELESKI) et vise plus bas : le sol relevé de sa
## voisine le soulevait (Truche sous l'arrivée de Chaux, +1,8 m).
const MARGE_TELESKI: float = 12.0


func _liees(c: Array, c2: Array) -> bool:
	if not Geometry2D.intersect_polygons(_poly_emprise(c), _poly_large(c2)).is_empty() \
			or not Geometry2D.intersect_polygons(_poly_emprise(c2), _poly_large(c)).is_empty():
		return true
	var bas: Array = c if float((_vise0[[c[0], c[1]]] as Array)[2]) <= float((_vise0[[c2[0], c2[1]]] as Array)[2]) else c2
	if not String(bas[7]).begins_with("perche"):
		return false
	var haut: Array = c2 if bas == c else c
	var large: PackedVector2Array = _poly_large(haut)
	for q in _poly_emprise(bas):
		if _dist_poly(q, large) < MARGE_TELESKI:
			return true
	return false


## Emprise large : quai, talus et aire d'arrivée à pied des gares à pièce de plain-pied (mêmes cotes que
## _amenagements_gares_plain_pied), l'emprise du déblai pour les autres (téléskis, téléphériques, funiculaires).
static func _poly_large(c: Array) -> PackedVector2Array:
	var fam: String = c[7]
	if fam.begins_with("perche") or fam == "cabine_funi" or fam == "cabine_tph":
		return _poly_emprise(c)
	var o: Vector2 = c[2]
	var u: Vector2 = c[3]
	var voie: float = (float(c[4]) - 1.5) * 2.0
	var lgg: float = float(c[5]) - 2.0
	var lat: Vector2 = Vector2(-u.y, u.x) * (voie * 0.5 + 8.0)
	var t1: float = maxf(lgg + 10.0, lgg + voie * 0.25 + 8.25 + ACCES_PLAIN_PIED)
	var poly: PackedVector2Array = PackedVector2Array([o - u * 6.0 - lat, o + u * t1 - lat, o + u * t1 + lat, o - u * 6.0 + lat])
	if Geometry2D.is_polygon_clockwise(poly):
		poly.reverse()
	return poly


## Distance d'un point à l'emprise d'une gare du chantier (0 dedans).
static func _dist_emprise(q: Vector2, c: Array) -> float:
	var v: Vector2 = q - (c[2] as Vector2)
	var u: Vector2 = c[3]
	var tv: float = v.dot(u)
	return Vector2(maxf(maxf(-2.0 - tv, tv - float(c[5])), 0.0), maxf(absf(v.dot(Vector2(-u.y, u.x))) - float(c[4]), 0.0)).length()


## Rend [sol le plus bas, le plus haut sous l'emprise avant ce déblai, niveau visé] ; vide : pas de déblai.
## `vise` (quai au relevé) : [sol le plus bas, le plus haut, niveau visé] pris avant tout déblai (_viser_gares) ;
## `voisines` : gares du chantier dont l'emprise garde les nœuds qui lui sont les plus proches.
func _creuser_gare(o: Vector2, u: Vector2, demi: float, long_g: float, fosse_sortie: float = 0.0, y_nez: float = NAN,
		vise: Array = [], voisines: Array = []) -> Array:
	for am in amenagements:
		if (am["rect"] as Rect2).grow(30.0).has_point(o):
			return []                      # gare du funiculaire
	var lat: Vector2 = Vector2(-u.y, u.x)
	var e: Vector2 = _sol_emprise(o, u, demi, long_g) if vise.is_empty() else Vector2(float(vise[0]), float(vise[1]))
	var mi: float = e.x
	var ma: float = e.y
	# (gare sur le plat : pas de déblai, mais le couloir de sortie, si le terrain monte devant le nez)
	var plat: bool = ma - mi < 1.0
	var y: float = mi + (ma - mi) * DEBLAI_PART
	if not vise.is_empty():
		y = float(vise[2])
		plat = plat and y >= mi        # (niveau commun de deux gares au même point, sous un sol plat : creusé)
	elif not is_nan(y_nez):
		y = clampf(y_nez, maxf(mi, minf(y, ma - TERRASSE_MAX)), minf(ma, maxf(y, mi + TERRASSE_MAX)))
	var n: int = ReliefDonnees.NX
	var m_c: float = maxf(_dx, _dz) * _pas
	var r: float = maxf(long_g + demi + m_c * 2.0 + (ma - y) / DEBLAI_TALUS, SORTIE_L + demi + m_c * 2.0)
	var j0: int = clampi(int((o.x - r - ReliefDonnees.X_OUEST) / _dx), 0, n - 1)
	var j1: int = clampi(int((o.x + r - ReliefDonnees.X_OUEST) / _dx) + 1, 0, n - 1)
	var i0: int = clampi(int((o.y - r - ReliefDonnees.Z_NORD) / _dz), 0, ReliefDonnees.NZ - 1)
	var i1: int = clampi(int((o.y + r - ReliefDonnees.Z_NORD) / _dz) + 1, 0, ReliefDonnees.NZ - 1)
	for i in range(i0, i1 + 1):
		var zv: float = ReliefDonnees.Z_NORD + i * _dz
		for j in range(j0, j1 + 1):
			var v: Vector2 = Vector2(ReliefDonnees.X_OUEST + j * _dx, zv) - o
			var tv: float = v.dot(u)
			var xv: float = v.dot(lat)
			var dt: float = maxf(maxf(-2.0 - tv, tv - long_g), 0.0)
			var dx: float = maxf(absf(xv) - demi, 0.0)
			# toute la maille qui touche l'emprise, puis le talus
			var d_emp: float = Vector2(dt, dx).length()
			var dist: float = maxf(d_emp - m_c, 0.0)
			var k: int = i * n + j
			if not plat and y - 0.3 + dist * DEBLAI_TALUS < _h[k]:
				var mien: bool = true
				for c2 in voisines:
					if _dist_emprise(v + o, c2) < d_emp - 0.01:
						mien = false
						break
				if mien:
					_h[k] = y - 0.3 + dist * DEBLAI_TALUS
			var devant: float = -2.0 - tv
			if fosse_sortie > 0.0 and devant > 0.0 and devant < SORTIE_L:
				var dxs: float = maxf(maxf(absf(xv) - demi - 1.0, 0.0) - m_c, 0.0)
				_h[k] = minf(_h[k], y - 0.3 - fosse_sortie + maxf(devant - SORTIE_PLAT, 0.0) * SORTIE_PENTE + dxs * DEBLAI_TALUS) \
					if absf(xv) < demi + 1.0 + m_c + 8.0 else _h[k]
	return [mi, ma, NAN if plat else y]


## `--liste-deblais` : par gare creusée, le relief au nez avant tout déblai, le sol sous l'emprise à son tour (le plus
## bas, le plus haut), le niveau visé, le sol au nez après tous les déblais, et le déblai le plus bas qui atteint le nez
## (le sien ou celui d'une voisine) : « DEBLAI clé bout nez0 … emprise … à … vise … sol … par clé bout (niveau) ».
func _lister_deblais(faits: Array) -> void:
	var m_c: float = maxf(_dx, _dz) * _pas
	for f in faits:
		var o: Vector2 = f[2]
		var bas: float = INF
		var par: String = "-"
		for g in faits:
			if (g[6] as Array).is_empty() or is_nan(float(g[6][2])):
				continue
			var d_g: float = _dist_emprise(o, g)
			if (g[7] as Array).any(func(c2: Array) -> bool: return _dist_emprise(o, c2) < d_g - 0.01):
				continue                   # (nez plus proche d'une autre emprise : cette gare ne le creuse pas)
			var y_g: float = float(g[6][2]) - 0.3 + maxf(d_g - m_c, 0.0) * DEBLAI_TALUS
			if y_g < bas:
				bas = y_g
				par = "%s %s (%.1f)" % [g[0], "aval" if bool(g[1]) else "amont", float(g[6][2])]
		var e: Array = f[6]
		print("DEBLAI %-34s %-5s nez0 %7.1f emprise %s vise %s sol %7.1f par %s" % [f[0], "aval" if bool(f[1]) else "amont",
			float(_y_nez0.get([f[0], bool(f[1])], NAN)), "sautée" if e.is_empty() else "%7.1f à %7.1f" % [float(e[0]), float(e[1])],
			"-" if e.is_empty() or is_nan(float(e[2])) else "%7.1f" % float(e[2]), _hauteur_tri(o.x, o.y), par])


## Couloirs sous le câble (table COULOIRS_CABLE, vide sauf mention : [clé, aval ?, longueur, pente, profondeur]) : à la
## sortie d'une gare perchée, la maille de 25 m remplit le vide que le câble franchit (retour d'utilisateur du
## 11/12/2026 : « le Panoramic passe sous terre », à l'Aiguille du Midi et à la Pointe Helbronner). Le sol y est
## abaissé sous la droite du câble — sol de la gare moins la profondeur, plus la pente fois la distance — sur la
## largeur de la voie et un talus raide.
func _creuser_couloirs_cable() -> void:
	for c in DonneesStation.table("COULOIRS_CABLE"):
		for D in RemonteesDonnees.LIGNES:
			if String(D["cle"]) != String(c[0]):
				continue
			var a: Vector2 = RemonteesDomaine.monde(float(D["aval"][0]), float(D["aval"][1]))
			var b: Vector2 = RemonteesDomaine.monde(float(D["amont"][0]), float(D["amont"][1]))
			var aval: bool = bool(c[1])
			var o: Vector2 = a if aval else b
			var u: Vector2 = ((b - a) if aval else (a - b)).normalized()
			var lat: Vector2 = Vector2(-u.y, u.x)
			var longueur: float = float(c[2])
			var demi: float = float(D["voie"]) * 0.5 + 3.0
			var y0: float = _hauteur_tri(o.x, o.y) - float(c[4])
			var n: int = ReliefDonnees.NX
			var r: float = longueur + demi + maxf(_dx, _dz) * _pas * 2.0
			var j0: int = clampi(int((minf(o.x, o.x + u.x * longueur) - r * 0.5 - ReliefDonnees.X_OUEST) / _dx), 0, n - 1)
			var j1: int = clampi(int((maxf(o.x, o.x + u.x * longueur) + r * 0.5 - ReliefDonnees.X_OUEST) / _dx) + 1, 0, n - 1)
			var i0: int = clampi(int((minf(o.y, o.y + u.y * longueur) - r * 0.5 - ReliefDonnees.Z_NORD) / _dz), 0, ReliefDonnees.NZ - 1)
			var i1: int = clampi(int((maxf(o.y, o.y + u.y * longueur) + r * 0.5 - ReliefDonnees.Z_NORD) / _dz) + 1, 0, ReliefDonnees.NZ - 1)
			for i in range(i0, i1 + 1):
				for j in range(j0, j1 + 1):
					var v: Vector2 = Vector2(ReliefDonnees.X_OUEST + j * _dx, ReliefDonnees.Z_NORD + i * _dz) - o
					var t: float = v.dot(u)
					if t < 0.0 or t > longueur:
						continue
					# (toute la maille qui touche la voie, comme au déblai des gares : l'interpolation relevait le fond)
					var dx: float = maxf(absf(v.dot(lat)) - demi - maxf(_dx, _dz) * _pas, 0.0)
					var k: int = i * n + j
					_h[k] = minf(_h[k], y0 + float(c[3]) * t + dx * DEBLAI_TALUS * 2.0)
			break


## Distance d'un point à un polygone (0 dedans).
static func _dist_poly(q: Vector2, poly: PackedVector2Array) -> float:
	if Geometry2D.is_point_in_polygon(q, poly):
		return 0.0
	var d: float = INF
	for i in range(poly.size()):
		var a: Vector2 = poly[i]
		var b: Vector2 = poly[(i + 1) % poly.size()]
		d = minf(d, q.distance_to(Geometry2D.get_closest_point_to_segment(q, a, b)))
	return d


## Pièces de terrain fines (maille de 2 m) autour des gares.
## Trous du relief : pièces fines des gares (remplacées par leur maillage
## fin) et fosses ouvertes (`percer` : rien dessous, la remontée y dessine
## sa fosse — contrepoids et motrice de l'Olympique). 8 au plus.
var _fosses: Dictionary = {}          # clé → Rect2


## Volumes percés : boîtes orientées (transformée du cube [-1, 1]³ dans le monde) où AUCUNE surface du relief n'est
## dessinée — tuiles, pièces fines, grille fine, anneaux. Tranchée couverte du portail du Funival : le terrain en
## dévers traversait le tube sur 25 m, et la grille fine (non HD) ne voit pas les trous des pièces (18/11/2026).
const MAX_VOLUMES: int = 16
var _volumes: Dictionary = {}           # clé → [Transform3D]


## `sans_sol` : le relief n'y porte plus non plus (CollisionsJeu retire ses triangles du volume) — à demander quand
## autre chose y porte à sa place (rocher fin d'un édifice : on marchait sur le relief de la station, non dessiné,
## au-dessus de la tranchée du Gros Rognon).
var _volumes_sans_sol: Dictionary = {}  # clé → true
signal volumes_modifies(rect: Rect2)


func percer_volume(cle: String, boites: Array, sans_sol: bool = false) -> void:
	_volumes[cle] = boites
	for m in _mats_hiver:
		_poser_volumes_sur(m)
	if sans_sol:
		_volumes_sans_sol[cle] = true
		volumes_modifies.emit(_emprise_boites(boites))


func reboucher_volume(cle: String) -> void:
	var boites: Array = _volumes.get(cle, [])
	if _volumes.erase(cle):
		for m in _mats_hiver:
			_poser_volumes_sur(m)
		if _volumes_sans_sol.erase(cle):
			volumes_modifies.emit(_emprise_boites(boites))


## Emprise en plan (x, z) de boîtes orientées.
static func _emprise_boites(boites: Array) -> Rect2:
	var r: Rect2 = Rect2()
	var premier: bool = true
	for xf in boites:
		for k in range(8):
			var w: Vector3 = (xf as Transform3D) * Vector3(1.0 if k & 1 else -1.0, 1.0 if k & 2 else -1.0, 1.0 if k & 4 else -1.0)
			if premier:
				r = Rect2(Vector2(w.x, w.z), Vector2.ZERO)
				premier = false
			else:
				r = r.expand(Vector2(w.x, w.z))
	return r


## Ce point du monde est-il dans une salle percée où le relief ne porte pas (gare sous une terrasse, garage enterré) ? On y
## est chez soi, pas sous la roche.
func dans_salle(p: Vector3) -> bool:
	for cle in _volumes_sans_sol:
		for xf in _volumes.get(cle, []):
			var q: Vector3 = ((xf as Transform3D).affine_inverse() * p).abs()
			if q.x <= 1.0 and q.y <= 1.0 and q.z <= 1.0:
				return true
	return false


## Volumes où le relief ne porte pas : inverses des boîtes (un point p est dedans si |inv * p| ≤ 1 sur les trois axes).
func volumes_sans_sol() -> Array:
	var inv: Array = []
	for cle in _volumes_sans_sol:
		for xf in _volumes.get(cle, []):
			inv.append((xf as Transform3D).affine_inverse())
	return inv


func _poser_volumes_sur(m: ShaderMaterial) -> void:
	if m.has_meta("sans_volumes"):
		return
	var lignes: Array = []
	# (salles d'abord : ce sont elles qu'on voit de l'intérieur)
	var cles: Array = _volumes.keys()
	cles.sort_custom(func(a: String, b: String) -> bool: return a.ends_with("_salle") and not b.ends_with("_salle"))
	for cle in cles:
		var l: Array = _volumes[cle]
		for xf in l:
			if lignes.size() >= 3 * MAX_VOLUMES:
				break
			var inv: Transform3D = (xf as Transform3D).affine_inverse()
			for k in range(3):
				var r: Vector3 = Vector3(inv.basis.x[k], inv.basis.y[k], inv.basis.z[k])
				lignes.append(Vector4(r.x, r.y, r.z, inv.origin[k]))
	var n: int = lignes.size() / 3
	while lignes.size() < 3 * MAX_VOLUMES:
		lignes.append(Vector4.ZERO)
	m.set_shader_parameter("volumes", lignes)
	m.set_shader_parameter("n_volumes", n)


func percer(cle: String, r: Rect2) -> void:
	_fosses[cle] = r
	_poser_trous()


func reboucher(cle: String) -> void:
	if _fosses.erase(cle):
		_poser_trous()


## Emprises percées dans les tuiles (pièces fines, fosses) : taille du tableau `pieces` des shaders du relief.
const MAX_PIECES: int = 12
## Au-delà (gares de plain-pied : 34 pièces) : masque sur toute l'emprise du bloc, un pixel = 10,3 × 8,4 m, lu au plus
## proche — une lecture de texture par point du sol au lieu d'une boucle sur les rectangles.
const MASQUE_GARES: int = 2048
var _rects_masque: Array = []
var _tex_masque: ImageTexture = null


func _poser_masque() -> void:
	if _rects_masque.is_empty() or _mat_terrain == null:
		return
	var img: Image = Image.create(MASQUE_GARES, MASQUE_GARES, false, Image.FORMAT_L8)
	var px: float = (ReliefDonnees.X_EST - ReliefDonnees.X_OUEST) / MASQUE_GARES
	var pz: float = (ReliefDonnees.Z_SUD - ReliefDonnees.Z_NORD) / MASQUE_GARES
	for r in _rects_masque:
		var j0: int = clampi(int(round((r.position.x - ReliefDonnees.X_OUEST) / px)), 0, MASQUE_GARES)
		var j1: int = clampi(int(round((r.end.x - ReliefDonnees.X_OUEST) / px)), 0, MASQUE_GARES)
		var i0: int = clampi(int(round((r.position.y - ReliefDonnees.Z_NORD) / pz)), 0, MASQUE_GARES)
		var i1: int = clampi(int(round((r.end.y - ReliefDonnees.Z_NORD) / pz)), 0, MASQUE_GARES)
		if j1 > j0 and i1 > i0:
			img.fill_rect(Rect2i(j0, i0, j1 - j0, i1 - i0), Color.WHITE)
	_tex_masque = ImageTexture.create_from_image(img)
	var bloc: Vector4 = Vector4(ReliefDonnees.X_OUEST, ReliefDonnees.Z_NORD, ReliefDonnees.X_EST, ReliefDonnees.Z_SUD)
	var mats: Array = [_mat_terrain]
	if fin != null and fin.anneaux != null:
		mats.append_array(fin.anneaux.get("_mats"))
	if fin != null and fin._mat != null:
		mats.append(fin._mat)
		fin._mat.set_shader_parameter("perce_tkd", 1.0)
	for m in mats:
		(m as ShaderMaterial).set_shader_parameter("masque_gares", _tex_masque)
		(m as ShaderMaterial).set_shader_parameter("bloc_masque", bloc)
		(m as ShaderMaterial).set_shader_parameter("avec_masque", 1.0)


## Masque des traces damées des TKD (CouloirsTkd.masque) sur le relief et ses anneaux.
var _masque_tkd: Array = []


func _poser_masque_tkd() -> void:
	if _mat_terrain == null or couloirs == null or couloirs.n_pieces == 0:
		return
	if _masque_tkd.is_empty():
		var m: Array = couloirs.masque()
		if m.is_empty():
			return
		_masque_tkd = [ImageTexture.create_from_image(m[0]), m[1], m[2]]
		if (m[1] as Array).size() > CouloirsTkd.MAX_TKD:
			# (plus de traces que le nuanceur n'en reçoit : les plus proches du joueur, revues chaque seconde)
			var tm: Timer = Timer.new()
			tm.wait_time = 1.0
			tm.autostart = true
			tm.timeout.connect(_maj_traces_proches)
			add_child(tm)
	_traces_posees = _traces_proches()
	var axes: Array = []
	var dims: Array = []
	for i in _traces_posees:
		axes.append(_masque_tkd[1][i])
		dims.append(_masque_tkd[2][i])
	var n: int = axes.size()
	while axes.size() < CouloirsTkd.MAX_TKD:
		axes.append(Vector4.ZERO)
		dims.append(Vector4.ZERO)
	var mats: Array = [_mat_terrain]
	if fin != null and fin.anneaux != null:
		mats.append_array(fin.anneaux.get("_mats"))
	if fin != null and fin.get("_mat") != null:
		mats.append(fin.get("_mat"))           # (la grille fine a sa copie du matériau, prise à sa création)
	for mt in mats:
		(mt as ShaderMaterial).set_shader_parameter("masque_tkd", _masque_tkd[0])
		(mt as ShaderMaterial).set_shader_parameter("tkd_axe", axes)
		(mt as ShaderMaterial).set_shader_parameter("tkd_dim", dims)
		(mt as ShaderMaterial).set_shader_parameter("n_tkd", n)


var _traces_posees: Array = []


func _traces_proches() -> Array:
	var cam: Camera3D = get_viewport().get_camera_3d() if is_inside_tree() else null
	var p: Vector3 = cam.global_position if cam != null else Vector3.ZERO
	return CouloirsTkd.proches(_masque_tkd[1], _masque_tkd[2], Vector2(p.x, p.z))


func _maj_traces_proches() -> void:
	if not _masque_tkd.is_empty() and _traces_proches() != _traces_posees:
		_poser_masque_tkd()


func _poser_trous() -> void:
	if _mat_terrain == null:
		return
	var v: Array = []
	for r in _rects_pieces + _fosses.values():
		v.append(Vector4(r.position.x, r.position.y, r.end.x, r.end.y))
	var n: int = mini(v.size(), MAX_PIECES)
	if v.size() > MAX_PIECES:
		push_warning("relief : %d pièces et fosses, %d au plus — les dernières restent couvertes" % [v.size(), MAX_PIECES])
	while v.size() < MAX_PIECES:
		v.append(Vector4.ZERO)
	_mat_terrain.set_shader_parameter("pieces", v.slice(0, MAX_PIECES))
	_mat_terrain.set_shader_parameter("n_pieces", n)
	# grille fine (PC, cran 0) : percée sous les pièces des gares comme le relief à 25 m, mais pas sous sa propre fosse.
	# Sans cela, au hall de la gare aval du funiculaire (déblai sauté à moins de 30 m des gares depuis que les
	# aménagements sont posés avant _creuser_gares), la grille reprenait le relief à 25 m, 0,6 à 4 m au-dessus du
	# plancher : neige jusqu'au torse dans le hall (relevé de la session Cimes, 05/12/2026)
	if fin != null and fin._mat != null:
		var vf: Array = []
		var f_fin: Rect2 = _fosses.get("relief_fin", Rect2())
		for r in _rects_pieces + _fosses.values():
			if r != f_fin:
				vf.append(Vector4(r.position.x, r.position.y, r.end.x, r.end.y))
		var nf: int = mini(vf.size(), MAX_PIECES)
		while vf.size() < MAX_PIECES:
			vf.append(Vector4.ZERO)
		fin._mat.set_shader_parameter("pieces", vf.slice(0, MAX_PIECES))
		fin._mat.set_shader_parameter("n_pieces", nf)
		fin._mat.set_shader_parameter("perce_pieces", 1.0)
	_poser_masque()
	_poser_masque_tkd()
	if fin != null and fin.anneaux != null:
		# (anneaux sous le bord des pièces fines : de même surface, et plus de points de ciel à la jonction)
		var sous_pieces: Array = _rects_pieces.map(func(r: Rect2) -> Rect2: return r.grow(-1.5))
		fin.anneaux.poser_trous(sous_pieces + _fosses.values().filter(func(r: Rect2) -> bool: return r != _fosses.get("relief_fin", Rect2())))


const FONDU_PIECE: float = 15.0
const GRANDI_PIECE: float = 25.0
var _h25: PackedFloat32Array = PackedFloat32Array()


## `pause` (facultative) : attendue toutes les quelques rangées de la grille et entre les étapes, pour une pièce
## posée en jeu sur le fil principal (gare amont du Funival : 28 ms d'un bloc, relevé du 12/11/2026). Sans elle,
## tout se fait d'un bloc, comme avant.
func _build_piece(am: Dictionary, pause: Callable = Callable()) -> void:
	var boite: Array = [null]
	await _piece_donnees(am, pause, boite)
	if boite[0] != null:
		_poser_piece(boite[0])


## Tableaux d'une pièce fine, sans toucher à la scène : sur le fil principal (étalée par `pause`) ou, sans `pause`,
## sur un fil de travail (lit le relief, la voie du tunnel et la grille fine, n'écrit que dans ses propres tableaux).
## Résultat dans boite[0] : [rect, au masque, nx, nz, tableaux, masque des bâtiments, recalage] (null si abandon).
func _piece_donnees(am: Dictionary, pause: Callable, boite: Array) -> void:
	# (maille à 50 m : le fondu vers les tuiles ne doit pas atteindre les ouvrages, ici 8 m d'écart entre les grilles)
	var r: Rect2 = (am["rect"] as Rect2).grow(GRANDI_PIECE if _pas > 1 else 0.0)
	var au_masque: bool = bool(am.get("masque", false))
	if au_masque:
		# percée par le masque des gares : rectangle élargi aux pixels du masque (lecture au plus proche = bord exact)
		var px: float = (ReliefDonnees.X_EST - ReliefDonnees.X_OUEST) / MASQUE_GARES
		var pz: float = (ReliefDonnees.Z_SUD - ReliefDonnees.Z_NORD) / MASQUE_GARES
		var x0: float = ReliefDonnees.X_OUEST + floorf((r.position.x - ReliefDonnees.X_OUEST) / px) * px
		var z0: float = ReliefDonnees.Z_NORD + floorf((r.position.y - ReliefDonnees.Z_NORD) / pz) * pz
		var x1: float = ReliefDonnees.X_OUEST + ceilf((r.end.x - ReliefDonnees.X_OUEST) / px) * px
		var z1: float = ReliefDonnees.Z_NORD + ceilf((r.end.y - ReliefDonnees.Z_NORD) / pz) * pz
		r = Rect2(x0, z0, x1 - x0, z1 - z0)
	var nx: int = int(ceil(r.size.x / PAS_PIECE)) + 1
	var nz: int = int(ceil(r.size.y / PAS_PIECE)) + 1
	var lx: float = r.size.x / (nx - 1)
	var lz: float = r.size.y / (nz - 1)
	# (fenêtre fine de la PWA : sommets qui dépendent du sol affiché, recalés quand elle le refait — _recalage_pas)
	var recal: Variant = {"iv": PackedInt32Array(), "k": PackedFloat32Array(), "b0": PackedFloat32Array()} \
		if FENETRE > 0.0 and _pas > 1 else null
	# axe des couloirs : points de la voie tous les 2 m
	var axes: Array = []
	for c in am.get("couloirs", []):
		var pts: Array = []
		var s: float = c[0] - 12.0
		while s <= c[1] + 12.0:
			var sc: float = clampf(s, 0.0, PNConstants.LENGTH)
			var xf: Transform3D = tunnel.transform_at(sc)
			var t: Vector3 = -xf.basis.z
			var p: Vector3 = xf.origin + t * (s - sc)
			pts.append([s, p])
			s += 2.0
			if pause.is_valid() and pts.size() % 64 == 0:
				await pause.call()
		axes.append([c, pts])
	var verts: PackedVector3Array = PackedVector3Array()
	var uvs: PackedVector2Array = PackedVector2Array()
	var idx: PackedInt32Array = PackedInt32Array()
	for i in range(nz):
		if pause.is_valid() and i % 3 == 0:
			await pause.call()
		for j in range(nx):
			var x: float = r.position.x + j * lx
			var z: float = r.position.y + i * lz
			var q: Vector2 = Vector2(x, z)
			var h: float = _hauteur_tri(x, z)
			var k_bloc: float = 1.0           # part du sol affiché dans ce sommet (recalage par la fenêtre fine)
			# maille à 50 m (crans bas) : l'intérieur de la pièce reste sur la grille à 25 m, celle pour
			# laquelle les ouvrages sont réglés (la neige montait de 0,9 m au pied de l'escalier de la terrasse)
			if _pas > 1 and (fin == null or not fin.fine_ici(x, z)):
				var d_bord: float = minf(minf(x - r.position.x, r.end.x - x), minf(z - r.position.y, r.end.y - z))
				k_bloc = 1.0 - smoothstep(0.0, FONDU_PIECE, d_bord)
				h = lerpf(h, _tri_sur(_h25, x, z, 1), 1.0 - k_bloc)
			if recal != null and k_bloc > 0.001:
				recal["iv"].append(verts.size())
				recal["k"].append(k_bloc)
				recal["b0"].append(_hauteur_tri(x, z))
			# bords de la pièce : exactement le bloc (aucune marche)
			var bord: bool = i == 0 or j == 0 or i == nz - 1 or j == nx - 1
			if not bord:
				# quais souterrains : relevé au-dessus du plafond de la salle
				for ax in axes:
					var c: Array = ax[0]
					var best: float = INF
					var bp: Array = []
					for e in ax[1]:
						var dd: float = q.distance_squared_to(Vector2(e[1].x, e[1].z))
						if dd < best:
							best = dd
							bp = e
					var travers: float = sqrt(best)
					var s_p: float = bp[0]
					var fondu: float = c[4] if c.size() > 4 else 10.0
					var w: float = (1.0 - smoothstep(c[2], c[2] + fondu, travers)) \
						* (1.0 - smoothstep(0.0, fondu, maxf(c[0] - s_p, s_p - c[1])))
					# au-dessus de la section à cet endroit (salle ou tube)
					var s_c: float = clampf(s_p, 0.0, PNConstants.LENGTH)
					var sect: float = maxf(tunnel.tunnel_radius, tunnel._horseshoe_dims_at(s_c).y)
					var cible: float = (bp[1] as Vector3).y + sect + c[3]
					h += maxf(cible - h, 0.0) * w
				# place, escalier : aplanis
				if am.get("melange", false):
					# gares voisines : chaque plat pèse l'inverse du carré de sa distance (exact sur chaque quai)
					var sw: float = 0.0
					var sy: float = 0.0
					var wmax: float = 0.0
					for pl in am["plats"]:
						var d5: float = _dist_poly(q, pl[0])
						var w5: float = 1.0 - smoothstep(0.0, pl[2], d5)
						if w5 > 0.0:
							var k5: float = w5 / (d5 * d5 + 0.01)
							sw += k5
							sy += k5 * float(pl[1])
							wmax = maxf(wmax, w5)
					if sw > 0.0:
						h = lerpf(h, sy / sw, wmax)
				else:
					for pl in am.get("plats", []):
						var d: float = _dist_poly(q, pl[0])
						var w2: float = 1.0 - smoothstep(0.0, pl[2], d)
						h = lerpf(h, pl[1], w2)
				# rampes (tapis couverts de Solaise) : terrain mis à la pente continue de la rampe dans son couloir
				for rp in am.get("rampes", []):
					var ra: Vector3 = rp[0]
					var rb2: Vector3 = rp[1]
					var ab: Vector2 = Vector2(rb2.x - ra.x, rb2.z - ra.z)
					var lab: float = ab.length()
					var tr: float = (q - Vector2(ra.x, ra.z)).dot(ab) / maxf(lab * lab, 0.01)
					var tc: float = clampf(tr, 0.0, 1.0)
					var pc: Vector2 = Vector2(ra.x, ra.z) + ab * tc
					var lat: float = q.distance_to(pc)
					var dehors: float = maxf(-tr, tr - 1.0) * lab
					var w6: float = (1.0 - smoothstep(float(rp[2]), float(rp[2]) + float(rp[3]), lat)) \
						* (1.0 - smoothstep(0.0, float(rp[3]), maxf(dehors, 0.0)))
					h = lerpf(h, lerpf(ra.y, rb2.y, tc), w6)
				# remblai (porte Génépy) : terrain remonté jusqu'au niveau,
				# jamais abaissé (le tunnel reste couvert)
				for rm in am.get("remblais", []):
					var w4: float = 1.0 - smoothstep(0.0, rm[2], _dist_poly(q, rm[0]))
					h = maxf(h, lerpf(h, rm[1], w4))
				# terrasse sur pilotis : terrain rasé sous son niveau
				for rb in am.get("rabots", []):
					if h > rb[1]:
						var w3: float = 1.0 - smoothstep(0.0, rb[2], _dist_poly(q, rb[0]))
						h = lerpf(h, rb[1], w3)
			# trace damée d'un TKD qui passe dans cette pièce : même hauteur que dehors ; elle est calculée sur ces plats et
			# ne bouge rien à leur emprise (CouloirsTkd, « fixes »)
			if couloirs != null:
				var h_t: float = couloirs.hauteur(x, z, h)
				if not is_nan(h_t):
					if recal != null and k_bloc > 0.001:
						recal["k"][-1] *= clampf(couloirs.hauteur(x, z, h + 1.0) - h_t, 0.0, 1.0)
					h = h_t
			verts.append(Vector3(x, h, z))
			uvs.append(Vector2((x - ReliefDonnees.X_OUEST) / (ReliefDonnees.X_EST - ReliefDonnees.X_OUEST),
				(z - ReliefDonnees.Z_NORD) / (ReliefDonnees.Z_SUD - ReliefDonnees.Z_NORD)))
	for i in range(nz - 1):
		if pause.is_valid() and i % 16 == 0:
			await pause.call()
		for j in range(nx - 1):
			var a: int = i * nx + j
			idx.append_array(PackedInt32Array([a, a + 1, a + nx, a + 1, a + nx + 1, a + nx]))
	var hp: PackedFloat32Array = PackedFloat32Array()
	for v in verts:
		hp.append(v.y)
	var normales: PackedVector3Array = PackedVector3Array()
	for i in range(nz):
		if pause.is_valid() and i % 8 == 0:
			await pause.call()
		for j in range(nx):
			normales.append(_normale_grille(hp, nx, nz, i, j, lx, lz))
	var arr: Array = []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = verts
	arr[Mesh.ARRAY_NORMAL] = normales
	arr[Mesh.ARRAY_TEX_UV] = uvs
	arr[Mesh.ARRAY_INDEX] = idx
	if pause.is_valid():
		await pause.call()
	# masque des bâtiments (0,25 m par pixel)
	# (pièce sans bâtiment : masque d'un pixel, une texture de moins par gare)
	var mw: int = 1 if am.get("trous", []).is_empty() else int(ceil(r.size.x * 4.0))
	var mh: int = 1 if am.get("trous", []).is_empty() else int(ceil(r.size.y * 4.0))
	var img: Image = Image.create(mw, mh, false, Image.FORMAT_L8)
	for poly in am.get("trous", []):
		var bb: Rect2 = Rect2(poly[0], Vector2.ZERO)
		for v in poly:
			bb = bb.expand(v)
		var i0: int = clampi(int((bb.position.y - r.position.y) * 4.0), 0, mh - 1)
		var i1: int = clampi(int((bb.end.y - r.position.y) * 4.0) + 1, 0, mh - 1)
		var j0: int = clampi(int((bb.position.x - r.position.x) * 4.0), 0, mw - 1)
		var j1: int = clampi(int((bb.end.x - r.position.x) * 4.0) + 1, 0, mw - 1)
		for i in range(i0, i1 + 1):
			if pause.is_valid() and i % 16 == 0:
				await pause.call()
			for j in range(j0, j1 + 1):
				var q: Vector2 = r.position + Vector2((j + 0.5) / 4.0, (i + 0.5) / 4.0)
				if Geometry2D.is_point_in_polygon(q, poly):
					img.set_pixel(j, i, Color.WHITE)
	if pause.is_valid():
		await pause.call()
	boite[0] = [r, au_masque, nx, nz, arr, img, recal]


## Pose d'une pièce fine (fil principal) : maillage, matériau, emprise, index des pièces.
func _poser_piece(d: Array) -> void:
	if _pieces_abandon:
		return
	var r: Rect2 = d[0]
	var au_masque: bool = d[1]
	var nx: int = d[2]
	var nz: int = d[3]
	var arr: Array = d[4]
	var img: Image = d[5]
	var recal: Variant = d[6]
	var verts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var mesh: ArrayMesh = ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	mesh.surface_set_material(0, _materiau_piece(r, img))
	var mi_p: MeshInstance3D = _instance(mesh, "PieceGare")
	if au_masque:
		_rects_masque.append(r)
	else:
		_rects_pieces.append(r)
	var hs: PackedFloat32Array = PackedFloat32Array()
	for v in verts:
		hs.append(v.y)
	_pieces.append([r, nx, nz, hs, img])
	_indexer_pieces()
	if recal != null and not (recal["iv"] as PackedInt32Array).is_empty():
		recal["mi"] = mi_p
		recal["arr"] = arr
		recal["rect"] = r
		recal["piece"] = _pieces.size() - 1
		_recalables.append(recal)


## Matériau d'une pièce fine (et des traces damées) : celui du relief, emprise et masque des bâtiments.
func _materiau_piece(r: Rect2, img: Image) -> ShaderMaterial:
	# (pack haute définition : même photo et mêmes normales que le sol alentour)
	var hd_piece: bool = _tex_normales != null and ((fin != null and fin.hd) or _normales_seules != null)
	var mat: ShaderMaterial = _mat_terrain.duplicate() if hd_piece or _detail_seul else _shader(SHADER_TERRAIN)
	# (une pièce ne lit pas le masque des gares : copié du relief, il gardait en vie chaque masque de 2048² remplacé
	# depuis, 4 Mo par pièce posée en cours de partie — sonde de mémoire du 21/11/2026)
	mat.set_shader_parameter("masque_gares", null)
	mat.set_shader_parameter("avec_masque", 0.0)
	mat.set_shader_parameter("ortho", _tex_ortho)
	if hd_piece:
		ReliefAnneaux.regler_hd(mat, _tex_normales, _tex_ortho_hd)
	mat.set_shader_parameter("piece", 1.0)
	mat.set_shader_parameter("trous", ImageTexture.create_from_image(img))
	mat.set_shader_parameter("emprise", Vector4(r.position.x, r.position.y, r.end.x, r.end.y))
	_hiver_mat(mat, true)
	return mat


## Neige de la station pour le terrain modelé d'un édifice (EdificesDomaine, pièce « relief » en neige) : la même loi que le
## relief alentour — photo, piste, grain, traces, lampes de la nuit — ; avec la matière des rochers, ces terrains faisaient
## des plaques trop lisses, aux bords nets, et des talus bruns (gares pulsées, 01/01/2027). Les volumes percés n'y
## comptent pas : il est posé DANS le sien. Normales du maillage : celles du décor fin décrivent le terrain d'avant.
## Coordonnées de texture : uv_terrain.
func materiau_neige_edifice() -> ShaderMaterial:
	var hd: bool = _tex_normales != null and ((fin != null and fin.hd) or _normales_seules != null)
	# (mêmes photo au mètre et détail de neige que le sol voisin : sans eux, le bord de la plaque se voyait)
	var code: String = SHADER_TERRAIN
	if hd:
		code = ReliefAnneaux.code_hd(SHADER_TERRAIN).replace("vec3 n = normale_hd(pw.xz);", "vec3 n = normalize(nw);")
	elif _detail_seul:
		code = ReliefAnneaux.code_detail(SHADER_TERRAIN)
	var mat: ShaderMaterial = _shader(code)
	if hd:
		ReliefAnneaux.regler_hd(mat, _tex_normales, _tex_ortho_hd)
	elif _detail_seul:
		ReliefAnneaux.regler_detail_seul(mat)
	mat.set_meta("sans_volumes", true)
	mat.set_shader_parameter("ortho", _tex_ortho)
	mat.set_shader_parameter("piece", 1.0)
	mat.set_shader_parameter("trous", ImageTexture.create_from_image(Image.create_empty(1, 1, false, Image.FORMAT_R8)))
	mat.set_shader_parameter("talus_neige", 1.0)
	_hiver_mat(mat, true)
	return mat


static func uv_terrain(x: float, z: float) -> Vector2:
	return Vector2((x - ReliefDonnees.X_OUEST) / (ReliefDonnees.X_EST - ReliefDonnees.X_OUEST),
		(z - ReliefDonnees.Z_NORD) / (ReliefDonnees.Z_SUD - ReliefDonnees.Z_NORD))


## Pièces fines qui touchent la case de (x, z), dans l'ordre de _pieces : hauteur_sol en testait les ~65
## rectangles à chaque appel (skieurs des pistes, perches, joueur : ~5 µs l'appel, relevé du 17/11/2026).
const CASE_PIECES: float = 200.0
var _pieces_cases: Dictionary = {}     # Vector2i → PackedInt32Array
const _AUCUNE_PIECE: PackedInt32Array = []


## Index refait d'un coup par l'unique écrivain, juste après l'ajout de la pièce, puis échangé : les lignes qui se
## construisent sur un fil appellent hauteur_sol en même temps, et ne doivent jamais lire un index en cours de
## remplissage (un index refait à la demande, au premier appel venu, pouvait l'être par deux fils à la fois).
func _indexer_pieces() -> void:
	var d: Dictionary = {}
	for k in range(_pieces.size()):
		var r: Rect2 = _pieces[k][0]
		for cx in range(floori(r.position.x / CASE_PIECES), floori(r.end.x / CASE_PIECES) + 1):
			for cz in range(floori(r.position.y / CASE_PIECES), floori(r.end.y / CASE_PIECES) + 1):
				var c: Vector2i = Vector2i(cx, cz)
				var l: PackedInt32Array = d.get(c, PackedInt32Array())
				l.append(k)
				d[c] = l
	_pieces_cases = d


func _pieces_case(x: float, z: float) -> PackedInt32Array:
	return _pieces_cases.get(Vector2i(floori(x / CASE_PIECES), floori(z / CASE_PIECES)), _AUCUNE_PIECE)


## Terrain affiché en (x, z) dans une pièce fine : [altitude, retiré (dans
## un bâtiment)] ; [NAN, false] hors des pièces. Pour les bancs.
func terrain_piece(x: float, z: float, ref: bool = false) -> Array:
	for k in _pieces_case(x, z):
		var pc: Array = _pieces[k]
		var r: Rect2 = pc[0]
		if not r.has_point(Vector2(x, z)):
			continue
		var nx: int = pc[1]
		var nz: int = pc[2]
		var fx: float = (x - r.position.x) / r.size.x * (nx - 1)
		var fz: float = (z - r.position.y) / r.size.y * (nz - 1)
		var j: int = clampi(int(fx), 0, nx - 2)
		var i: int = clampi(int(fz), 0, nz - 2)
		var u: float = fx - j
		var v: float = fz - i
		var hs: PackedFloat32Array = pc[5] if ref and pc.size() > 5 else pc[3]
		var h: float = lerpf(lerpf(hs[i * nx + j], hs[i * nx + j + 1], u),
			lerpf(hs[(i + 1) * nx + j], hs[(i + 1) * nx + j + 1], u), v)
		var img: Image = pc[4]
		if img.get_width() <= 1:
			return [h, false]
		var mx: int = clampi(int((x - r.position.x) * 4.0), 0, img.get_width() - 1)
		var mz: int = clampi(int((z - r.position.y) * 4.0), 0, img.get_height() - 1)
		return [h, img.get_pixel(mx, mz).r > 0.5]
	return [NAN, false]


## Trait ambre du tunnel et noms des lieux : en vue extérieure seulement
## (pas pour le skieur).
func montrer_trait(on: bool) -> void:
	if on == _trait_on:
		return
	_trait_on = on
	if _trait != null:
		_trait.visible = on


## Noms et altitudes des lieux (retour d'utilisateur du 19/11/2026 : « j'ai plus les noms et altitudes des
## sommets alentours ») : en vue extérieure, par-dessus tout ; pour le skieur dehors aussi, mais cachés par ce qui
## est devant (09/10/2026 : dessinés par-dessus tout, ils se voyaient à travers les parois de la rame).
var _lieux_etat: int = -1


func montrer_lieux(on: bool, profondeur: bool) -> void:
	var e: int = (1 if on else 0) + (2 if profondeur else 0)
	if e == _lieux_etat:
		return
	_lieux_etat = e
	for lab in get_children():
		if lab is Label3D and lab.is_in_group("relief_lieux"):
			(lab as Label3D).visible = on
			(lab as Label3D).no_depth_test = not profondeur


## Abscisses des deux rames : le trait du tunnel s'y interrompt.
func set_rames(s1: float, s2: float) -> void:
	for m in [_mat_trait, _mat_trait.next_pass if _mat_trait != null else null]:
		if m != null:
			m.set_shader_parameter("s_rame1", s1)
			m.set_shader_parameter("s_rame2", s2)


## Un Shader par code source, partagé par tous les matériaux qui l'emploient : chaque Shader neuf est un programme de
## plus à compiler et à garder sur la carte, même au code identique. Sur la PWA, chaque pièce fine des gares (une
## soixantaine, posées au fil de la partie) recevait le sien — compilation de plusieurs secondes sur iPad à
## l'arrivée près d'une gare (relevés du 21/11/2026 : 3,9 s aux Tufs, « après le script »), et 922 programmes au
## moment où la tablette a perdu son contexte WebGL.
var _shaders_code: Dictionary = {}


func _shader(code: String) -> ShaderMaterial:
	var sh: Shader = _shaders_code.get(code)
	if sh == null:
		sh = Shader.new()
		sh.code = TracesNeige.injecter(code)
		_shaders_code[code] = sh
	var m: ShaderMaterial = ShaderMaterial.new()
	m.shader = sh
	m.set_shader_parameter("gamma", _gamma())
	m.set_shader_parameter("brume", Vector3(BRUME.r, BRUME.g, BRUME.b))
	return m


func _instance(mesh: Mesh, nom: String) -> MeshInstance3D:
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.name = nom
	mi.mesh = mesh
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.layers = 1 | Cabin.LAYER_RELIEF
	add_child(mi)
	return mi


## Trait du tunnel : l'axe de bout en bout, tous les 10 m.
func _build_trait() -> void:
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var pts: PackedVector3Array = PackedVector3Array()
	var s: float = 0.0
	while s < PNConstants.LENGTH:
		pts.append(tunnel.transform_at(s).origin)
		s += 10.0
	pts.append(tunnel.transform_at(PNConstants.LENGTH).origin)
	for k in range(pts.size() - 1):
		var a: Vector3 = pts[k]
		var b: Vector3 = pts[k + 1]
		var sa: float = minf(k * 10.0, PNConstants.LENGTH)
		var sb: float = minf((k + 1) * 10.0, PNConstants.LENGTH)
		var t: Vector3 = (b - a).normalized()
		for e in [[a, -1.0, sa], [b, -1.0, sb], [b, 1.0, sb], [a, -1.0, sa], [b, 1.0, sb], [a, 1.0, sa]]:
			st.set_normal(t)
			st.set_uv(Vector2(e[1], e[2]))
			st.add_vertex(e[0])
	# plein là où il est à découvert, 45 % à travers la montagne
	_mat_trait = _shader(SHADER_TRAIT % ["", "couleur.a"])
	var rx: ShaderMaterial = _shader(SHADER_TRAIT % [", depth_test_disabled", "0.45"])
	_mat_trait.next_pass = rx
	st.set_material(_mat_trait)
	var mi: MeshInstance3D = _instance(st.commit(), "TraitTunnel")
	mi.extra_cull_margin = 50.0
	# construit en tâche de fond : s'il a déjà été masqué (skieur, vue
	# cabine), il doit NAÎTRE masqué (retour d'utilisateur, 11/10/2026 : « en
	# mode skieur, j'ai toujours le tracé orange du funi »)
	mi.visible = _trait_on
	_trait = mi


## Flancs du bloc détaillé (« jupe ») : de sa bordure jusqu'à Y_SOCLE, sous
## l'anneau lointain, colorés comme le bord de l'orthophoto — ils bouchent
## les écarts entre les deux maillages.
func _build_flancs() -> void:
	var mat: ShaderMaterial = _shader(SHADER_FLANC)
	mat.set_shader_parameter("ortho", _tex_ortho)
	mat.set_shader_parameter("bloc", Vector4(ReliefDonnees.X_OUEST, ReliefDonnees.Z_NORD,
		ReliefDonnees.X_EST, ReliefDonnees.Z_SUD))
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var nx: int = ReliefDonnees.NX
	var nz: int = ReliefDonnees.NZ
	var b0: Array = []
	var b1: Array = []
	var b2: Array = []
	var b3: Array = []
	for j in range(nx):
		b0.append(Vector2i(0, j))
		b2.append(Vector2i(nz - 1, nx - 1 - j))
	for i in range(nz):
		b1.append(Vector2i(i, nx - 1))
		b3.append(Vector2i(nz - 1 - i, 0))
	for bord in [b0, b1, b2, b3]:
		for k in range(bord.size() - 1):
			var a: Vector2i = bord[k]
			var b: Vector2i = bord[k + 1]
			var pa: Vector3 = Vector3(ReliefDonnees.X_OUEST + a.y * _dx, _h[a.x * nx + a.y], ReliefDonnees.Z_NORD + a.x * _dz)
			var pb: Vector3 = Vector3(ReliefDonnees.X_OUEST + b.y * _dx, _h[b.x * nx + b.y], ReliefDonnees.Z_NORD + b.x * _dz)
			var ua: Vector2 = Vector2(float(a.y) / (nx - 1), float(a.x) / (nz - 1))
			var ub: Vector2 = Vector2(float(b.y) / (nx - 1), float(b.x) / (nz - 1))
			var qa: Vector3 = Vector3(pa.x, Y_SOCLE, pa.z)
			var qb: Vector3 = Vector3(pb.x, Y_SOCLE, pb.z)
			for e in [[pa, ua], [pb, ub], [qb, ub], [pa, ua], [qb, ub], [qa, ua]]:
				st.set_uv(e[1])
				st.add_vertex(e[0])
	st.set_material(mat)
	_instance(st.commit(), "Flancs")


# --- Hiver et sol du skieur (07/10/2026) -----------------------------------------

var _mats_hiver: Array = []
var _hiver: float = 0.0
var _tex_pistes: Texture2D = null
var _pistes_cherchees: bool = false


func _hiver_mat(m: ShaderMaterial, pistes_ok: bool) -> void:
	if pistes_ok:
		if _tex_pistes == null and not _pistes_cherchees:
			_pistes_cherchees = true
			if DonneesStation.fichiers != null:
				# (station ouverte par la porte : son masque à elle, ou aucun — jamais celui du dossier du moteur)
				var im_p: Image = PistesPlus.masque("")
				if im_p != null:
					_tex_pistes = ImageTexture.create_from_image(im_p)
					TracesNeige.garder_masque(im_p)
			else:
				_tex_pistes = load("res://textures/web/pistes_masque.png" if OS.has_feature("web")
					else "res://textures/pistes_masque.png") as Texture2D
				if _tex_pistes != null:
					TracesNeige.garder_masque(_tex_pistes.get_image())
		if _tex_pistes != null:
			m.set_shader_parameter("pistes", _tex_pistes)
			m.set_shader_parameter("avec_pistes", 1.0)
	m.set_shader_parameter("hiver", _hiver)
	m.set_shader_parameter("limite_neige", ReliefDonnees.LIMITE_NEIGE)
	m.set_shader_parameter("leger", 1.0 if _leger else 0.0)
	_mats_hiver.append(m)
	if not _volumes.is_empty():
		_poser_volumes_sur(m)
	_ombres_sur(m)


## Abords des bâtiments sous la neige : le modèle de terrain garde des éclats presque verticaux au pied des murs, pris pour de la
## roche et peints avec l'ombre du bâtiment sur la photo (bosses noires d'Arc 1600 et de Belle Plagne, 29/12/2026). Ils vont dans
## l'opacité du masque des pistes. Rend la tâche à attendre (-1 : rien à faire) ; ensuite, `poser_abords`.
const MARGE_ABORDS: float = 4.0
var _abords: Array = [null]


## Déblai et raccord des gares enterrées (table GARAGES) : neige sur les talus, jamais la roche des pentes raides.
func contours_garages() -> Array:
	var r: Array = []
	var cands: Array = []
	_plats_garages({}, cands)
	for c in cands:
		for p in Geometry2D.offset_polygon(c["plat"][0], float(c["plat"][2])):
			r.append(p)
	return r


func calculer_abords(contours: Array) -> int:
	if _tex_pistes == null or contours.is_empty():
		return -1
	var im: Image = _tex_pistes.get_image()
	if im == null:
		return -1
	return WorkerThreadPool.add_task(_peindre_abords.bind(im, contours, _abords))


static func _peindre_abords(im: Image, contours: Array, boite: Array) -> void:
	if im.is_compressed() and im.decompress() != OK:
		return
	im.clear_mipmaps()
	im.convert(Image.FORMAT_L8)
	var l: int = im.get_width()
	var h: int = im.get_height()
	im.convert(Image.FORMAT_LA8)               # (L8 → alpha 255 partout : loin de tout bâtiment)
	var la: PackedByteArray = im.get_data()
	var kx: float = float(l) / (ReliefDonnees.X_EST - ReliefDonnees.X_OUEST)
	var kz: float = float(h) / (ReliefDonnees.Z_SUD - ReliefDonnees.Z_NORD)
	for pts: PackedVector2Array in contours:
		var r: Rect2 = Rect2(pts[0], Vector2.ZERO)
		for p in pts:
			r = r.expand(p)
		r = r.grow(MARGE_ABORDS)
		for py in range(maxi(int((r.position.y - ReliefDonnees.Z_NORD) * kz), 0), mini(int((r.end.y - ReliefDonnees.Z_NORD) * kz) + 1, h)):
			for px in range(maxi(int((r.position.x - ReliefDonnees.X_OUEST) * kx), 0), mini(int((r.end.x - ReliefDonnees.X_OUEST) * kx) + 1, l)):
				la[2 * (py * l + px) + 1] = 0
	boite[0] = Image.create_from_data(l, h, false, Image.FORMAT_LA8, la)


func poser_abords() -> void:
	if _abords[0] == null:
		return
	var t: ImageTexture = ImageTexture.create_from_image(_abords[0])
	for m in _mats_hiver:
		if (m as ShaderMaterial).get_shader_parameter("pistes") == _tex_pistes:
			(m as ShaderMaterial).set_shader_parameter("pistes", t)
	_tex_pistes = t
	_abords = [null]


## Neige, relief ombré et pistes damées (skieur jouable) : 1 ; été
## (photographie aérienne seule, vue extérieure) : 0.
## Ombres portées sur la neige (PC, cran 0) : le relief garde son aspect, sans éclairage ; une
## part de sa couleur passe en albédo, et le soleil dédié ne rend que cette part, sauf à l'ombre.
const OMBRE_FORCE: float = 0.45
const _ALBEDO_TERRAIN: String = "ALBEDO = pow(mix(c, pn_meteo.yzw, 1.0 - exp(-d * pn_meteo.x)) * pn_jour, vec3(gamma));"
var _shaders_ombres: Dictionary = {}     # shader d'origine → version qui reçoit l'ombre
var _ombres_permises: bool = false
var _ombres_force: float = 0.0


func _shader_ombres(sh: Shader) -> Shader:
	if _shaders_ombres.has(sh):
		return _shaders_ombres[sh]
	var code: String = sh.code
	if not code.contains(_ALBEDO_TERRAIN):
		_shaders_ombres[sh] = sh
		return sh
	code = code.replace("render_mode unshaded, fog_disabled, cull_disabled;",
		"render_mode fog_disabled, cull_disabled, ambient_light_disabled, specular_disabled;
uniform float ombre_k = 0.0;")
	code = code.replace(_ALBEDO_TERRAIN, "vec3 c_fin = pow(mix(c, pn_meteo.yzw, 1.0 - exp(-d * pn_meteo.x)) * pn_jour, vec3(gamma));
	ALBEDO = c_fin * ombre_k;
	EMISSION = c_fin * (1.0 - ombre_k);
	ROUGHNESS = 1.0;")
	code += "
void light() {
	if (LIGHT_IS_DIRECTIONAL) {
		DIFFUSE_LIGHT += ATTENUATION;
	}
}
"
	var s2: Shader = Shader.new()
	s2.code = code
	_shaders_ombres[sh] = s2
	_shaders_ombres[s2] = s2
	return s2


func _ombres_sur(m: ShaderMaterial) -> void:
	if not _ombres_permises or m.shader == null:
		return
	m.shader = _shader_ombres(m.shader)
	m.set_shader_parameter("ombre_k", _ombres_force)


## permises : shaders éclairés ou d'origine ; actives : le soleil dédié est allumé.
func set_ombres_portees(permises: bool, actives: bool) -> void:
	var force: float = OMBRE_FORCE if permises and actives else 0.0
	if permises == _ombres_permises and is_equal_approx(force, _ombres_force):
		return
	var retour: bool = _ombres_permises and not permises
	_ombres_permises = permises
	_ombres_force = force
	for m in _mats_hiver:
		var mat: ShaderMaterial = m
		if retour:
			for k in _shaders_ombres:
				if _shaders_ombres[k] == mat.shader and k != mat.shader:
					mat.shader = k
					break
		else:
			_ombres_sur(mat)


## Relief léger (crans ≥ 3, puces intégrées et petites cartes) : ni grain procédural de la neige, ni détail de près
## (bosses, sillons, paillettes, grain de roche et de paroi). La photo, les normales et l'ombrage restent : le relief
## garde sa lecture, il perd le grain qu'on ne voit qu'à quelques mètres.
var _leger: bool = false


func set_leger(oui: bool) -> void:
	if oui == _leger:
		return
	_leger = oui
	for m in _mats_hiver:
		(m as ShaderMaterial).set_shader_parameter("leger", 1.0 if oui else 0.0)
	if fin != null and fin.anneaux != null:
		fin.anneaux.regler_detail(not oui and fin.repli < ReliefFin.REPLI_MAX)
	elif _mat_terrain != null and not oui:
		_mat_terrain.set_shader_parameter("a_detail", 1.0 if ReliefAnneaux._tex_detail != null else 0.0)
	if _mat_terrain != null and oui:
		_mat_terrain.set_shader_parameter("a_detail", 0.0)
	print("[Relief] %s" % ("léger : sans grain ni détail de près" if oui else "détail complet"))


func set_hiver(f: float) -> void:
	if absf(f - _hiver) < 0.001:
		return
	_hiver = f
	for m in _mats_hiver:
		(m as ShaderMaterial).set_shader_parameter("hiver", f)


## Altitude du sol AFFICHÉ en (x, z) : la pièce fine d'une gare si l'on y
## est (hors bâtiments), sinon les triangles du bloc — le skieur glisse
## exactement sur ce qu'on voit.
## Sol sur lequel les lignes sont calculées : le même à tous les crans. Sur la maille à 50 m, le sol affiché
## bombe et se creuse de plusieurs mètres : la garde au sol relevait les pylônes un par un, câble en dents
## de scie et angles à l'arrivée en gare (Loyes P15-P17, Fontaine Froide P9-P10).
func hauteur_ligne(x: float, z: float) -> float:
	if _pas <= 1 or _h25.is_empty() or _etape < 1:
		return hauteur_relief(x, z)
	for k in _pieces_case(x, z):
		if (_pieces[k][0] as Rect2).has_point(Vector2(x, z)):
			return hauteur_relief(x, z)
	# (trace d'un TKD : le sol affiché, fin — là où la trace colle au relief (rien de relevé), le relief à 25 m passait
	# jusqu'à 5 m au-dessus de la neige, des bosses fantômes sous le câble : pylônes relevés à 6,5 m et câble à 8-9 m
	# des hanches au Chardonnet et à la Combe Folle, la perche ne tenait plus le skieur, 28/11/2026)
	# (le sol affiché y est à 25 m quoi qu'il arrive — trace redécoupée, _raffiner_gares — : la fenêtre fine ne le change
	# pas ; avant, à 50 m au calcul de la ligne puis à 25 m la fenêtre passée, les têtes des pylônes du Chardonnet
	# sortaient de 1 à 3 m de la neige : « on skie quasiment en haut du pylône », 28/11/2026)
	if couloirs != null and couloirs.sur_trace(x, z):
		return hauteur_relief(x, z)
	var h25: float = _tri_sur(_h25, x, z, 1)
	if couloirs != null:
		var hc2: float = couloirs.hauteur(x, z, h25)
		if not is_nan(hc2):
			return hc2
	return h25


## Relief de base (sans couloir) sous les traces des TKD, tel qu'affiché : à 25 m (maille à 50 m : la trace y est
## toujours redécoupée, _raffiner_gares), sinon le relief affiché (CouloirsTkd._base).
func hauteur_sol_fenetre(x: float, z: float) -> float:
	if _pas > 1 and not _h25.is_empty() and (fin == null or not fin.fine_ici(x, z)):
		return _tri_sur(_h25, x, z, 1)
	return _hauteur_tri(x, z)


## Le sol qu'on voit et qu'on touche : terrain posé par un édifice, sinon le relief de la station. LA fonction à appeler
## pour poser ou suivre quelque chose (skieur, dépose, jalon, dameuse, joueur du réseau).
func hauteur_sol(x: float, z: float) -> float:
	if _sols_rect.has_point(Vector2(x, z)):
		var he: float = sol_edifices(x, z)
		if not is_nan(he):
			return he
	return hauteur_relief(x, z)


## Le relief de la station seul (pièces fines des gares et traces comprises), sans les terrains posés par les édifices.
func hauteur_relief(x: float, z: float) -> float:
	if _etape < 1:
		return -INF
	for k in _pieces_case(x, z):
		if (_pieces[k][0] as Rect2).has_point(Vector2(x, z)):
			var tp: Array = terrain_piece(x, z)
			if not is_nan(float(tp[0])):
				return float(tp[0])
	var hb: float = _hauteur_tri(x, z)
	if couloirs != null:
		# (trace damée d'un TKD : déblai et remblai, le relief de base percé dessous)
		var hc: float = couloirs.hauteur(x, z, hb)
		if not is_nan(hc):
			return hc
	return hb


## Terrains posés par la station autour d'un édifice (pièce « relief » solide, EdificesDomaine) : le relief y est percé,
## c'est eux qu'on voit et qu'on touche. hauteur_sol les connaît ; hauteur_ligne et hauteur_sol_ref non (les lignes et le
## balisage sont calculés avant eux : le balisage est reposé dessus par sol_modifie et ecart_sol).
## [clé, emprise en plan, repère inverse, nx, nz, pas, hauteurs (< 0 : trou), altitude] ; repère : premier nœud à l'origine.
var _sols_edifices: Array = []
var _sols_rect: Rect2 = Rect2()          # leur emprise commune (vide : aucun)


func poser_sol_edifice(cle: String, pose: Transform3D, nx: int, nz: int, pas: float, hs: PackedFloat32Array) -> void:
	var r: Rect2 = Rect2(pose.origin.x, pose.origin.z, 0.0, 0.0)
	for q in [Vector3((nx - 1) * pas, 0, 0), Vector3(0, 0, (nz - 1) * pas), Vector3((nx - 1) * pas, 0, (nz - 1) * pas)]:
		var w: Vector3 = pose * (q as Vector3)
		r = r.expand(Vector2(w.x, w.z))
	# (tableau refait et non complété : d'autres fils le lisent)
	_sols_edifices = _sols_edifices.filter(func(e: Array) -> bool: return e[0] != cle) + [[cle, r, pose.affine_inverse(), nx, nz, pas, hs, pose.origin.y]]
	_sols_rect = r if _sols_edifices.size() == 1 else _sols_rect.merge(r)
	sol_modifie.emit(r)


func retirer_sol_edifice(cle: String) -> void:
	for e in _sols_edifices:
		if e[0] == cle:
			_sols_edifices = _sols_edifices.filter(func(q: Array) -> bool: return q[0] != cle)
			sol_modifie.emit(e[1])
			return


## Emprises en plan de ces terrains.
func rects_sols_edifices() -> Array:
	return _sols_edifices.map(func(e: Array) -> Rect2: return e[1])


## Hauteur du terrain d'édifice en (x, z), NAN s'il n'y en a pas.
func sol_edifices(x: float, z: float) -> float:
	for e in _sols_edifices:
		if (e[1] as Rect2).has_point(Vector2(x, z)):
			var h: float = _sol_edifice(e, x, z)
			if not is_nan(h):
				return h
	return NAN


## Hauteur de ce terrain en (x, z), sur les mêmes triangles que le dessin ; NAN dehors ou dans un trou.
func _sol_edifice(e: Array, x: float, z: float) -> float:
	var q: Vector3 = (e[2] as Transform3D) * Vector3(x, 0.0, z)
	var u: float = q.x / float(e[5])
	var v: float = q.z / float(e[5])
	var i: int = floori(u)
	var j: int = floori(v)
	var nx: int = e[3]
	if i < 0 or j < 0 or i >= nx - 1 or j >= int(e[4]) - 1:
		return NAN
	var hs: PackedFloat32Array = e[6]
	var a: float = hs[j * nx + i]
	var b: float = hs[j * nx + i + 1]
	var c: float = hs[(j + 1) * nx + i]
	var d: float = hs[(j + 1) * nx + i + 1]
	if minf(minf(a, b), minf(c, d)) < 0.0:
		return NAN
	u -= i
	v -= j
	return float(e[7]) + (a + (b - a) * u + (d - b) * v if u >= v else a + (c - a) * v + (d - c) * u)


## Normale lissée du sol (différences centrées sur ± e mètres).
func normale_sol(x: float, z: float, e: float = 3.0) -> Vector3:
	var gx: float = (hauteur_sol(x + e, z) - hauteur_sol(x - e, z)) / (2.0 * e)
	var gz: float = (hauteur_sol(x, z + e) - hauteur_sol(x, z - e)) / (2.0 * e)
	return Vector3(-gx, 1.0, -gz).normalized()


## Le point (x, z) est-il dans l'emprise du relief détaillé ?
func dans_le_bloc(x: float, z: float, marge: float = 30.0) -> bool:
	return x > ReliefDonnees.X_OUEST + marge and x < ReliefDonnees.X_EST - marge \
		and z > ReliefDonnees.Z_NORD + marge and z < ReliefDonnees.Z_SUD - marge


## Altitude du terrain (m) au point (x, z) du repère du jeu, bilinéaire,
## dans le bloc détaillé (−INF tant qu'il n'est pas décodé).
func hauteur(x: float, z: float) -> float:
	if _etape < 1:
		return -INF
	return _hauteur_bloc(x, z)


func _hauteur_bloc(x: float, z: float) -> float:
	if fin != null and fin.fine_ici(x, z):
		return fin.hauteur(x, z)
	var fx: float = clampf((x - ReliefDonnees.X_OUEST) / _dx, 0.0, ReliefDonnees.NX - 1.001)
	var fz: float = clampf((z - ReliefDonnees.Z_NORD) / _dz, 0.0, ReliefDonnees.NZ - 1.001)
	var i: int = int(fz)
	var j: int = int(fx)
	var u: float = fx - j
	var v: float = fz - i
	var n: int = ReliefDonnees.NX
	return lerpf(lerpf(_h[i * n + j], _h[i * n + j + 1], u),
		lerpf(_h[(i + 1) * n + j], _h[(i + 1) * n + j + 1], u), v)


## Altitude partout : bloc détaillé, sinon anneau lointain.
func hauteur_partout(x: float, z: float) -> float:
	if _etape < 1:
		return -INF
	if x >= ReliefDonnees.X_OUEST and x <= ReliefDonnees.X_EST \
			and z >= ReliefDonnees.Z_NORD and z <= ReliefDonnees.Z_SUD:
		return _hauteur_bloc(x, z)
	var n: int = ReliefLointainDonnees.N
	var pas: float = ReliefLointainDonnees.PAS
	var fx: float = clampf((x - ReliefLointainDonnees.X_OUEST) / pas, 0.0, n - 1.001)
	var fz: float = clampf((z - ReliefLointainDonnees.Z_NORD) / pas, 0.0, n - 1.001)
	var i: int = int(fz)
	var j: int = int(fx)
	var u: float = fx - j
	var v: float = fz - i
	return lerpf(lerpf(_hl[i * n + j], _hl[i * n + j + 1], u),
		lerpf(_hl[(i + 1) * n + j], _hl[(i + 1) * n + j + 1], u), v)


func _gamma() -> float:
	return GAMMA_WEB if RenderingServer.get_current_rendering_method() == "gl_compatibility" else 1.0


func _build_lieux() -> void:
	for l in ReliefDonnees.LIEUX:
		var lab: Label3D = Label3D.new()
		var nom: String = l[0]
		lab.text = nom if int(l[3]) == 0 else "%s\n%d m" % [nom, int(l[3])]
		lab.font_size = 34
		lab.outline_size = 10
		lab.modulate = Color(1.0, 1.0, 1.0)
		lab.outline_modulate = Color(0.05, 0.08, 0.15)
		lab.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		lab.fixed_size = true
		lab.pixel_size = 0.0009
		lab.no_depth_test = true
		lab.render_priority = 2
		lab.position = Vector3(l[1], hauteur(l[1], l[2]) + 40.0, l[2])
		lab.add_to_group("relief_lieux")
		lab.visible = false              # montrer_lieux
		add_child(lab)
