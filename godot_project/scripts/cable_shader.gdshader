shader_type spatial;
render_mode specular_schlick_ggx, diffuse_lambert_wrap;

// Câble Fatzer 52 mm "6×26 fils Thermocompacte" : 6 torons principaux
// toronnés autour d'une âme centrale. Chaque toron fait un tour complet
// tous les ~400 mm (pitch d'hélice). Rendu procédural des bandes
// hélicoïdales, animées selon cable_phase pour donner le défilement
// correct en référentiel cabine.

global uniform vec3 pn_jour;
uniform vec3 albedo_crest : source_color = vec3(0.38, 0.38, 0.42);   // crête du toron (éclairée)
uniform vec3 albedo_trough : source_color = vec3(0.08, 0.08, 0.10);  // creux entre torons (sombre)
uniform float roughness_value : hint_range(0.0, 1.0) = 0.35;
uniform float metallic_value : hint_range(0.0, 1.0) = 0.95;

// Phase animée : offset accumulé en mètres le long du câble. Mis à jour par GDScript
// depuis l'extérieur — chaque brin a sa propre phase (opposée en signe).
uniform float cable_phase = 0.0;
// Élasticité du brin (retour d'utilisateur, 11/10/2026 : « quand la rame du bas
// oscille, le mouvement du câble est le même jusqu'à la poulie motrice,
// alors qu'un élastique bouge d'autant plus qu'on est loin de l'accroche ») :
// la phase passe de cable_phase à l'attache de la rame (s_attache) à
// phase_poulie au sommet (s_poulie), linéairement. phase_poulie = cable_phase
// tant qu'elle n'est pas renseignée (effilement nul).
uniform bool effile = false;
uniform float phase_poulie = 0.0;
uniform float s_attache = 0.0;
uniform float s_poulie = 3514.52;

// Paramètres géométriques du toronnage
uniform float strand_pitch = 0.45;   // 1 tour complet tous les 45 cm
uniform float n_strands = 6.0;        // 6 torons (Fatzer 6×26 fils)
uniform float trough_sharpness : hint_range(0.5, 8.0) = 2.2;  // netteté des creux

// Les segments de câble reçoivent UV.y en unités arbitraires proportionnelles
// à la distance le long du câble. Mon _build_cable_segment utilise
// v_uv = i * seg_len / n_steps / 0.5, donc UV.y ≈ 2 × (distance_en_m).
// Facteur de conversion UV → m :
uniform float uv_y_to_meters = 0.5;
// Câble lisse (porteurs des 3S et téléphériques) : clos, sans torons.
uniform bool lisse = false;

// Coupe du brin au fragment près : le câble n'existe qu'ENTRE la rame qu'il
// tire (attache culot, s = cut_below_s) et la poulie motrice en haut. Le
// masquage par segments entiers de 15 m laissait dépasser jusqu'à 15 m de
// câble DEVANT la cabine en descente (morceaux qui apparaissaient puis
// disparaissaient d'un coup au franchissement de chaque segment).
uniform float cut_below_s = 0.0;

// Rupture du câble (retour du 01/10/2026 : « il doit se détendre, casser
// quelque part ») — piloté par TrackBuilder.update_cable_rupture :
//   slack       0 tendu → 1 détendu : chaque sommet descend de UV2.x mètres
//               (posé sur la longrine entre les galets, calculé au build) ;
//   gap_lo/hi   brèche entre les deux bouts (abscisses en m), rien si
//               gap_hi <= gap_lo ;
//   phase_upper phase du tronçon resté sur les roues (figé, la machinerie
//               est arrêtée) — le tronçon bas suit sa rame (cable_phase).
uniform float slack = 0.0;
uniform float gap_lo = -1.0;
uniform float gap_hi = -1.0;
uniform float phase_upper = 0.0;

// Ondulation du câble lâche posé sur la longrine : il ne reste pas tiré au
// cordeau, il serpente doucement (amplitude et longueur d'onde en m).
uniform float slack_wave_amp = 0.035;
uniform float slack_wave_len = 7.3;

