// Façades des chalets et résidences (DecorPC) : matières procédurales en coordonnées du monde, sans image.
// genre 7 : fenêtre entière sur un seul rectangle : dormant, petits bois, rideaux, lumière du soir propre à chaque
// fenêtre (UV2 : deux tirages), volets ouverts de part et d'autre (UV.x hors de 0..1, couleur des sommets).
// genre 8 : tavaillons. genre 9 : tôle à joints debout. genre −1 (matière unique des bâtiments) : le genre est dans l'alpha de la couleur des sommets
// ((genre + 0,5) / 16), la teinte dans sa couleur.
// Couleur des sommets : teinte du bâtiment, multipliée.
// genre : 0 bardage de bois horizontal, 1 bois vertical, 2 pierre maçonnée, 3 crépi, 4 neige de toit, 5 poutre, 6 lauze.
shader_type spatial;
render_mode cull_back, diffuse_burley, specular_schlick_ggx;

// Le rendu du web assombrit l'image en sortie ; le relief se corrige par la même puissance (ReliefBuilder.GAMMA_WEB).
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
const float GAMMA_IMAGE = 0.625;
// Le jour, les murs y sortaient à 0,2–0,7 fois leur clarté sur PC (la neige, elle, était juste) : il y manque une lumière
// d'appoint presque constante, réglée sur les mêmes vues prises sur PC (28/12/2026).
const float APPOINT_JOUR = 0.15;
#else
const float GAMMA_IMAGE = 1.0;
const float APPOINT_JOUR = 0.0;
#endif

