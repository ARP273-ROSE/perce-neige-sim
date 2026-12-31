#include "noyau_perches.h"

#include <godot_cpp/classes/engine.hpp>
#include <godot_cpp/core/class_db.hpp>
#include <godot_cpp/core/math.hpp>
#include <godot_cpp/variant/quaternion.hpp>
#include <godot_cpp/variant/utility_functions.hpp>

#include <algorithm>
#include <cmath>
#include <limits>

using namespace godot;

namespace {

constexpr double G = 9.81;
constexpr double INFINI = std::numeric_limits<double>::infinity();

// (les produits de composantes se font en double, comme dans le script)
inline double lerpd(double a, double b, double t) { return a + (b - a) * t; }
inline double borne(double x, double a, double b) { return x < a ? a : (x > b ? b : x); }
inline double modulo(double a, double b) {
	double r = std::fmod(a, b);
	if ((r < 0.0 && b > 0.0) || (r > 0.0 && b < 0.0)) {
		r += b;
	}
	return r + 0.0;
}
inline double vers(double de, double a, double pas) {
	return std::abs(a - de) <= pas ? a : de + (a > de ? pas : -pas);
}
inline double signe(double x) { return x > 0.0 ? 1.0 : (x < 0.0 ? -1.0 : 0.0); }
inline double lisse(double a, double b, double x) {
	const double t = borne((x - a) / (b - a), 0.0, 1.0);
	return t * t * (3.0 - 2.0 * t);
}

struct Noms {
	StringName phi_p = "_phi_perche", dphi_p = "_dphi_perche", ecart = "ecart_tkd", pente = "_pente_tkd", roulis = "roulis_tkd",
			   serrage = "serrage_tkd", x_art = "_x_art", vx_art = "_vx_art", pousse = "_pousse", oeil = "_oeil_tkd", longueur = "longueur_tkd";
	StringName theta = "theta", dtheta = "dtheta", phi = "phi", dphi = "dphi", l = "l", dl = "dl", tenue = "tenue", lachee = "lachee",
			   image = "image", p = "_p", vit = "_vit", acc = "_acc", cx = "_cx", cz = "_cz";
};
// (créés au premier appel : le moteur n'est pas prêt au chargement de la bibliothèque)
const Noms &noms() {
	static const Noms *n = new Noms();
	return *n;
}

// un nombre d'un objet du script, remis seulement s'il a changé
struct Champ {
	Object *o;
	const StringName &nom;
	double v, v0;
	Champ(Object *p_o, const StringName &p_nom) :
			o(p_o), nom(p_nom) {
		v = v0 = double(o->get(nom));
	}
	void rendre() {
		if (!(v == v0 || (std::isnan(v) && std::isnan(v0)))) {
			o->set(nom, v);
		}
	}
};
struct ChampV {
	Object *o;
	const StringName &nom;
	Vector3 v, v0;
	ChampV(Object *p_o, const StringName &p_nom) :
			o(p_o), nom(p_nom) {
		v = v0 = Vector3(o->get(nom));
	}
	void rendre() {
		if (v != v0) {
			o->set(nom, v);
		}
	}
};

// Quaternion(de, vers) du moteur 4.6 : celui de godot-cpp prend deux directions à moins de 0,26° pour la même (4 mrad de saut)
Quaternion arc(const Vector3 &de, const Vector3 &vers_) {
	const Vector3 a = de.normalized(), b = vers_.normalized();
	const real_t d = a.dot(b);
	if (Math::abs(d) > 0.99999975f) {
		if (d >= 0) {
			return Quaternion();
		}
		const Vector3 p = a.get_any_perpendicular();
		return Quaternion(p.x, p.y, p.z, 0);
	}
	const Vector3 c = a.cross(b);
	const real_t s = Math::sqrt((1.0f + d) * 2.0f), rs = 1.0f / s;
	return Quaternion(c.x * rs, c.y * rs, c.z * rs, s * 0.5f);
}

Node3D *noeud(Object *o, const char *nom) {
	return Object::cast_to<Node3D>(o->get(StringName(nom)));
}

std::vector<double> liste(const Variant &x) {
	std::vector<double> r;
	const PackedFloat64Array a = x;
	r.reserve(a.size());
	for (int64_t i = 0; i < a.size(); i++) {
		r.push_back(a[i]);
	}
	return r;
}

} // namespace

void NoyauPerches::_bind_methods() {
	ClassDB::bind_method(D_METHOD("set_constantes", "c"), &NoyauPerches::set_constantes);
	ClassDB::bind_method(D_METHOD("set_ligne", "l"), &NoyauPerches::set_ligne);
	ClassDB::bind_method(D_METHOD("debut_image", "d"), &NoyauPerches::debut_image);
	ClassDB::bind_method(D_METHOD("set_air", "alt0", "pas", "air"), &NoyauPerches::set_air);
	ClassDB::bind_method(D_METHOD("placer", "vehicule", "meca", "s", "dt", "proche", "tenue"), &NoyauPerches::placer);
	ClassDB::bind_method(D_METHOD("avancer", "vehicules", "magasin", "ds", "s_debrayage"), &NoyauPerches::avancer);
	ClassDB::bind_method(D_METHOD("trier", "vehicules", "caches", "vue", "jusqua", "tour", "dt", "v_marche"), &NoyauPerches::trier);
	ClassDB::bind_method(D_METHOD("montantes", "vehicules", "magasin"), &NoyauPerches::montantes);
	ClassDB::bind_method(D_METHOD("pres_pylones", "vehicules", "pylones", "demi_voie"), &NoyauPerches::pres_pylones);
	ClassDB::bind_method(D_METHOD("tendre", "vehicule", "cible"), &NoyauPerches::tendre);
	ClassDB::bind_method(D_METHOD("arriere", "vehicule", "x_traction"), &NoyauPerches::arriere);
	ClassDB::bind_method(D_METHOD("pas_traction", "x", "vs", "oeil", "dt", "vc", "vyc", "dy", "pente", "tkd", "n"), &NoyauPerches::pas_traction);
	ClassDB::bind_method(D_METHOD("etablir", "dy0", "pente", "tkd", "n", "oeil"), &NoyauPerches::etablir);
	ClassDB::bind_method(D_METHOD("version"), &NoyauPerches::version);
}

