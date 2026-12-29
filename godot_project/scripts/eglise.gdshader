// Églises et chapelles (Eglises) : une seule matière pour toutes, procédurale, en coordonnées du monde, sans image.
// Genre dans l'alpha de la couleur des sommets ((genre + 0,5) / 16), teinte dans sa couleur :
// 0 bois horizontal, 1 bois vertical, 2 pierre, 3 enduit, 4 neige, 5 bois sombre, 6 lauze, 7 vitrail cintré, 8 tavaillons,
// 9 tôle à joints debout, 10 écailles de métal (bulbes), 11 horloge, 12 cadran solaire peint, 13 baie d'abat-son,
// 14 ardoise, 15 porte de bois cintrée.
// Genres 7, 11, 12, 13, 15 : UV en mètres (x depuis le milieu, y depuis le bas), UV2 = (demi-largeur, hauteur) ;
// hauteur nulle : rond (oculus) de rayon UV2.x.
// La nuit : façade éclairée d'en bas par des projecteurs (lumière cuite, aucune vraie lampe), coupée à 1 h (`eclaire`).
shader_type spatial;
render_mode cull_back, diffuse_burley, specular_schlick_ggx;

// Le rendu du web assombrit l'image en sortie : même correction que les façades (facade.gdshader) et le relief.
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
const float GAMMA_IMAGE = 0.625;
#else
const float GAMMA_IMAGE = 1.0;
#endif

global uniform vec3 pn_jour;
global uniform vec3 pn_soleil;
uniform float eclaire = 1.0;
uniform float heure = 10.0;

varying vec3 p_monde;
varying vec3 n_monde;
varying float haut;

void vertex() {
	p_monde = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	n_monde = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	haut = VERTEX.y;
}

float h1(float x) { return fract(sin(x * 127.1) * 43758.5453); }
float h2(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float bruit(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h2(i), h2(i + vec2(1, 0)), f.x), mix(h2(i + vec2(0, 1)), h2(i + vec2(1, 1)), f.x), f.y);
}
// distance signée (m) au bord d'une baie cintrée (négative dedans)
float cintre(vec2 q, vec2 t) {
	if (t.y <= 0.0) { return length(q) - t.x; }
	float naiss = t.y - t.x;
	return q.y > naiss ? length(q - vec2(0.0, naiss)) - t.x : max(abs(q.x) - t.x, -q.y);
}
float aiguille(vec2 q, float a, float l, float e) {
	vec2 d = vec2(sin(a), cos(a));
	float s = dot(q, d);
	return step(-0.12 * l, s) * step(s, l) * step(abs(dot(q, vec2(d.y, -d.x))), e);
}