// Remontées mécaniques : flèche due au POIDS PONCTUEL de chaque véhicule
// (retour d'utilisateur, 23/10/2026). Câble tendu (tension horizontale H)
// entre deux appuis x1 < x2 : une charge P en a l'abaisse de
// (P/H)·(x−x1)(x2−a)/(x2−x1) avant a, symétriquement après. On retranche la
// charge moyenne répartie (w/H)·(x−x1)(x2−x)/2, déjà dans la chaînette.
// Abscisse : d = −VERTEX.z (distance horizontale au nez aval), brin selon
// le signe de VERTEX.x. Inactif (le funiculaire) tant que n_appuis < 2.
uniform int n_appuis = 0;
uniform float rayon_tube = 0.0;   // rayon du tube (accrochage des anneaux sous les véhicules)
uniform vec4 appuis[12];          // d des appuis, 4 par vec4, croissants
uniform float signe_montee = 1.0; // signe de x du brin montée ; 0 : voie unique (axe à x = 0), un seul brin
uniform int n_charges_m = 0;
uniform vec4 charges_m[32];       // (d, P/H) × 2 par vec4, brin montée
uniform int n_charges_d = 0;
uniform vec4 charges_d[32];       // brin descente
uniform float onde_amp = 0.0;     // arrêt : onde de portée amortie (LigneRemontee._onde)
uniform float onde_t = 0.0;
uniform float onde_c = 88.0;
uniform float onde_appui = 0.0;   // téléskis : demi-longueur posée sur les roues d'un pylône, que l'onde ne soulève pas
// 3S : le tracteur soulevé par chaque pince (remontée au-dessus des galets) et reposé de part et d'autre sur le galet
// d'appui suivant par une chaînette : (d de la pince, levée, longueur vers l'aval, vers l'amont), par brin
uniform int n_levees_m = 0;
uniform vec4 levees_m[48];
uniform int n_levees_d = 0;
uniform vec4 levees_d[48];
uniform float w_m = 0.0;          // charge répartie / H (1/m), brin montée
// monocâbles (LigneRemontee.zone_locale) : portées [zone_loc.x, zone_loc.y] chargées véhicule par véhicule, la
// charge de référence de la géométrie (w_ref) retirée ; ailleurs, l'écart de charge réparti (w_m, w_d)
uniform bool zone_mode = false;
uniform vec2 zone_loc = vec2(1.0, 0.0);
uniform float w_ref_m = 0.0;
uniform float w_ref_d = 0.0;
uniform float w_d = 0.0;
// funitel : demi-écart des deux pinces d'un câble sur leur cadre rigide ; la charge se partage entre elles, le câble est
// droit de l'une à l'autre (CadreFunitel). 0 : une seule pince.
uniform float demi_cadre = 0.0;
// funitel penché par le vent ou une charge de côté : sous chaque cadre, un câble monte et l'autre descend d'autant (m,
// positif : celui du côté +x monte), même rang que charges_* ; x_brins : axe de la voie montée, descente
uniform bool devers = false;
uniform vec2 x_brins = vec2(0.0);
uniform vec4 devers_m[16];
uniform vec4 devers_d[16];

// téléphérique pulsé (Panoramic) : le tracteur, bien moins tendu que le porteur, pend entre deux pinces (ou une pince et
// un appui) d'une flèche de plus k_tracteur·(d−x1)(x2−d)/2 que la géométrie de base (celle du porteur) ; k_tracteur =
// 1/a_tracteur − 1/a_porteur (a = tension horizontale / poids linéique). pinces_* : abscisses des pinces (bouts des trains)
uniform float k_tracteur = 0.0;
uniform int n_pinces_m = 0;
uniform vec4 pinces_m[8];
uniform int n_pinces_d = 0;
uniform vec4 pinces_d[8];

float appui(int i) {
	vec4 v = appuis[i / 4];
	int k = i - (i / 4) * 4;
	return k == 0 ? v.x : (k == 1 ? v.y : (k == 2 ? v.z : v.w));
}