uniform int genre = 0;
global uniform vec3 pn_jour;
global uniform vec3 pn_soleil;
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
	int g = genre;
	vec3 t1 = teinte;
	vec3 t2 = teinte2;
	if (genre < 0) {
		g = int(floor(COLOR.a * 16.0));
		t1 = vec3(1.0);
		t2 = (g == 0 || g == 1 || g == 8) ? vec3(0.80, 0.77, 0.75) : vec3(0.65);
	}
	vec3 c = t1;
	float rugueux = 0.85;
	float creux = 0.0;
	vec3 sommet = pow(COLOR.rgb, vec3(2.2));
	float vitre = 0.0;
	if (g == 8) {
		// tavaillons : rangs de 20 cm, lames de 9 cm décalées d'un rang à l'autre, chacune sa teinte
		float rang = floor(v / 0.20);
		float f = fract(v / 0.20);
		float x = u / 0.09 + h1(rang) * 7.0;
		float ton = h2(vec2(rang, floor(x)));
		c = mix(t2, t1, 0.30 + 0.70 * ton) * sommet;
		float joint = smoothstep(0.0, 0.07, fract(x)) * smoothstep(1.0, 0.95, fract(x));
		creux = (1.0 - (0.55 + 0.45 * joint) * smoothstep(0.0, 0.10, f)) * (1.0 - loin);
		c *= (1.0 - 0.55 * creux) * (0.86 + 0.14 * f);
		c = mix(c, vec3(dot(c, vec3(0.33))), 0.25 * bruit(vec2(u * 0.3, v * 0.2)));
	} else if (g == 0 || g == 1 || g == 5) {
		float l = g == 1 ? 0.16 : (g == 5 ? 0.6 : 0.20);
		float a = g == 1 ? u : v;
		float b = g == 1 ? v : u;
		float rang = floor(a / l);
		float f = fract(a / l);
		// planches de longueurs inégales, teinte propre, veines et fil
		float dec = h1(rang) * 4.0;
		float planche = floor((b + dec) / 3.2);
		float ton = h2(vec2(rang, planche));
		float veine = bruit(vec2(b * 1.3 + ton * 30.0, a * 34.0)) * 0.6 + bruit(vec2(b * 5.0, a * 90.0)) * 0.4;
		c = mix(t2, t1, 0.35 + 0.65 * ton) * sommet;
		c *= mix(0.80 + 0.34 * veine, 1.0, loin);
		float joint = smoothstep(0.0, 0.07, f) * smoothstep(1.0, 0.95, f);
		float bout = smoothstep(0.0, 0.006, abs(fract((b + dec) / 3.2) - 0.0)) ;
		creux = (1.0 - joint * bout) * (1.0 - loin);
		c *= 1.0 - 0.62 * creux;
		// délavage du bas, coulures grises du soleil
		c = mix(c, vec3(dot(c, vec3(0.33))) * vec3(1.05, 1.0, 0.95), 0.22 * bruit(vec2(u * 0.35, v * 0.12)));
	} else if (g == 2) {
		// moellons : cellules décalées, joints de mortier clairs
		vec2 q = vec2(u / 0.52, v / 0.28);
		q.x += 0.5 * mod(floor(q.y), 2.0) + 0.25 * h1(floor(q.y));
		vec2 ce = floor(q);
		vec2 fr = fract(q);
		float bo = min(min(fr.x, 1.0 - fr.x) * 1.8, min(fr.y, 1.0 - fr.y));
		bo += 0.05 * (bruit(q * 6.0) - 0.5);
		float ton = h2(ce);
		c = mix(t2, t1, ton) * sommet;
		c = mix(c, c * vec3(1.06, 1.0, 0.90), step(0.7, h2(ce + 3.0)));
		c *= mix(0.82 + 0.36 * bruit(vec2(u, v) * 22.0), 1.0, loin);
		float jt = 1.0 - smoothstep(0.03, 0.09, bo);
		c = mix(c, vec3(0.62, 0.60, 0.56), jt * 0.75 * (1.0 - 0.6 * loin));
		creux = jt * (1.0 - loin);
		rugueux = 0.95;
	} else if (g == 3) {
		c *= sommet * (0.93 + 0.10 * bruit(vec2(u, v) * 9.0) + 0.05 * bruit(vec2(u, v) * 60.0) * (1.0 - loin));
		// coulures sous les appuis et salissure du pied de mur
		c *= 0.94 + 0.06 * bruit(vec2(u * 0.8, v * 0.15));
		rugueux = 0.97;
	} else if (g == 7) {
		float x = UV.x;
		float y = UV.y;
		vec2 r = UV2;
		if (x < 0.0 || x > 1.0) {
			// volet ouvert : planches verticales, deux barres
			float xs = x < 0.0 ? x + 0.5 : x - 1.0;
			c = sommet * (0.84 + 0.16 * h1(floor(xs * 8.0) + floor(r.x * 50.0)));
			c *= 1.0 - 0.35 * (1.0 - smoothstep(0.0, 0.14, fract(xs * 8.0))) * (1.0 - loin);
			c *= 1.0 - 0.30 * min(step(abs(y - 0.2), 0.035) + step(abs(y - 0.8), 0.035), 1.0) * (1.0 - loin);
			// (ombre du jour entre le volet et le dormant)
			c *= 0.55 + 0.45 * smoothstep(0.0, 0.03, min(abs(x), abs(x - 1.0)));
		} else {
			vitre = 1.0;
			float bx = min(x, 1.0 - x);
			float by = min(y, 1.0 - y);
			float fen = step(0.5, COLOR.a);
			float bois = 1.0 - step(0.075, bx) * step(0.05, by);
			bois = max(bois, step(abs(x - 0.5), 0.028));
			bois = max(bois, step(abs(y - 0.40), 0.020) * fen * (1.0 - loin));
			// verre : reflet du ciel vers le haut, rideaux tirés sur les côtés (deux fenêtres sur trois)
			vec3 verre = mix(vec3(0.035, 0.045, 0.06), vec3(0.10, 0.14, 0.20), 0.8 * smoothstep(1.0, 0.0, y));
			float rideau = smoothstep(0.32, 0.12, bx) * step(0.34, r.y);
			verre = mix(verre, vec3(0.50, 0.48, 0.44), 0.50 * rideau);
			rugueux = mix(0.16, 0.60, rideau);
			// le soir : moins d'une fenêtre sur deux, blanc chaud à orangé, quelques écrans bleutés, force inégale
			float allume = step(0.56, r.x);
			vec3 ton = mix(vec3(1.0, 0.48, 0.16), vec3(1.0, 0.74, 0.44), fract(r.y * 7.0));
			ton = mix(ton, vec3(0.50, 0.62, 1.0), step(0.94, fract(r.x * 13.0)));
			float force = 0.40 + 0.80 * fract(r.x * 5.0 + r.y * 3.0);
			float dedans = mix(1.0, 0.55, rideau) * (0.70 + 0.30 * smoothstep(1.0, 0.2, y));
			lueur = ton * allume * force * dedans * nuit * 0.9 * (1.0 - bois);
			vec3 dormant = mix(vec3(0.10, 0.10, 0.11), sommet * 0.55 + vec3(0.02), fen);
			c = mix(verre, dormant, bois);
			rugueux = mix(rugueux, 0.75, bois);
			vitre = 1.0 - bois;
		}
	} else if (g == 9) {
		// tôle : bacs de 45 cm, joint debout clair d'un côté, ombré de l'autre
		float f = fract(u / 0.45);
		c = sommet * (0.93 + 0.07 * h1(floor(u / 0.45)));
		creux = (1.0 - smoothstep(0.0, 0.07, f)) * (1.0 - loin);
		c *= 1.0 - 0.40 * creux + 0.18 * smoothstep(0.90, 0.97, f) * (1.0 - loin);
		rugueux = 0.55;
	} else if (g == 4) {
		c = vec3(0.95, 0.96, 0.99) * (0.96 + 0.05 * bruit(p_monde.xz * 1.5));
		rugueux = 0.9;
	} else {
		vec2 q = vec2(u / 0.45, v / 0.30);
		q.x += 0.5 * mod(floor(q.y), 2.0);
		c = mix(t2, t1, h2(floor(q))) * sommet;
		c *= 1.0 - 0.45 * (1.0 - smoothstep(0.0, 0.10, fract(q.y))) * (1.0 - loin);
	}
	// la nuit, les façades et la neige des toits suivent la loi du relief (teinte × pn_jour × (0,36 + 0,74 × cosinus)) :
	// une part vient de la lumière du moteur (la même loi, CycleJour, plus les lampes), le reste est rendu ici
	// (genre 4 : presque rien des lampes, sinon les toits virent au brun au-dessus d'un sol bleu)
	// l'œil de nuit : les teintes sombres se tassent vers le milieu, éclairées aussi par la neige alentour ; sans cela un mur
	// de bois tombait à zéro et ses fenêtres flottaient dans le noir. Toujours sous la neige du relief (banc_nuit_structures).
	float loi = 0.36 + 0.74 * max(dot(normalize(n_monde), normalize(pn_soleil)), 0.0);
	if (g != 4 && g != 7) {
		float lc = max(dot(c, vec3(0.21, 0.72, 0.07)), 1e-4);
		c = mix(c, mix(vec3(lc), c, 0.45) * (1.0 * pow(lc, 0.20) / lc), nuit);
		float loi_neige = 0.36 + 0.74 * max(normalize(pn_soleil).y, 0.0);
		loi = clamp(loi, 0.92 * loi_neige, loi_neige);
	}
	float k_lampes = g == 4 ? 0.06 : 0.35;
	ALBEDO = pow(c, vec3(GAMMA_IMAGE)) * mix(1.0, k_lampes, nuit);
	EMISSION = pow(lueur + c * pn_jour * loi * nuit * (1.0 - k_lampes) * (1.0 - vitre), vec3(GAMMA_IMAGE));
	EMISSION += APPOINT_JOUR * pn_jour * (g == 4 ? 0.0 : (1.0 - nuit) * (1.0 - vitre));
	ROUGHNESS = rugueux;
	METALLIC = 0.0;
	SPECULAR = 0.25;
	// (joints légèrement ombrés, sans relief réel)
	AO = 1.0 - 0.5 * creux;
	AO_LIGHT_AFFECT = 0.4;
}