void fragment() {
	vec2 t = normalize(vec2(-n_monde.z, n_monde.x) + vec2(1e-4, 0.0));
	float u = dot(p_monde.xz, t);
	float v = p_monde.y;
	if (abs(n_monde.y) > 0.92) { u = p_monde.x; v = p_monde.z; }
	float d_oeil = length(VERTEX);
	float loin = clamp(d_oeil / 180.0, 0.0, 1.0);
	float nuit = 1.0 - smoothstep(0.10, 0.45, dot(pn_jour, vec3(0.30, 0.59, 0.11)));
	int g = int(floor(COLOR.a * 16.0));
	vec3 teinte = pow(COLOR.rgb, vec3(2.2));
	teinte = mix(vec3(dot(teinte, vec3(0.21, 0.72, 0.07))), teinte, 0.62);      // (la courbe de sortie du jeu ravive les teintes)
	vec3 c = teinte;
	vec3 lueur = vec3(0.0);
	float rugueux = 0.9;
	float metal = 0.0;
	float creux = 0.0;
	float plein = 1.0;                          // part du mur éclairé par les projecteurs
	bool toit = g == 6 || g == 8 || g == 9 || g == 10 || g == 14;
	if (g == 0 || g == 1 || g == 5) {
		float a = g == 1 ? u : v;
		float b = g == 1 ? v : u;
		float l = g == 5 ? 0.5 : 0.18;
		float f = fract(a / l);
		float ton = h2(vec2(floor(a / l), floor((b + 4.0 * h1(floor(a / l))) / 3.2)));
		c *= 0.80 + 0.28 * ton;
		c *= mix(0.86 + 0.24 * bruit(vec2(b * 1.3 + ton * 30.0, a * 34.0)), 1.0, loin);
		creux = (1.0 - smoothstep(0.0, 0.08, f)) * (1.0 - loin);
		c *= 1.0 - 0.55 * creux;
	} else if (g == 2) {
		// moellons : rangs et joints déformés, jamais un mur de briques
		vec2 q = vec2(u / 0.58, v / 0.31) + 0.9 * (vec2(bruit(vec2(u, v) * 1.7), bruit(vec2(v, u) * 1.4 + 7.0)) - 0.5);
		q.x += 0.5 * mod(floor(q.y), 2.0) + 0.25 * h1(floor(q.y));
		vec2 fr = fract(q);
		float bo = min(min(fr.x, 1.0 - fr.x) * 1.8, min(fr.y, 1.0 - fr.y)) + 0.05 * (bruit(q * 6.0) - 0.5);
		float ton = h2(floor(q));
		c *= 0.60 + 0.44 * ton;
		c = mix(c, c * vec3(1.08, 1.0, 0.88), step(0.7, h2(floor(q) + 3.0)));
		c *= mix(0.86 + 0.28 * bruit(vec2(u, v) * 22.0), 1.0, loin);
		float jt = 1.0 - smoothstep(0.03, 0.10, bo);
		c = mix(c, mix(teinte, vec3(0.50, 0.48, 0.44), 0.5), jt * 0.7 * (1.0 - 0.6 * loin));
		creux = 0.6 * jt * (1.0 - loin);
	} else if (g == 3) {
		c *= 0.80;                              // (un crépi blanc reste sous la neige)
		c *= 0.92 + 0.10 * bruit(vec2(u, v) * 7.0) + 0.05 * bruit(vec2(u, v) * 55.0) * (1.0 - loin);
		c *= 0.93 + 0.07 * bruit(vec2(u * 0.8, v * 0.13));
		c *= 1.0 - 0.13 * smoothstep(1.4, 0.0, haut) * (0.4 + 0.6 * bruit(vec2(u * 1.7, 3.0)));
	} else if (g == 4) {
		c = vec3(0.95, 0.96, 0.99) * (0.96 + 0.05 * bruit(p_monde.xz * 1.5));
	} else if (g == 6 || g == 8 || g == 14) {
		vec2 pas = g == 6 ? vec2(0.55, 0.30) : (g == 8 ? vec2(0.11, 0.16) : vec2(0.24, 0.14));
		// (le long de la pente, et non en altitude : les rangs gardent leur hauteur sur un toit plat)
		float vv = v / max(sqrt(max(1.0 - n_monde.y * n_monde.y, 0.0)), 0.25);
		vec2 q = vec2(u, vv) / pas;
		q.x += 0.5 * mod(floor(q.y), 2.0) + 0.3 * h1(floor(q.y));
		c *= mix(0.72 + 0.50 * h2(floor(q)), 0.97, loin * (g == 6 ? 0.6 : 0.9));
		creux = max(1.0 - smoothstep(0.0, 0.16, fract(q.y)), 0.7 * (1.0 - smoothstep(0.0, 0.08, fract(q.x)))) * (1.0 - loin);
		c *= 1.0 - 0.45 * creux;
		rugueux = g == 14 ? 0.6 : 0.95;
	} else if (g == 9) {
		float f = fract(u / 0.45);
		c *= 0.93 + 0.07 * h1(floor(u / 0.45));
		creux = (1.0 - smoothstep(0.0, 0.07, f)) * (1.0 - loin);
		c *= 1.0 - 0.35 * creux + 0.16 * smoothstep(0.90, 0.97, f) * (1.0 - loin);
		rugueux = 0.5;
		metal = 0.25;
	} else if (g == 10) {
		// écailles en losange, coulures plus claires, reflet doux du fer-blanc ou du cuivre
		vec2 q = vec2(u + v * 0.8, u - v * 0.8) / 0.42;
		vec2 f = fract(q);
		creux = max(1.0 - smoothstep(0.0, 0.07, f.x), 1.0 - smoothstep(0.0, 0.07, f.y)) * (1.0 - loin);
		c *= (0.90 + 0.14 * h2(floor(q)) * (1.0 - 0.7 * loin)) * (1.0 - 0.30 * creux);
		c = mix(c, c * 1.22, 0.5 * bruit(vec2(u * 2.2, v * 0.25)));
		rugueux = 0.42;
		metal = 0.35;
	} else if (g == 7 || g == 13 || g == 15) {
		vec2 q = UV;
		float s = cintre(q, UV2);
		plein = 0.0;
		if (g == 7) {
			// vitrail : plombs en losanges, tons de bleu, de rouge et d'or ; éteint le jour, à peine éclairé du dedans la nuit
			vec2 lo = vec2(q.x + q.y * 0.62, q.x - q.y * 0.62) / 0.26;
			float r = h2(floor(lo));
			vec3 ver = mix(vec3(0.10, 0.17, 0.46), vec3(0.55, 0.09, 0.07), step(0.50, r));
			ver = mix(ver, vec3(0.80, 0.55, 0.16), step(0.74, r));
			ver = mix(ver, vec3(0.62, 0.66, 0.60), step(0.86, r));
			float pb = min(min(fract(lo.x), 1.0 - fract(lo.x)), min(fract(lo.y), 1.0 - fract(lo.y)));
			float plomb = (1.0 - smoothstep(0.02, 0.09, pb)) * (1.0 - loin);
			float bord = smoothstep(0.0, -0.09, s);
			ver = mix(ver, vec3(0.36, 0.30, 0.28), 0.65 * loin);
			c = mix(vec3(0.025, 0.03, 0.04), ver * 0.13, 0.75) * (1.0 - 0.7 * plomb);
			lueur = (ver + 0.10) * (1.0 - plomb) * bord * 0.34 * eclaire * nuit;
			rugueux = 0.25;
		} else if (g == 13) {
			// abat-son : lames inclinées, sombres dessous
			float f = fract(q.y / 0.24);
			c = vec3(0.12, 0.095, 0.075) * mix(0.35 + 0.95 * f, 0.62, loin);
		} else {
			c = vec3(0.17, 0.085, 0.04) * (0.80 + 0.30 * h1(floor(q.x / 0.14)));
			c *= 1.0 - 0.6 * (1.0 - smoothstep(0.0, 0.035, abs(q.x))) - 0.35 * (1.0 - smoothstep(0.0, 0.03, abs(fract(q.y / 0.8) - 0.5) * 0.8 - 0.30)) * (1.0 - loin);
			plein = 1.0;
		}
		// encadrement de pierre claire, puis le mur (teinte du sommet)
		float cadre = smoothstep(-0.005, 0.01, s);
		if (cadre > 0.5) {
			float ext = step(0.17, s);
			c = mix(vec3(0.42, 0.39, 0.34), teinte * 0.80, ext);
			c *= 0.94 + 0.10 * bruit(vec2(u, v) * 7.0);
			lueur = vec3(0.0);
			plein = 1.0;
			rugueux = 0.9;
		} else {
			c *= 1.0 - 0.45 * smoothstep(-0.10, 0.0, s);
		}
	} else if (g == 11) {
		// cadran d'horloge à l'heure du jeu (UV2.x : rayon)
		vec2 q = UV / UV2.x;
		float r = length(q);
		float an = atan(q.x, q.y);
		float chi = step(0.70, r) * step(r, 0.90) * step(abs(fract(an / 6.28318 * 12.0 + 0.5) - 0.5), 0.10);
		float enc = max(max(chi, step(0.94, r)), max(aiguille(q, heure / 12.0 * 6.28318, 0.50, 0.05), aiguille(q, fract(heure) * 6.28318, 0.80, 0.035)));
		if (r > 1.0) { discard; }
		c = mix(teinte, vec3(0.03, 0.03, 0.035), enc);
		lueur = vec3(1.0, 0.86, 0.62) * (1.0 - enc) * 0.30 * eclaire * nuit;
		plein = 0.0;
	} else if (g == 12) {
		// cadran solaire peint : fond clair, lignes d'heures, filet ocre, style de fer et son ombre vraie
		vec2 q = vec2(UV.x / UV2.x, UV.y / UV2.y);
		vec2 o = vec2(UV.x, UV.y - 0.86 * UV2.y);
		float r = length(o);
		float an = atan(o.x, -o.y);
		float li = step(abs(fract(an / 0.2618 + 0.5) - 0.5) * 0.2618 * r, 0.012) * step(0.18 * UV2.y, r) * step(abs(an), 1.4);
		float filet = step(0.90, max(abs(q.x), abs(q.y * 2.0 - 1.0)));
		c = mix(teinte, vec3(0.24, 0.10, 0.06), li * (1.0 - loin));
		c = mix(c, vec3(0.50, 0.24, 0.10), filet);
		vec3 so = normalize(pn_soleil);
		vec3 tg = vec3(-n_monde.z, 0.0, n_monde.x);
		float prof = dot(so, n_monde);
		if (prof > 0.02) {
			vec2 dir = -vec2(dot(so, tg), so.y) / prof;
			dir = normalize(dir + vec2(0.0, 0.0001));
			float s = dot(o, dir);
			c *= 1.0 - 0.7 * step(0.0, s) * step(s, 0.62 * UV2.y) * step(abs(dot(o, vec2(dir.y, -dir.x))), 0.02);
		}
	}
	if (toit) {
		// neige tenue par la pente : pleine sous 38 degrés, par plaques jusqu'à 55, rien sur un bulbe ou une flèche
		float ne = smoothstep(0.62, 0.78, n_monde.y + 0.10 * (bruit(vec2(u * 0.7, v * 0.35)) - 0.5) + 0.12 * (bruit(vec2(u * 3.1, v * 1.1)) - 0.5) * (1.0 - 0.6 * loin));
		c = mix(c, vec3(0.93, 0.94, 0.98), ne);
		rugueux = mix(rugueux, 0.9, ne);
		metal *= 1.0 - ne;
		// (une flèche ou un bulbe reçoit les projecteurs du clocher ; un toit de nef, presque rien)
		plein = mix(0.9, 0.25, smoothstep(0.35, 0.65, n_monde.y));
	}
	if (g == 4) { plein = 0.10; }
	// (la nuit, même loi que les façades des villages : facade.gdshader)
	float loi = 0.36 + 0.74 * max(dot(normalize(n_monde), normalize(pn_soleil)), 0.0);
	vec3 c_nuit = c;
	if (g != 4) {
		float lc = max(dot(c, vec3(0.21, 0.72, 0.07)), 1e-4);
		// (plus tassé que les villages : la pierre et les flèches sombres se détachent du ciel, toujours sous la neige)
		c_nuit = mix(vec3(lc), c, 0.45) * (pow(lc, 0.13) * 0.97 / lc) * (1.0 - step(0.0, -plein) * 0.75);
		float loi_neige = 0.36 + 0.74 * max(normalize(pn_soleil).y, 0.0);
		loi = clamp(loi, 0.92 * loi_neige, loi_neige);
	}
	float k_lampes = g == 4 ? 0.06 : 0.35;
	ALBEDO = pow(max(mix(c, c_nuit, nuit), 0.0), vec3(GAMMA_IMAGE)) * mix(1.0, k_lampes, nuit);
	// projecteurs au pied des murs : clarté qui tombe avec la hauteur, puis un rappel dans le clocher
	float proj = 0.30 * exp(-max(haut, 0.0) / 9.0) + 0.20 * smoothstep(8.0, 16.0, haut) * exp(-max(haut - 16.0, 0.0) / 14.0);
	proj *= plein * (0.45 + 0.55 * smoothstep(0.5, -0.2, n_monde.y)) * (0.75 + 0.25 * bruit(vec2(u * 0.35, 1.0)));
	EMISSION = pow(max(lueur + (c_nuit * pn_jour * loi * (1.0 - k_lampes) + mix(c, c_nuit, 0.45) * vec3(1.0, 0.80, 0.54) * proj * eclaire) * nuit, 0.0), vec3(GAMMA_IMAGE));
	ROUGHNESS = rugueux;
	METALLIC = metal * (1.0 - nuit);
	SPECULAR = 0.3;
	AO = 1.0 - 0.5 * creux;
	AO_LIGHT_AFFECT = 0.4;
}