float fleche_points(float d, bool montee, float zc) {
	if (n_appuis < 2) {
		return 0.0;
	}
	float x1 = appui(0);
	float x2 = appui(n_appuis - 1);
	if (d <= x1 || d >= x2) {
		return 0.0;
	}
	for (int i = 0; i < n_appuis - 1; i++) {
		float a0 = appui(i);
		float a1 = appui(i + 1);
		if (d >= a0 && d <= a1) {
			x1 = a0;
			x2 = a1;
			break;
		}
	}
	float l = max(x2 - x1, 0.01);
	bool locale = zone_mode && x1 >= zone_loc.x - 1e-3 && x2 <= zone_loc.y + 1e-3;
	float f = -(locale ? (montee ? w_ref_m : w_ref_d) : (montee ? w_m : w_d)) * (d - x1) * (x2 - d) * 0.5;
	int n = (zone_mode && !locale) ? 0 : (montee ? n_charges_m : n_charges_d);
	for (int j = 0; j < n; j++) {
		vec4 c = montee ? charges_m[j / 2] : charges_d[j / 2];
		vec2 q = (j - (j / 2) * 2) == 0 ? c.xy : c.zw;
		float a = q.x;
		if (a <= x1 || a >= x2) {
			continue;
		}
		f += q.y * (d < a ? (d - x1) * (x2 - a) : (a - x1) * (x2 - d)) / l;
		if (zc > 0.0) {
			// (près d'un appui, corde raccourcie : elle s'arrête sur lui)
			f -= q.y * 0.5 * max(min(zc, min(a - x1, x2 - a)) - abs(d - a), 0.0);
		}
	}
	if (onde_amp > 0.0) {
		float w = 3.14159265 * onde_c / l;
		f += onde_amp * (montee ? 1.0 : 0.5) * sin(w * onde_t + (montee ? 0.0 : 1.5708)) * sin(3.14159265 * clamp((d - x1 - onde_appui) / max(l - 2.0 * onde_appui, 0.01), 0.0, 1.0));
	}
	return f;
}

// Axe coudé (ligne_remontee._axe_nuanceur) : décalage latéral de l'axe, linéaire entre ses points (d, x) ; le brin se
// juge depuis lui. n_axe = 0 : axe droit (x = 0).
uniform float axe_d[8];
uniform float axe_x[8];
uniform int n_axe = 0;
// 1 : un anneau qui glisse le long de la ligne suit aussi l'axe en travers (télésiège à virage : tracé en biais du repère)
uniform float axe_suivi = 0.0;

float x_axe(float d) {
	for (int k = 1; k < n_axe; k++) {
		if (d <= axe_d[k]) {
			return mix(axe_x[k - 1], axe_x[k], clamp((d - axe_d[k - 1]) / max(axe_d[k] - axe_d[k - 1], 0.01), 0.0, 1.0));
		}
	}
	return 0.0;
}

// Brin d'un sommet, d'après son côté de l'axe. Voie unique : tous les câbles sont sur le même brin (le signe de x n'y
// veut rien dire : seuls les sommets à x = 0 suivaient la flèche, le reste du tube et les porteurs restaient à la hauteur
// du câble à vide — nappe grise et chariot sous le câble, retour d'utilisateur du 30/12/2026, banc_nappe_cables).
bool brin_montee(vec3 p) {
	return signe_montee == 0.0 || sign(p.x - x_axe(-p.z)) == signe_montee;
}

float devers_cable(float d, bool montee, float x) {
	float x1 = appui(0);
	float x2 = appui(n_appuis - 1);
	if (d <= x1 || d >= x2) {
		return 0.0;
	}
	for (int i = 0; i < n_appuis - 1; i++) {
		float a0 = appui(i);
		float a1 = appui(i + 1);
		if (d >= a0 && d <= a1) {
			x1 = a0;
			x2 = a1;
			break;
		}
	}
	int n = montee ? n_charges_m : n_charges_d;
	float h = 0.0;
	for (int j = 0; j < n; j++) {
		vec4 r4 = montee ? devers_m[j / 4] : devers_d[j / 4];
		float r = r4[j - (j / 4) * 4];
		if (r == 0.0) {
			continue;
		}
		vec4 c = montee ? charges_m[j / 2] : charges_d[j / 2];
		float a = (j - (j / 2) * 2) == 0 ? c.x : c.z;
		if (a > x1 && a < x2) {
			h += r * (d < a ? (d - x1) / max(a - x1, 0.01) : (x2 - d) / max(x2 - a, 0.01));
		}
	}
	return h * sign(x - (montee ? x_brins.x : x_brins.y));
}

float chute_tracteur(float d, bool montee) {
	if (k_tracteur <= 0.0 || n_appuis < 2) {
		return 0.0;
	}
	float x1 = appui(0);
	float x2 = appui(n_appuis - 1);
	if (d <= x1 || d >= x2) {
		return 0.0;
	}
	for (int i = 0; i < n_appuis - 1; i++) {
		float a0 = appui(i);
		float a1 = appui(i + 1);
		if (d >= a0 && d <= a1) {
			x1 = a0;
			x2 = a1;
			break;
		}
	}
	int n = montee ? n_pinces_m : n_pinces_d;
	for (int j = 0; j < n; j++) {
		vec4 c = montee ? pinces_m[j / 4] : pinces_d[j / 4];
		int k = j - (j / 4) * 4;
		float p = k == 0 ? c.x : (k == 1 ? c.y : (k == 2 ? c.z : c.w));
		if (p <= d) {
			x1 = max(x1, p);
		} else {
			x2 = min(x2, p);
		}
	}
	return k_tracteur * (d - x1) * (x2 - d) * 0.5;
}

