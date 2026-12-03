// Façades des chalets et résidences (DecorPC) : matières procédurales en coordonnées du monde, sans image.
// genre 7 : vitre (éclairée la nuit, fenêtre par fenêtre).
// genre : 0 bardage de bois horizontal, 1 bois vertical, 2 pierre maçonnée, 3 crépi, 4 neige de toit, 5 poutre, 6 lauze.
shader_type spatial;
render_mode cull_back, diffuse_burley, specular_schlick_ggx;

uniform int genre = 0;
global uniform vec3 pn_jour;
uniform vec3 teinte : source_color = vec3(0.45, 0.27, 0.14);
uniform vec3 teinte2 : source_color = vec3(0.30, 0.17, 0.09);

varying vec3 p_monde;
varying vec3 n_monde;

void vertex() {
	p_monde = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	n_monde = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

float h1(float x) { return fract(sin(x * 127.1) * 43758.5453); }
float h2(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float bruit(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h2(i), h2(i + vec2(1, 0)), f.x), mix(h2(i + vec2(0, 1)), h2(i + vec2(1, 1)), f.x), f.y);
}

void fragment() {
	// abscisse le long du mur : horizontale, perpendiculaire à la normale
	vec2 t = normalize(vec2(-n_monde.z, n_monde.x) + vec2(1e-4, 0.0));
	float u = dot(p_monde.xz, t);
	float v = p_monde.y;
	if (abs(n_monde.y) > 0.7) { u = p_monde.x; v = p_monde.z; }
	float loin = clamp(length(VERTEX) / 180.0, 0.0, 1.0);      // détails fondus au loin (pas de moiré)
	float lj = dot(pn_jour, vec3(0.30, 0.59, 0.11));
	float nuit = 1.0 - smoothstep(0.10, 0.45, lj);
	vec3 lueur = vec3(0.0);
	vec3 c = teinte;
	float rugueux = 0.85;
	float creux = 0.0;
	if (genre == 0 || genre == 1 || genre == 5) {
		float l = genre == 1 ? 0.16 : (genre == 5 ? 0.6 : 0.20);
		float a = genre == 1 ? u : v;
		float b = genre == 1 ? v : u;
		float rang = floor(a / l);
		float f = fract(a / l);
		// planches de longueurs inégales, teinte propre, veines et fil
		float dec = h1(rang) * 4.0;
		float planche = floor((b + dec) / 3.2);
		float ton = h2(vec2(rang, planche));
		float veine = bruit(vec2(b * 1.3 + ton * 30.0, a * 34.0)) * 0.6 + bruit(vec2(b * 5.0, a * 90.0)) * 0.4;
		c = mix(teinte2, teinte, 0.35 + 0.65 * ton);
		c *= mix(0.80 + 0.34 * veine, 1.0, loin);
		float joint = smoothstep(0.0, 0.07, f) * smoothstep(1.0, 0.95, f);
		float bout = smoothstep(0.0, 0.006, abs(fract((b + dec) / 3.2) - 0.0)) ;
		creux = (1.0 - joint * bout) * (1.0 - loin);
		c *= 1.0 - 0.62 * creux;
		// délavage du bas, coulures grises du soleil
		c = mix(c, vec3(dot(c, vec3(0.33))) * vec3(1.05, 1.0, 0.95), 0.22 * bruit(vec2(u * 0.35, v * 0.12)));
	} else if (genre == 2) {
		// moellons : cellules décalées, joints de mortier clairs
		vec2 q = vec2(u / 0.52, v / 0.28);
		q.x += 0.5 * mod(floor(q.y), 2.0) + 0.25 * h1(floor(q.y));
		vec2 ce = floor(q);
		vec2 fr = fract(q);
		float bo = min(min(fr.x, 1.0 - fr.x) * 1.8, min(fr.y, 1.0 - fr.y));
		bo += 0.05 * (bruit(q * 6.0) - 0.5);
		float ton = h2(ce);
		c = mix(teinte2, teinte, ton);
		c = mix(c, c * vec3(1.06, 1.0, 0.90), step(0.7, h2(ce + 3.0)));
		c *= mix(0.82 + 0.36 * bruit(vec2(u, v) * 22.0), 1.0, loin);
		float jt = 1.0 - smoothstep(0.03, 0.09, bo);
		c = mix(c, vec3(0.62, 0.60, 0.56), jt * 0.75 * (1.0 - 0.6 * loin));
		creux = jt * (1.0 - loin);
		rugueux = 0.95;
	} else if (genre == 3) {
		c *= 0.93 + 0.10 * bruit(vec2(u, v) * 9.0) + 0.05 * bruit(vec2(u, v) * 60.0) * (1.0 - loin);
		rugueux = 0.97;
	} else if (genre == 7) {
		// une fenêtre : cellule d'environ une pièce ; 55 % allumées, teinte propre, rideaux
		vec2 ce = floor(vec2(u / 1.5, v / 2.9));
		float t1 = h2(ce + floor(p_monde.xz / 60.0));
		c = vec3(0.10, 0.13, 0.17);
		rugueux = 0.12;
		vec3 ton = mix(vec3(1.0, 0.50, 0.17), vec3(1.0, 0.68, 0.36), h2(ce + 7.0));
		float rideau = 0.75 + 0.25 * smoothstep(0.1, 0.5, abs(fract(u / 1.5) - 0.5));
		lueur = ton * step(0.45, t1) * rideau * (0.55 + 0.5 * h2(ce + 3.0)) * nuit * 0.85;
	} else if (genre == 4) {
		c = vec3(0.95, 0.96, 0.99) * (0.96 + 0.05 * bruit(p_monde.xz * 1.5));
		rugueux = 0.9;
	} else {
		vec2 q = vec2(u / 0.45, v / 0.30);
		q.x += 0.5 * mod(floor(q.y), 2.0);
		c = mix(teinte2, teinte, h2(floor(q)));
		c *= 1.0 - 0.45 * (1.0 - smoothstep(0.0, 0.10, fract(q.y))) * (1.0 - loin);
	}
	// la nuit, les façades et la neige des toits ne sont pas plus claires que la neige du sol
	ALBEDO = c * mix(1.0, genre == 4 ? 0.45 : 0.6, nuit);
	// (même clarté de nuit que le relief, qui est non éclairé et teinté par pn_jour)
	EMISSION = lueur + (genre == 7 ? vec3(0.0) : c * pn_jour * nuit * 0.40);
	ROUGHNESS = rugueux;
	METALLIC = 0.0;
	SPECULAR = 0.25;
	// (joints légèrement ombrés, sans relief réel)
	AO = 1.0 - 0.5 * creux;
	AO_LIGHT_AFFECT = 0.4;
}
