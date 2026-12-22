shader_type spatial;
render_mode specular_schlick_ggx;

// Tracteur libre d'un téléphérique (Telepherique._maj_tracteur) : un tube droit posé une fois pour toutes (anneaux tous
// les mètres, y = 0), que le nuanceur courbe à chaque image en chaînette de paramètre a_chainette entre ses appuis
// (gares, pylônes, chariot, rouleau), passés en uniformes : plus de maillage refait sur le processeur (1,4 ms par voie
// et par retracé, banc_porte_a_faux du 12/12/2026), et le câble suit le chariot à chaque image, sans à-coups.
// Appuis : (d, y, droit, —), d croissants ; droit = 1 : du précédent à celui-ci, câble tendu en ligne droite (sous le
// chariot). Mêmes calculs que LigneRemontee.chainette et Telepherique.y_tracteur_libre.

uniform vec3 albedo : source_color = vec3(0.30, 0.30, 0.30);
uniform float roughness_value : hint_range(0.0, 1.0) = 0.40;
uniform float metallic_value : hint_range(0.0, 1.0) = 0.85;
uniform float a_chainette = 1000.0;
uniform int n_appuis = 0;
uniform vec4 appuis[32];

float chainette(float x, float x1, float y1, float x2, float y2, float a) {
	float l = max(x2 - x1, 0.01);
	float sh = max(sinh(l / (2.0 * a)), 1e-9);
	float q = (y2 - y1) / (2.0 * a * sh);
	float xm = (x1 + x2) * 0.5 - a * log(q + sqrt(q * q + 1.0));
	// (a·cosh(u) − a·cosh(u1), sans soustraire deux grands nombres)
	float u = (x - xm) / a;
	float u1 = (x1 - xm) / a;
	return y1 + 2.0 * a * sinh((u + u1) * 0.5) * sinh((u - u1) * 0.5);
}

void vertex() {
	if (n_appuis >= 2) {
		float d = -VERTEX.z;
		// anneau le plus proche glissé sur chaque appui : la brisure est sur l'attache du chariot et sur les galets, pas à
		// l'anneau d'à côté (celles du chariot, « w », passent avant)
		float dz = d;
		for (int k = 0; k < n_appuis; k++) {
			if (abs(appuis[k].x - dz) < 0.5) {
				d = appuis[k].x;
				if (appuis[k].w > 0.5) { break; }
			}
		}
		VERTEX.z = -d;
		vec4 p0 = appuis[0];
		vec4 p1 = appuis[n_appuis - 1];
		float y = d <= p0.x ? p0.y : p1.y;
		if (d > p0.x && d < p1.x) {
			for (int i = 1; i < n_appuis; i++) {
				vec4 b = appuis[i];
				if (d <= b.x) {
					vec4 a = appuis[i - 1];
					y = b.z > 0.5 ? mix(a.y, b.y, (d - a.x) / max(b.x - a.x, 0.01))
						: chainette(d, a.x, a.y, b.x, b.y, a_chainette);
					break;
				}
			}
		}
		VERTEX.y += y;
	}
}

void fragment() {
	ALBEDO = albedo;
	ROUGHNESS = roughness_value;
	METALLIC = metallic_value;
}