// accrochage (UV2 = pente dy/dd, demi-pas de l'anneau ; 0 : non) : l'anneau le plus proche d'une charge de sa portée,
// à moins d'un demi-pas, glisse jusque sous elle — la cassure reste sous le véhicule au lieu de sauter d'un anneau à
// l'autre (« une onde qui se propage », 24/11/2026)
float accrocher(float d, bool montee, float h, float zc) {
	if (h <= 0.0 || n_appuis < 2) {
		return d;
	}
	float x1 = appui(0);
	float x2 = appui(n_appuis - 1);
	if (d <= x1 || d >= x2) {
		return d;
	}
	for (int i = 0; i < n_appuis - 1; i++) {
		float a0 = appui(i);
		float a1 = appui(i + 1);
		if (d >= a0 && d <= a1) {
			x1 = a0;
			x2 = a1;
			break;
		}
	}
	if (d < x1 + 0.01 || d > x2 - 0.01) {
		return d;       // (l'anneau posé sur l'appui y reste ; même règle que LigneRemontee._anneau_libre)
	}
	bool locale = zone_mode && x1 >= zone_loc.x - 1e-3 && x2 <= zone_loc.y + 1e-3;
	int n = (zone_mode && !locale) ? 0 : (montee ? n_charges_m : n_charges_d);
	float res = d;
	// (cadre à deux pinces : l'anneau de chaque côté de la cabine vient sous la sienne, même s'il en est à plus d'un demi-pas ;
	// sans cela, avec des anneaux plus écartés que les pinces, une sur deux tombait entre deux anneaux et le cadre
	// basculait de 1,7° tous les 2 m — banc_pince_glisse, 01/01/2027)
	float best = zc > 0.0 ? max(h, 2.0 * h - zc) : h;
	for (int j = 0; j < n; j++) {
		vec4 c = montee ? charges_m[j / 2] : charges_d[j / 2];
		float a = (j - (j / 2) * 2) == 0 ? c.x : c.z;
		if (a <= x1 || a >= x2) {
			continue;
		}
		if (zc > 0.0) {
			a += d < a ? -zc : zc;       // (la pince de ce côté du cadre)
			if (a <= x1 || a >= x2) {
				continue;
			}
		}
		float e = abs(a - d);
		if (e < best) {
			best = e;
			res = a;
		}
	}
	return res;
}

// levée du tracteur en d : câble tendu tiré par la pince, donc presque droit de la pince au galet, raccordé au galet
// sur son dernier quart par une parabole tangente (pente nulle sur le galet) — retour d'utilisateur du 12/11/2026 :
// « le câble tracteur reste collé aux galets jusqu'au dernier moment » (le cosh restait à 20 % de la levée à mi-chemin)
float levee(float d, bool montee) {
	int n = montee ? n_levees_m : n_levees_d;
	float h = 0.0;
	const float W = 0.25;
	const float K = 1.0 / (1.0 - W * 0.5);
	for (int j = 0; j < n; j++) {
		vec4 q = montee ? levees_m[j] : levees_d[j];
		float x = d - q.x;
		float l = x < 0.0 ? q.z : q.w;
		float u = abs(x) / max(l, 0.05);
		if (u < 1.0) {
			float g = u < 1.0 - W ? 1.0 - K * u : K * 0.5 / W * (1.0 - u) * (1.0 - u);
			h = max(h, q.y * g);
		}
	}
	return h;
}

float phase_brin(float s) {
	if (!effile) {
		return cable_phase;
	}
	float w = clamp((s_poulie - s) / max(s_poulie - s_attache, 1.0), 0.0, 1.0);
	return mix(phase_poulie, cable_phase, w);
}