void NoyauPerches::set_constantes(const Dictionary &c) {
	const std::pair<const char *, double *> t[] = {
		{ "bascule", &c_bascule }, { "guide_e", &c_guide_e }, { "guide_l", &c_guide_l }, { "guide_x1", &c_guide_x1 }, { "guide_d0", &c_guide_d0 },
		{ "repos", &c_repos }, { "lmax", &c_lmax }, { "etire", &c_etire }, { "boitier", &c_boitier }, { "crosse", &c_crosse }, { "fut", &c_fut },
		{ "recouvre", &c_recouvre }, { "maillons", &c_maillons }, { "perche_l", &c_perche_l }, { "perche_zeta", &c_perche_zeta },
		{ "contact_tau", &c_contact_tau }, { "contact_v", &c_contact_v }, { "contact_a", &c_contact_a }, { "roulis_tau", &c_roulis_tau },
		{ "jeu0", &c_jeu0 }, { "jeu1", &c_jeu1 }, { "roulis_max", &c_roulis_max }, { "tau_acc", &c_tau_acc }, { "a_max", &c_a_max },
		{ "zeta_long", &c_zeta_long }, { "angle_max", &c_angle_max }, { "w_tel", &c_w_tel }, { "z_tel", &c_z_tel }, { "v_tel", &c_v_tel },
		{ "k_vent", &c_k_vent }, { "rho_k", &c_rho_k }, { "tau_loin", &c_tau_loin }, { "r_air", &c_r_air },
		{ "t_masse", &t_masse }, { "t_mu", &t_mu }, { "t_retrait", &t_retrait }, { "t_pas", &t_pas }, { "t_f0_tke", &t_f0_tke },
		{ "t_k_tke", &t_k_tke }, { "t_c_tke", &t_c_tke }, { "t_course", &t_course }, { "t_porte", &t_porte }, { "t_butee", &t_butee },
		{ "t_f0_tkd", &t_f0_tkd }, { "t_k_tkd", &t_k_tkd }, { "t_c_tkd", &t_c_tkd }, { "t_k_ressort", &t_k_ressort },
		{ "t_v_contact", &t_v_contact }, { "t_cot", &t_cot }, { "t_attache", &t_attache }, { "t_tke_long", &t_tke_long },
	};
	for (const auto &e : t) {
		if (c.has(e.first)) {
			*e.second = double(c[e.first]);
		} else {
			UtilityFunctions::push_error("[NoyauPerches] constante absente : ", e.first);
		}
	}
	c_tourillon = c["tourillon"];
	c_levier_bout = c["levier_bout"];
}

void NoyauPerches::set_ligne(const Dictionary &l) {
	boucle = l["boucle"];
	cumul = l["cumul"];
	longueur = l["longueur"];
	signe_montee = l["signe_montee"];
	sens_droite = l["sens_droite"];
	axe_coude = l["axe_coude"];
	longueur_h = l["longueur_h"];
	demi_appui = l["demi_appui"];
	z_debut = liste(l["z_debut"]);
	z_fin = liste(l["z_fin"]);
	appuis = liste(l["appuis"]);
	pd = liste(l["pylones_d"]);
	px = liste(l["pylones_x"]);
	devie = !px.empty();
	guides[0] = liste(l["guides_m"]);
	guides[1] = liste(l["guides_d"]);
	virages[0] = liste(l["virages_m"]);
	virages[1] = liste(l["virages_d"]);
	l_virage = l["l_virage"];
	sommets[0] = l["sommets_m"];
	sommets[1] = l["sommets_d"];
	image = -1;
}

void NoyauPerches::debut_image(const Dictionary &d) {
	image = Engine::get_singleton()->get_process_frames();
	pas_lod = d["pas_lod"];
	v_ligne = d["v"];
	onde_amp = d["onde_amp"];
	onde_t = d["onde_t"];
	a_montee = d["a_montee"];
	w_veh[0] = d["w_m"];
	w_veh[1] = d["w_d"];
	el_q = d["el_q"];
	el_s0 = d["el_s0"];
	base = d["base"];
	champ = d["champ"];
	vent_uni = d["vent"];
	vent_plus = d["vent_plus"];
	rafale = d["rafale"];
	derive = d["derive"];
}

void NoyauPerches::set_air(double p_alt0, double p_pas, const PackedFloat64Array &p_air) {
	alt0 = p_alt0;
	alt_pas = std::max(p_pas, 0.01);
	air = p_air;
}

