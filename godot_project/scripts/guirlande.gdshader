// Guirlandes des villages (DecorPC) : ampoules tous les 40 cm sur un fil qui pend, la nuit seulement ; six groupes sur dix
// d'un blanc chaud presque fixe, les autres rouges, verts et bleus, qui clignotent. Aucune vraie lumière.
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;

global uniform vec3 pn_jour;
varying vec3 p_monde;
varying vec3 n_monde;

float h1(float x) { return fract(sin(x * 127.1) * 43758.5453); }

void vertex() {
	p_monde = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	n_monde = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	float nuit = 1.0 - smoothstep(0.10, 0.45, dot(pn_jour, vec3(0.30, 0.59, 0.11)));
	vec2 t = normalize(vec2(-n_monde.z, n_monde.x) + vec2(1e-4, 0.0));
	float u = dot(p_monde.xz, t);
	float k = floor(u / 0.40);
	float fx = (fract(u / 0.40) - 0.5) * 0.40;
	float pend = 0.5 + 0.28 * cos(6.2832 * u / 4.0);
	float fy = (UV.y - pend) * 0.5;
	float r = 0.045 + 0.10 * clamp(length(VERTEX) / 180.0, 0.0, 1.0);
	if (nuit < 0.05 || length(vec2(fx, fy)) > r) {
		discard;
	}
	float g = h1(floor(u / 4.0) + 11.0);
	float m = mod(k, 3.0);
	vec3 coul = g < 0.6 ? vec3(1.0, 0.78, 0.42)
			: (m < 1.0 ? vec3(1.0, 0.15, 0.10) : (m < 2.0 ? vec3(0.15, 1.0, 0.25) : vec3(0.25, 0.45, 1.0)));
	float cl = g < 0.6 ? 0.85 + 0.15 * sin(TIME * 2.0 + k) : 0.25 + 0.75 * step(0.0, sin(TIME * 3.0 + k * 2.1));
	ALBEDO = coul * cl * nuit * 2.0;
}