void vertex() {
	if (slack > 0.0) {
		vec3 down = normalize((inverse(MODEL_MATRIX) * vec4(0.0, -1.0, 0.0, 0.0)).xyz);
		vec3 droite = COLOR.rgb * 2.0 - 1.0;
		float s = UV.y * uv_y_to_meters;
		// les ondulations appartiennent au câble : prises en abscisse
		// MATIÈRE (s − phase), elles avancent avec le tronçon que sa rame
		// entraîne et restent en place sur un tronçon immobile
		float ph_v = (gap_hi > gap_lo && s >= gap_hi) ? phase_upper : phase_brin(s);
		float s_mat = s - ph_v;
		float onde = sin(6.2831853 * s_mat / slack_wave_len) * 0.7
			+ sin(6.2831853 * s_mat / (slack_wave_len * 2.7) + 1.3) * 0.3;
		// près de la brèche, les bouts fouettés ont fait des boucles plus
		// larges (jusqu'à 10 cm, restent sur la longrine de 50 cm)
		float amp = slack_wave_amp;
		if (gap_hi > gap_lo) {
			float d_cut = min(abs(s - gap_lo), abs(s - gap_hi));
			amp += 0.065 * exp(-d_cut / 6.0);
		}
		VERTEX += down * (UV2.x * slack)
			+ droite * (amp * onde * UV2.y * slack);
	}
	if (n_appuis >= 2) {
		bool montee = brin_montee(VERTEX);
		// (décision prise au centre de l'anneau, NORMAL radiale : tout l'anneau glisse d'un bloc)
		float dc = -VERTEX.z + rayon_tube * NORMAL.z;
		float zc = demi_cadre / sqrt(1.0 + UV2.x * UV2.x);       // (le long du câble → à plat)
		float dd = slack > 0.0 ? 0.0 : accrocher(dc, montee, UV2.y, zc) - dc;
		if (dd != 0.0) {
			VERTEX.y += UV2.x * dd;
			VERTEX.z -= dd;
			if (axe_suivi > 0.0) {
				VERTEX.x += x_axe(dc + dd) - x_axe(dc);
			}
			// (l'abscisse des torons suit l'anneau : sinon le dessin restait collé à l'anneau et le câble semblait
			// glisser dans la pince — retour d'essai du 03/12/2026 ; la boucle monte sur le brin montée)
			UV.y += (montee ? 1.0 : -1.0) * dd * sqrt(1.0 + UV2.x * UV2.x) / uv_y_to_meters;
		}
		VERTEX.y -= fleche_points(-VERTEX.z, montee, zc) + chute_tracteur(-VERTEX.z, montee);
		if (devers) {
			VERTEX.y += devers_cable(-VERTEX.z, montee, VERTEX.x);
		}
	}
	if (n_levees_m + n_levees_d > 0) {
		VERTEX.y += levee(-VERTEX.z, brin_montee(VERTEX));
	}
}

void fragment() {
	// Position géométrique (non animée) le long du câble, en mètres.
	float s_geom = UV.y * uv_y_to_meters;
	if (s_geom < cut_below_s) {
		discard;
	}
	bool broken = gap_hi > gap_lo;
	if (broken && s_geom > gap_lo && s_geom < gap_hi) {
		discard;
	}
	// Distance le long du câble en mètres, animée par cable_phase
	float ph = (broken && s_geom >= gap_hi) ? phase_upper : phase_brin(s_geom);
	float s_meters = s_geom - ph;

	// Position angulaire le long de l'hélice : combinaison de l'angle autour du
	// câble (UV.x) et de la distance le long (s_meters). Chaque toron fait un
	// tour complet tous les strand_pitch mètres.
	float helix_phase = UV.x * n_strands - s_meters / strand_pitch * n_strands;
	float stripe = fract(helix_phase);

	// Courbe en creux : dark au bord (stripe proche de 0/1), clair au centre (0.5).
	// Utilise un profil cosinus puissance pour des creux nets.
	float sine = 0.5 - 0.5 * cos(stripe * 6.28318530718);
	float lum = pow(sine, 1.0 / trough_sharpness);

	if (lisse) {
		lum = 0.55;
	}
	ALBEDO = mix(albedo_trough, albedo_crest, lum);
	ROUGHNESS = roughness_value;
	METALLIC = metallic_value;
	// Bouts rompus : fils d'acier à vif, clairs et brillants sur 25 cm
	if (broken) {
		float d_cut = min(abs(s_geom - gap_lo), abs(s_geom - gap_hi));
		float vif = 1.0 - smoothstep(0.05, 0.25, d_cut);
		ALBEDO = mix(ALBEDO, vec3(0.78, 0.78, 0.80), vif);
		ROUGHNESS = mix(ROUGHNESS, 0.15, vif);
	}

	// Léger effet d'ombrage du creux : les creux paraissent plus "sombres" en
	// ajoutant une touche d'emission légère sur les crêtes (effet spéculaire).
	// (à la lumière du moment : constante, elle faisait luire les câbles la nuit)
	EMISSION = vec3(lum * 0.025) * pn_jour;
}
