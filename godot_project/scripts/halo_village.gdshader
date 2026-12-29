// Lumières des villages la nuit (BatimentsReleves) : halo d'un lampadaire ou d'une entrée sur la neige et le mur, tête de
// lampe. Lumière cuite dans la couleur des sommets et ajoutée à l'image : aucune vraie lumière. De jour, les sommets sont
// réunis en un point : rien n'est dessiné.
shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, shadows_disabled, depth_draw_never;

// Le rendu du web assombrit l'image en sortie ; le relief se corrige par la même puissance (ReliefBuilder.GAMMA_WEB).
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
const float GAMMA_IMAGE = 0.625;
#else
const float GAMMA_IMAGE = 1.0;
#endif

global uniform vec3 pn_jour;
global uniform vec4 pn_meteo;
varying float nuit;

void vertex() {
	nuit = 1.0 - smoothstep(0.10, 0.45, dot(pn_jour, vec3(0.30, 0.59, 0.11)));
	vec3 p = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	// (un peu vers l'œil : la neige affichée au loin est plus grossière que le sol où le halo est posé)
	float d = distance(p, CAMERA_POSITION_WORLD);
	p += (CAMERA_POSITION_WORLD - p) / max(d, 0.01) * min(0.05 + 0.006 * d, 0.4 * d);
	VERTEX = nuit < 0.02 ? vec3(0.0) : (inverse(MODEL_MATRIX) * vec4(p, 1.0)).xyz;
}

void fragment() {
	float d = length(VERTEX);
	ALBEDO = pow(COLOR.rgb, vec3(2.0 * GAMMA_IMAGE)) * nuit * exp(-d * pn_meteo.x);
	ALPHA = 1.0;
}