NoyauPerches::Pieces &NoyauPerches::pieces_de(Node3D *v) {
	Pieces &p = pieces[v->get_instance_id()];
	if (p.bras == nullptr) {
		p.bras = noeud(v, "_bras");
		p.attache = noeud(v, "_attache_tkd");
		p.levier = noeud(v, "_levier_tkd");
		p.anneaux = noeud(v, "_anneaux_tkd");
		p.ressort = noeud(v, "_ressort_tkd");
		p.bas = noeud(v, "_bas_tkd");
		p.assiette = noeud(v, "_assiette");
		const Array c = v->get(StringName("_coulisses"));
		for (int64_t i = 0; i < c.size(); i++) {
			p.coulisses.push_back(Object::cast_to<Node3D>(c[i]));
		}
	}
	return p;
}

// --- ligne ---------------------------------------------------------------------------------------------------------------

void NoyauPerches::point_cable(double s, Vector3 &p, Vector3 &dir) const {
	s = modulo(s, longueur);
	const int64_t n = boucle.size();
	const Vector3 *b = boucle.ptr();
	const float *c = cumul.ptr();
	if (s >= c[n - 1]) {
		const double u = (s - c[n - 1]) / std::max(longueur - c[n - 1], 0.001);
		p = b[n - 1].lerp(b[0], u);
		dir = b[0] - b[n - 1];
		return;
	}
	int64_t lo = 0, hi = n - 1;
	while (hi - lo > 1) {
		const int64_t m = (lo + hi) / 2;
		if (c[m] <= s) {
			lo = m;
		} else {
			hi = m;
		}
	}
	const double u = (s - c[lo]) / std::max(double(c[hi]) - double(c[lo]), 0.001);
	p = b[lo].lerp(b[hi], u);
	dir = b[hi] - b[lo];
}

bool NoyauPerches::en_ligne(double s) const {
	s = modulo(s, longueur);
	for (size_t i = 0; i < z_debut.size(); i++) {
		if (s >= z_debut[i] && s <= z_fin[i]) {
			return false;
		}
	}
	return true;
}

double NoyauPerches::decalage(double d) const {
	if (!devie) {
		return 0.0;
	}
	double d0 = 0.0, x0 = 0.0;
	for (size_t i = 0; i < pd.size(); i++) {
		if (d <= pd[i]) {
			return lerpd(x0, px[i], borne((d - d0) / std::max(pd[i] - d0, 0.01), 0.0, 1.0));
		}
		d0 = pd[i];
		x0 = px[i];
	}
	return lerpd(x0, 0.0, borne((d - d0) / std::max(longueur_h - d0, 0.01), 0.0, 1.0));
}

double NoyauPerches::cote(const Vector3 &p) const {
	return axe_coude ? signe(double(p.x) - decalage(-double(p.z))) : signe(p.x);
}

double NoyauPerches::fleche(double d, int brin) const {
	const int n = int(appuis.size());
	if (n < 2 || d <= appuis[0] || d >= appuis[n - 1]) {
		return 0.0;
	}
	for (int i = 0; i < n - 1; i++) {
		if (d >= appuis[i] && d <= appuis[i + 1]) {
			const double x1 = appuis[i], x2 = appuis[i + 1], l = std::max(x2 - x1, 0.01);
			double f = -w_veh[brin] * (d - x1) * (x2 - d) * 0.5;
			if (onde_amp > 0.0) {
				const double w = Math_PI * std::sqrt(9.81 * a_montee) / l;
				f += onde_amp * (brin == 0 ? 1.0 : 0.5) * std::sin(w * onde_t + (brin == 0 ? 0.0 : 1.5708)) *
						std::sin(Math_PI * borne((d - x1 - demi_appui) / std::max(l - 2.0 * demi_appui, 0.01), 0.0, 1.0));
			}
			return f;
		}
	}
	return 0.0;
}

double NoyauPerches::fleche_affichee(double d, int brin) const {
	if (onde_amp <= 0.0 && w_veh[brin] == 0.0) {
		return 0.0;
	}
	const float *t = sommets[brin].ptr();
	const int64_t n = sommets[brin].size();
	const int64_t j = std::lower_bound(t, t + n, float(d)) - t;
	if (j <= 0 || j >= n || double(t[j]) - double(t[j - 1]) < 1e-4) {
		return fleche(d, brin);
	}
	return lerpd(fleche(t[j - 1], brin), fleche(t[j], brin), (d - double(t[j - 1])) / (double(t[j]) - double(t[j - 1])));
}

// --- air -----------------------------------------------------------------------------------------------------------------

void NoyauPerches::air_en(double alt, Vector3 &vent, double &rho) const {
	const int n = int(air.size() / 4);
	if (n == 0) {
		vent = vent_uni;
		rho = 1.0;
		return;
	}
	const double x = borne((alt - alt0) / alt_pas, 0.0, double(n - 1));
	const int i = std::min(int(x), std::max(n - 2, 0));
	const double u = x - i;
	const double *a = air.ptr() + i * 4;
	const double *b = air.ptr() + std::min(i + 1, n - 1) * 4;
	rho = lerpd(a[3], b[3], u);
	if (!champ) {
		vent = vent_uni;
		return;
	}
	const double cap = Math::deg_to_rad(lerpd(a[1], b[1], u) + derive);
	const double v = std::max(lerpd(a[0], b[0], u) + lerpd(a[2], b[2], u) * rafale, 0.0);
	vent = Vector3(std::sin(cap), 0.0, -std::cos(cap)) * v + vent_plus;
}

// --- perche --------------------------------------------------------------------------------------------------------------

Basis NoyauPerches::cadre(const Basis &b) {
	const Vector3 bz = b.get_column(2);
	Vector3 z(bz.x, 0.0, bz.z);
	if (z.length_squared() < 1e-8) {
		return Basis();
	}
	z = z.normalized();
	Vector3 x = Vector3(0, 1, 0).cross(z);
	if (x.dot(b.get_column(0)) < 0.0) {
		x = -x;
	}
	return Basis(x, Vector3(0, 1, 0), z);
}

// VehiculeRemontee.poser_attache_tkd
void NoyauPerches::poser(Attache &a) const {
	const double r = a.ecart + a.roulis * (1.0 - borne(a.ecart / c_guide_e, 0.0, 1.0));
	a.attache = Basis(Vector3(1, 0, 0), a.pente) * Basis(Vector3(0, 0, 1), r) * Basis(Vector3(1, 0, 0), -c_bascule * a.serrage);
	a.levier = Transform3D(a.attache, a.attache.xform(c_tourillon));
	a.oeil = a.levier.xform(c_levier_bout);
	a.bras.origin = a.oeil + a.bras.basis.xform(Vector3(0, -1, 0) * c_maillons);
}

void NoyauPerches::ecrire_attache(Node3D *v, Pieces &p, const Attache &a) const {
	p.attache->set_basis(a.attache);
	p.levier->set_transform(a.levier);
	p.bras->set_transform(a.bras);
	p.anneaux->set_transform(a.bras);
	v->set(noms().oeil, a.oeil);
}

// VehiculeRemontee._telescoper ; rien à refaire si la canne n'a pas bougé (cas courant : elle est au repos)
void NoyauPerches::telescoper(Node3D *v, Pieces &p, double l) const {
	if (p.coulisses.empty()) {
		return;
	}
	const double etire = borne(l - c_lmax, 0.0, c_etire);
	l = borne(l, c_repos, c_lmax);
	const double total = l + etire;
	if (p.l_posee == total && double(v->get(noms().longueur)) == total) {
		return;
	}
	p.l_posee = total;
	if (p.ressort != nullptr) {
		p.ressort->set_scale(Vector3(1, 1.0 + etire / (c_boitier - 0.14), 1));
		p.bas->set_position(Vector3(0, -etire, 0));
	}
	v->set(noms().longueur, total);
	p.assiette->set_position(Vector3(0, -l, 0));
	const double y_fut = -l + c_crosse + c_fut;
	p.coulisses[0]->set_position(Vector3(0, y_fut, 0));
	const int n = int(p.coulisses.size()) - 1;
	double e_tot = std::max(-c_boitier - y_fut, 0.0);
	double sorties[16] = {};
	for (int k = std::min(n, 16) - 1; k >= 0; k--) {
		const double e = k > 0 ? std::min(e_tot, longueur_coulisse(k) - c_recouvre) : e_tot;
		sorties[k] = e;
		e_tot -= e;
	}
	double y = y_fut;
	for (int k = 0; k < std::min(n, 16); k++) {
		y += sorties[k];
		p.coulisses[k + 1]->set_position(Vector3(0, y, 0));
	}
}

// LigneRemontee._placer et PercheMeca.placer, perche en ligne
bool NoyauPerches::placer(Object *vo, Object *mo, double s, double dt, bool proche, bool tenue) {
	Node3D *v = Object::cast_to<Node3D>(vo);
	if (v == nullptr || mo == nullptr || boucle.size() < 2 || image != int64_t(Engine::get_singleton()->get_process_frames()) || !en_ligne(s)) {
		return false;
	}
	if (el_q != 0.0) {
		s = modulo(s + el_q * std::sin(Math_PI * modulo(s - el_s0, longueur) / longueur), longueur);
		if (!en_ligne(s)) {
			return false;
		}
	}
	Vector3 p, dir;
	point_cable(s, p, dir);
	const int brin0 = cote(p) == signe_montee ? 0 : 1;
	const double d = -double(p.z);
	for (int k = 0; k < 2; k++) {                    // (poulies de virage : au script)
		for (double dv : virages[k]) {
			if (std::abs(d - dv) < l_virage) {
				return false;
			}
		}
	}
	Pieces &pc = pieces_de(v);
	if (pc.bras == nullptr || pc.attache == nullptr || pc.levier == nullptr || pc.anneaux == nullptr || pc.assiette == nullptr) {
		return false;
	}
	const Noms &N = noms();
	p = p - Vector3(0, fleche_affichee(d, brin0), 0);
	Champ ecart(vo, N.ecart), pente(vo, N.pente), roulis(vo, N.roulis);
	Vector3 dirh = dir;
	if (axe_coude && ecart.v != 0.0) {
		Vector3 a, b, x;
		point_cable(s + 0.3, a, x);
		point_cable(s - 0.3, b, x);
		dirh = a - b;
	}
	dirh.y = 0.0;
	if (dirh.length() < 0.001) {
		dirh = Vector3(0, 0, -1);
	}
	Basis bv = Basis::looking_at(dirh.normalized(), Vector3(0, 1, 0));
	if (!sens_droite) {
		bv = bv * Basis::from_scale(Vector3(-1, 1, 1));
	}
	v->set_transform(Transform3D(bv, p));
	const int brin = cote(p) == signe_montee ? 0 : 1;

	Attache a;
	a.ecart = ecart.v;
	a.pente = pente.v;
	a.roulis = roulis.v;
	a.serrage = double(vo->get(N.serrage));
	const double serrage0 = a.serrage;
	a.bras = pc.bras->get_transform();
	a.oeil = vo->get(N.oeil);
	bool pose = false;

	// guides de pylône : ecart_guides_tkd, ecarter_tkd
	double best = INFINI;
	for (double dg : guides[brin]) {
		if (std::abs(d - dg) < std::abs(best)) {
			best = d - dg;
		}
	}
	const double th_g = std::abs(best) < c_guide_l ? c_guide_e * (1.0 - lisse(c_guide_d0, c_guide_l, std::abs(best))) : 0.0;
	if (!Math::is_equal_approx(th_g, ecart.v)) {
		ecart.v = a.ecart = th_g;
		poser(a);
		pose = true;
	}

	const int64_t im0 = mo->get(N.image);
	if (dt > 0.0 && im0 != image) {
		// VehiculeRemontee.rouler_attache
		{
			double but = 0.0;
			if (proche) {
				const Vector3 q = Basis(Vector3(1, 0, 0), a.pente).inverse().xform(a.bras.basis.xform(Vector3(0, -1, 0)));
				but = borne(std::atan2(double(q.x), std::max(-double(q.y), 0.2)), -c_roulis_max, c_roulis_max);
				const double jeu = lerpd(c_jeu0, c_jeu1, a.serrage);
				but = roulis.v + signe(but - roulis.v) * std::max(std::abs(but - roulis.v) - jeu, 0.0);
			}
			roulis.v += (but - roulis.v) * (1.0 - std::exp(-dt / c_roulis_tau));
			a.roulis = roulis.v;
		}
		mo->set(N.image, image);
		const Transform3D gt = v->get_global_transform();
		const Basis c = cadre(gt.basis);
		const double alt = gt.origin.y;
		ChampV mp(mo, N.p), mvit(mo, N.vit), macc(mo, N.acc), mcx(mo, N.cx), mcz(mo, N.cz);
		Champ theta(mo, N.theta), dtheta(mo, N.dtheta), phi(mo, N.phi), dphi(mo, N.dphi), l(mo, N.l), dl(mo, N.dl);
		Champ phi_p(vo, N.phi_p), dphi_p(vo, N.dphi_p), x_art(vo, N.x_art), vx_art(vo, N.vx_art);
		const bool tenue0 = mo->get(N.tenue);
		if (proche) {
			// _mesurer
			if (image - im0 > pas_lod + 1 || !mp.v.is_finite() || gt.origin.distance_to(mp.v) > 3.0) {
				mp.v = gt.origin;
				mvit.v = Vector3(INFINITY, INFINITY, INFINITY);
				macc.v = Vector3();
			} else {
				const Vector3 vit = (gt.origin - mp.v) / dt;
				mp.v = gt.origin;
				if (mvit.v.is_finite()) {
					const Vector3 acc = c.inverse().xform(((vit - mvit.v) / dt).limit_length(c_a_max));
					macc.v += (acc - macc.v) * std::min(1.0, dt / c_tau_acc);
				}
				mvit.v = vit;
			}
		} else {
			mp.v = Vector3(INFINITY, INFINITY, INFINITY);
			macc.v = Vector3();
		}
		const Basis bo = gt.basis.orthonormalized();
		if (tenue) {
			// _suivre
			const double lv = vo->get(N.longueur);
			const Basis co = cadre(bo);
			const Vector3 q = co.inverse().xform(bo.xform(a.bras.basis.xform(Vector3(0, -1, 0)))).normalized();
			const double th = std::atan2(-double(q.z), -double(q.y));
			const double ph = std::asin(borne(q.x, -1.0, 1.0));
			if (tenue0 && l.v >= 0.0) {
				dl.v = (lv - l.v) / dt;
				dtheta.v = borne((th - theta.v) / dt, -4.0, 4.0);
				dphi.v = borne((ph - phi.v) / dt, -4.0, 4.0);
			} else {
				dl.v = dtheta.v = dphi.v = 0.0;
			}
			l.v = lv;
			theta.v = th;
			phi.v = ph;
			if (!tenue0) {
				mo->set(N.tenue, true);
			}
			mcx.v = co.get_column(0);
			mcz.v = co.get_column(2);
		} else {
			if (tenue0) {
				// _lacher
				mo->set(N.tenue, false);
				mo->set(N.lachee, true);
				dl.v = std::min(dl.v, 0.0);
				phi_p.v = phi.v;
				dphi_p.v = dphi.v;
				x_art.v = NAN;
				vx_art.v = 0.0;
				phi.v = dphi.v = 0.0;
			}
			// _tourner
			const Vector3 cx = c.get_column(0), cz = c.get_column(2);
			if (mcx.v.is_finite()) {
				const double k = cz.dot(mcz.v);
				if (k < 0.9999999 && k > 0.8) {
					const Vector3 q = mcx.v * phi_p.v - mcz.v * theta.v;
					const Vector3 w = mcx.v * dphi_p.v - mcz.v * dtheta.v;
					theta.v = -q.dot(cz);
					dtheta.v = -w.dot(cz);
					phi_p.v = q.dot(cx);
					dphi_p.v = w.dot(cx);
				}
			}
			mcx.v = cx;
			mcz.v = cz;
			// _air
			Vector3 vent;
			double rho;
			air_en(alt, vent, rho);
			vent = c.inverse().xform(vent) + Vector3(0.0, 0.0, v_ligne);
			const double kv = c_k_vent * rho / c_rho_k;
			// VehiculeRemontee.balancer_perche
			{
				const double butee = ecart.v < 0.9 * c_guide_e ? -INFINI : std::atan((c_guide_x1 + 0.04 - double(a.bras.origin.x)) / (1.1 + double(a.bras.origin.y)));
				const double plafond = 1.2;
				const double w2 = 3.0 * 9.81 / (2.0 * c_perche_l), w = std::sqrt(w2);
				const int n = int(borne(std::ceil(dt / 0.01), 1, 32));
				const double h = dt / n;
				const double vx = std::isnan(x_art.v) ? 0.0 : (double(a.oeil.x) - x_art.v) / dt;
				const double dv = 1.5 / c_perche_l * (vx - vx_art.v) / n;
				x_art.v = a.oeil.x;
				vx_art.v = vx;
				bool pousse = vo->get(N.pousse);
				const bool pousse0 = pousse;
				auto contact = [&](double voulu, double sens) {
					if (pousse || dphi_p.v * sens < voulu * sens) {
						pousse = true;
						dphi_p.v = vers(dphi_p.v, voulu, c_contact_a * h);
					}
				};
				for (int k = 0; k < n; k++) {
					dphi_p.v -= dv * std::cos(phi_p.v);
					double a_x = 0.0;
					if (kv > 0.0) {
						const Vector2 u(double(vent.x) - c_r_air * c_perche_l * std::cos(phi_p.v) * dphi_p.v, vent.z);
						a_x += double(u.x) * double(u.length()) * kv;
					}
					dphi_p.v += (-w2 * std::sin(phi_p.v - std::atan(a_x / 9.81)) - 2.0 * c_perche_zeta * w * dphi_p.v) * h;
					if (phi_p.v < butee) {
						contact(std::min((butee - phi_p.v) / c_contact_tau, c_contact_v), 1.0);
					} else if (phi_p.v > plafond) {
						contact(std::max((plafond - phi_p.v) / c_contact_tau, -c_contact_v), -1.0);
					} else {
						pousse = false;
					}
					phi_p.v += dphi_p.v * h;
				}
				phi_p.v = borne(phi_p.v, -1.2, 1.2);
				if (pousse != pousse0) {
					vo->set(N.pousse, pousse);
				}
			}
			// _pas : canne
			if (l.v < 0.0) {
				l.v = double(vo->get(N.longueur));
			}
			if (l.v > c_repos + 1e-4 || dl.v > 0.0) {
				dl.v += (-c_w_tel * c_w_tel * (l.v - c_repos) - 2.0 * c_z_tel * c_w_tel * dl.v) * dt;
				dl.v = borne(dl.v, -c_v_tel, c_v_tel);
				l.v += dl.v * dt;
			}
			if (l.v <= c_repos) {
				l.v = c_repos;
				dl.v = 0.0;
			}
			// pendule dans le plan du câble
			if (proche) {
				const double ge = std::max(G + double(macc.v.y), 2.0);
				const double w2 = 3.0 * G / (2.0 * std::max(c_perche_l, 0.5)), w0 = std::sqrt(w2);
				const int k = int(borne(std::ceil(dt / 0.01), 1, 32));
				const double h = dt / k, r = c_r_air * c_perche_l;
				for (int j = 0; j < k; j++) {
					const Vector3 u(double(vent.x) - r * std::cos(phi.v) * dphi.v, 0.0, double(vent.z) + r * std::cos(theta.v) * dtheta.v);
					const Vector3 f = macc.v - u * (double(u.length()) * kv);
					dtheta.v += (-(w2 / G) * (ge * std::sin(theta.v) - double(f.z) * std::cos(theta.v)) - 2.0 * c_zeta_long * w0 * dtheta.v) * h;
					theta.v = borne(theta.v + dtheta.v * h, -c_angle_max, c_angle_max);
				}
			} else {
				const Vector3 f = vent * (double(vent.length()) * kv);
				const double wl = 1.0 / c_tau_loin, den = 1.0 + 2.0 * wl * dt + wl * wl * dt * dt;
				dtheta.v = (dtheta.v + wl * wl * (std::atan(-double(f.z) / G) - theta.v) * dt) / den;
				theta.v += dtheta.v * dt;
			}
			telescoper(v, pc, l.v);
			a.bras.basis = (bo.inverse() * cadre(bo)) * (Basis(Vector3(1, 0, 0), theta.v) * Basis(Vector3(0, 0, 1), phi_p.v));
			a.serrage = vers(a.serrage, 0.2, 3.0 * dt);
			poser(a);
			pose = true;
		}
		for (Champ *e : { &theta, &dtheta, &phi, &dphi, &l, &dl, &phi_p, &dphi_p, &x_art, &vx_art }) {
			e->rendre();
		}
		for (ChampV *e : { &mp, &mvit, &macc, &mcx, &mcz }) {
			e->rendre();
		}
	}
	// VehiculeRemontee.inclinaison
	const double pt = std::atan2(double(dir.y), double(Vector2(dir.x, dir.z).length()));
	if (!Math::is_equal_approx(pt, pente.v)) {
		pente.v = a.pente = pt;
		poser(a);
		pose = true;
	}
	if (pose) {
		ecrire_attache(v, pc, a);
	}
	ecart.rendre();
	pente.rendre();
	roulis.rendre();
	if (a.serrage != serrage0) {
		vo->set(N.serrage, a.serrage);
	}
	return true;
}

// --- toute la ligne ------------------------------------------------------------------------------------------------------

// LigneRemontee._etape_gdscript, avance des débrayables (vitesse du câble partout : téléski, pas de lanceur)
PackedInt32Array NoyauPerches::avancer(const Array &vehicules, const PackedFloat32Array &magasin, double ds, double s_debrayage) const {
	PackedInt32Array r;
	const int64_t n = std::min(vehicules.size(), magasin.size());
	for (int64_t i = 0; i < n; i++) {
		if (magasin[i] >= 0.0f) {
			continue;
		}
		Array e = vehicules[i];
		const double s = e[1];
		if (modulo(s_debrayage - s, longueur) <= ds) {
			r.append(int32_t(i));
		} else {
			e[1] = modulo(s + ds, longueur);
		}
	}
	return r;
}

// La même, partage selon la distance. 0 : fait ; 1 : à cacher ; 2 : à poser, au loin (une image sur quatre) ; 3 : à poser ;
// 4 : à poser, à moins de 60 m ; 5 : fait, vient de passer au loin ; +8 : était cachée.
PackedByteArray NoyauPerches::trier(const Array &vehicules, const PackedByteArray &caches, const Vector3 &vue, double jusqua, int tour, double dt, double v_marche) const {
	static const StringName *marche = new StringName("marche_loin");
	PackedByteArray r;
	const int64_t n = vehicules.size();
	r.resize(n);
	uint8_t *q = r.ptrw();
	for (int64_t i = 0; i < n; i++) {
		q[i] = 0;
		const Array e = vehicules[i];
		Node3D *v = Object::cast_to<Node3D>(e[0]);
		if (v == nullptr) {
			continue;
		}
		Vector3 p, dir;
		point_cable(e[1], p, dir);
		const double d2 = Vector2(p.x - vue.x, p.z - vue.z).length_squared();
		if (d2 > jusqua * jusqua) {
			q[i] = i < caches.size() && caches[i] == 1 ? 0 : 1;
			continue;
		}
		const bool revient = !v->is_visible();
		if (d2 > 250.0 * 250.0) {
			if ((i + tour) % 4 != 0 && !revient) {
				Vector3 m = v->get(*marche);
				if (m == Vector3()) {
					m = dir.normalized() * v_marche;
					v->set(*marche, m);
					q[i] = 5;
				}
				v->set_position(v->get_position() + m * dt);
				continue;
			}
			q[i] = 2;
		} else {
			q[i] = d2 < 60.0 * 60.0 ? 4 : 3;
		}
		if (revient) {
			q[i] += 8;
		}
	}
	return r;
}

PackedInt32Array NoyauPerches::montantes(const Array &vehicules, const PackedFloat32Array &magasin) const {
	PackedInt32Array r;
	const int64_t n = std::min(vehicules.size(), magasin.size());
	for (int64_t i = 0; i < n; i++) {
		if (magasin[i] >= 0.0f) {
			continue;
		}
		const Array e = vehicules[i];
		const double s = e[1];
		Vector3 p, dir;
		point_cable(s, p, dir);
		if (!en_ligne(s) || double(dir.z) < -0.05 * double(dir.length())) {          // (large : le script juge)
			r.append(int32_t(i));
		}
	}
	return r;
}

PackedFloat64Array NoyauPerches::pres_pylones(const Array &vehicules, const PackedFloat32Array &pylones, double demi_voie) const {
	PackedFloat64Array r;
	const float *t = pylones.ptr();
	const int64_t np = pylones.size(), n = vehicules.size();
	for (int64_t i = 0; i < n; i++) {
		const Array e = vehicules[i];
		Vector3 p, dir;
		point_cable(e[1], p, dir);
		if (std::abs(std::abs(double(p.x)) - demi_voie) > 0.3) {
			continue;
		}
		const double d = -double(p.z);
		for (int64_t k = std::lower_bound(t, t + np, float(d - 6.01)) - t; k < np && t[k] < d + 6.01; k++) {
			const double u = double(t[k]) - d;
			if (std::abs(u) < 6.0) {
				r.append(double(k));
				r.append(cote(p) == signe_montee ? 1.0 : 0.0);
				r.append(u);
			}
		}
	}
	return r;
}

// --- skieur tiré ---------------------------------------------------------------------------------------------------------

// VehiculeRemontee.tendre_perche, débrayables
bool NoyauPerches::tendre(Object *vo, const Vector3 &cible) {
	Node3D *v = Object::cast_to<Node3D>(vo);
	if (v == nullptr) {
		return false;
	}
	Pieces &pc = pieces_de(v);
	if (pc.bras == nullptr || pc.attache == nullptr || pc.levier == nullptr || pc.anneaux == nullptr || pc.assiette == nullptr) {
		return false;
	}
	const Noms &N = noms();
	Champ serrage(vo, N.serrage);
	serrage.v = vers(serrage.v, 1.0, 0.05);
	Attache a;
	a.ecart = vo->get(N.ecart);
	a.pente = vo->get(N.pente);
	a.roulis = vo->get(N.roulis);
	a.serrage = serrage.v;
	a.bras = pc.bras->get_transform();
	poser(a);
	const Vector3 c = cible - a.oeil;
	const double lc = c.length();
	if (lc > 0.3) {
		a.bras.basis = Basis(arc(Vector3(0, -1, 0), c / lc));
		poser(a);
		telescoper(v, pc, lc - c_maillons);
	}
	ecrire_attache(v, pc, a);
	serrage.rendre();
	return true;
}

// PercheMeca.arriere_tire
Vector3 NoyauPerches::arriere(Object *vo, double x_traction) const {
	Node3D *v = Object::cast_to<Node3D>(vo);
	if (v == nullptr) {
		return Vector3(0, 0, 1);
	}
	Vector3 a;
	if (devie) {
		const double d = -double(v->get_position().z);
		const double x = std::max(x_traction, 0.5) + t_retrait;
		a = base.xform(Vector3(decalage(std::max(d - x, 0.0)) - decalage(d), 0.0, x));
	} else {
		a = v->get_global_transform().basis.get_column(2);
	}
	a.y = 0.0;
	return a.normalized();
}

// TractionTeleski
double NoyauPerches::traction(double l, double dl, bool tkd) const {
	if (tkd) {
		const double e = l - c_repos;
		if (e <= 0.0) {
			return 0.0;
		}
		const double plein = c_lmax - c_repos;
		const double f = t_f0_tkd + t_k_tkd * std::min(e, plein) + t_k_ressort * std::max(e - plein, 0.0) + t_butee * std::max(l - (c_lmax + c_etire), 0.0);
		return std::max(f + t_c_tkd * dl * borne(e / 0.3, 0.0, 1.0), 0.0);
	}
	if (l <= 0.0) {
		return 0.0;
	}
	const double f = t_f0_tke + t_k_tke * std::min(l, t_course);
	return std::max(f + t_c_tke * dl * borne(l / 0.3, 0.0, 1.0), 0.0);
}

double NoyauPerches::x_mini(double dy, bool tkd, const Vector2 &o) const {
	if (!tkd) {
		return 0.0;
	}
	dy -= double(o.y);
	const double lo = o.length();
	const double l0 = c_repos + t_attache - lo;
	const double lm = c_lmax + c_etire + t_attache - lo - 0.03;
	const double c = std::min(dy * t_cot, std::sqrt(std::max(lm * lm - dy * dy, 0.0)));
	return std::max(std::max(std::sqrt(std::max(l0 * l0 - dy * dy, 0.0)), c) - t_retrait - double(o.x), 0.0);
}

void NoyauPerches::bilan(double xa, double dy, double dl, double pente, bool tkd, int n, const Vector2 &o, double &somme, double &t, double &l, double &c) const {
	xa += double(o.x);
	dy -= double(o.y);
	const double dist = std::max(std::sqrt(xa * xa + dy * dy), 0.01);
	l = dist + double(o.length()) - (tkd ? t_attache : t_tke_long);
	t = traction(l, dl, tkd);
	c = 1.0 / std::sqrt(1.0 + pente * pente);
	const double s = pente * c, m = t_masse * n;
	if (!tkd && l > t_course) {
		const double porte = t_porte * m * G * dist / std::max(dy, 0.5);
		t = std::min(t, lerpd(std::max(t, porte), porte, borne((l - t_course) / 0.5, 0.0, 1.0)));
	}
	const double le_long = t * (xa * c + dy * s) / dist;
	const double nor = std::max(m * G * c - t * (dy * c - xa * s) / dist, 0.0);
	somme = le_long - m * G * s - t_mu * nor;
}

double NoyauPerches::etablir(double dy0, double pente, bool tkd, int n, const Vector2 &oeil) const {
	double a = 0.0, b = 12.0, somme, t, l, c;
	for (int k = 0; k < 24; k++) {
		const double m = (a + b) * 0.5;
		bilan(m + t_retrait, dy0 + pente * m, 0.0, pente, tkd, n, oeil, somme, t, l, c);
		if (somme < 0.0) {
			a = m;
		} else {
			b = m;
		}
	}
	return std::max(b, x_mini(dy0 + pente * b, tkd, oeil));
}

PackedFloat64Array NoyauPerches::pas_traction(double x, double vs, const Vector2 &oeil, double dt, double vc, double vyc, double dy, double pente, bool tkd, int n) const {
	const int np = int(borne(std::ceil(dt / t_pas), 1, 32));
	const double h = dt / np, m = t_masse * n;
	double d = dy, tension = 0.0, longueur_c = 0.0;
	for (int k = 0; k < np; k++) {
		const double xa = x + t_retrait, xo = xa + double(oeil.x), yo = d - double(oeil.y);
		const double dist = std::max(std::sqrt(xo * xo + yo * yo), 0.01);
		const double dl = (xo * (vc - vs) + yo * (vyc - pente * vs)) / dist;
		double somme, c;
		bilan(xa, d, dl, pente, tkd, n, oeil, somme, tension, longueur_c, c);
		double acc = somme / m * c;
		if (vs <= 0.0 && acc < 0.0) {
			acc = 0.0;
		}
		vs = std::max(vs + borne(acc, -12.0, 12.0) * h, 0.0);
		x = x + (vc - vs) * h;
		d += (vyc - pente * vs) * h;
		const double xm = x_mini(d, tkd, oeil);
		if (x < xm) {
			const double x1 = std::min(xm, x + t_v_contact * h);
			vs = std::max(std::min(vs, vc - (x1 - x) / h), 0.0);
			x = x1;
		}
		x = std::max(x, 0.0);
	}
	PackedFloat64Array r;
	r.resize(4);
	double *q = r.ptrw();
	q[0] = x;
	q[1] = vs;
	q[2] = tension;
	q[3] = longueur_c;
	return r;
}
