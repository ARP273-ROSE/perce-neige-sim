// Perches des téléskis débrayables (C++, GDExtension) : la pose et le pendule d'une perche en ligne, en un appel, au lieu
// d'une cinquantaine de microsecondes de GDScript (LigneRemontee._placer, PercheMeca, VehiculeRemontee). Mêmes formules, dans le
// même ordre et avec les mêmes précisions (nombres en double, vecteurs en simple) : toute formule changée d'un côté doit
// l'être de l'autre (banc_perches_natives compare les deux, perche par perche).
//
// L'état de chaque perche reste dans ses objets GDScript (VehiculeRemontee, PercheMeca) : le module le lit et l'y remet. Le
// script peut donc reprendre la main à tout instant : gares, virages, magasin, rangement et module absent.
#pragma once

#include <godot_cpp/classes/node3d.hpp>
#include <godot_cpp/classes/ref_counted.hpp>
#include <godot_cpp/variant/array.hpp>
#include <godot_cpp/variant/dictionary.hpp>
#include <godot_cpp/variant/packed_byte_array.hpp>
#include <godot_cpp/variant/packed_float32_array.hpp>
#include <godot_cpp/variant/packed_float64_array.hpp>
#include <godot_cpp/variant/packed_int32_array.hpp>
#include <godot_cpp/variant/packed_vector3_array.hpp>
#include <godot_cpp/variant/transform3d.hpp>
#include <godot_cpp/variant/vector2.hpp>

#include <unordered_map>
#include <vector>

namespace godot {

class NoyauPerches : public RefCounted {
	GDCLASS(NoyauPerches, RefCounted)

	// pièces d'une perche ; elles vivent et meurent avec son véhicule
	struct Pieces {
		Node3D *bras = nullptr, *attache = nullptr, *levier = nullptr, *anneaux = nullptr;
		Node3D *ressort = nullptr, *bas = nullptr, *assiette = nullptr;
		std::vector<Node3D *> coulisses;
		double l_posee = -1.0;           // dernière longueur posée par le module
	};
	std::unordered_map<uint64_t, Pieces> pieces;

	// ce que poser_attache_tkd lit et écrit
	struct Attache {
		double ecart = 0.0, roulis = 0.0, pente = 0.0, serrage = 0.0;
		Vector3 oeil;
		Transform3D bras, levier;
		Basis attache;
	};

	// --- constantes (GDScript : seule source) ---
	double c_bascule = 0.12, c_guide_e = 1.2, c_guide_l = 1.3, c_guide_x1 = 0.196, c_guide_d0 = 0.0;
	double c_repos = 3.65, c_lmax = 5.75, c_etire = 0.22, c_boitier = 0.8, c_crosse = 0.45, c_fut = 2.35, c_recouvre = 0.3;
	double c_maillons = 0.11;
	Vector3 c_tourillon, c_levier_bout;
	double c_perche_l = 3.6, c_perche_zeta = 0.15, c_contact_tau = 0.1, c_contact_v = 0.8, c_contact_a = 25.0;
	double c_roulis_tau = 0.15, c_jeu0 = 0.01, c_jeu1 = 0.05, c_roulis_max = 0.5;
	double c_tau_acc = 0.2, c_a_max = 30.0, c_zeta_long = 0.15, c_angle_max = 1.57, c_w_tel = 2.0, c_z_tel = 1.0, c_v_tel = 0.9;
	double c_k_vent = 0.0044, c_rho_k = 1.2, c_tau_loin = 0.5, c_r_air = 0.667;
	double t_masse = 80.0, t_mu = 0.05, t_retrait = 0.12, t_pas = 0.008, t_f0_tke = 60.0, t_k_tke = 150.0, t_c_tke = 160.0;
	double t_course = 8.0, t_porte = 0.9, t_butee = 6000.0, t_f0_tkd = 30.0, t_k_tkd = 170.0, t_c_tkd = 170.0, t_k_ressort = 1500.0;
	double t_v_contact = 1.0, t_cot = 0.8, t_attache = 0.45, t_tke_long = 2.24;

	// --- ligne (repère de la ligne) ---
	PackedVector3Array boucle;
	PackedFloat32Array cumul;
	double longueur = 0.0, signe_montee = 1.0, longueur_h = 0.0, demi_appui = 0.0;
	std::vector<double> z_debut, z_fin, appuis;
	bool sens_droite = true, axe_coude = false, devie = false;
	std::vector<double> px, pd;                    // pylônes : décalage de l'axe
	std::vector<double> guides[2], virages[2];     // [montée, descente] : roues portantes, poulies de virage
	PackedFloat32Array sommets[2];
	double l_virage = 0.0;

	// --- image ---
	int64_t image = -1;
	int pas_lod = 1;
	double v_ligne = 0.0, onde_amp = 0.0, onde_t = 0.0, a_montee = 0.0, w_veh[2] = { 0.0, 0.0 };
	double el_q = 0.0, el_s0 = 0.0;
	bool champ = false;
	Basis base;                                    // repère de la ligne dans le monde
	Vector3 vent_uni, vent_plus;
	double rafale = 0.0, derive = 0.0;
	double alt0 = 0.0, alt_pas = 1.0;
	PackedFloat64Array air;                        // par altitude : vent, cap (degrés), rafales en plus, masse volumique

	Pieces &pieces_de(Node3D *v);
	void point_cable(double s, Vector3 &p, Vector3 &dir) const;
	bool en_ligne(double s) const;
	double decalage(double d) const;
	double cote(const Vector3 &p) const;
	double fleche(double d, int brin) const;
	double fleche_affichee(double d, int brin) const;
	void air_en(double alt, Vector3 &vent, double &rho) const;
	double rho_en(double alt) const;
	void poser(Attache &a) const;
	void ecrire_attache(Node3D *v, Pieces &p, const Attache &a) const;
	void telescoper(Node3D *v, Pieces &p, double l) const;
	double longueur_coulisse(int k) const { return c_fut - 0.05 * double(k + 1); }
	static Basis cadre(const Basis &b);

	double traction(double l, double dl, bool tkd) const;
	double x_mini(double dy, bool tkd, const Vector2 &o) const;
	void bilan(double xa, double dy, double dl, double pente, bool tkd, int n, const Vector2 &o, double &somme, double &t, double &l, double &c) const;

protected:
	static void _bind_methods();

public:
	void set_constantes(const Dictionary &c);
	void set_ligne(const Dictionary &l);
	void debut_image(const Dictionary &d);
	void set_air(double p_alt0, double p_pas, const PackedFloat64Array &p_air);
	/// Vrai : perche posée. Faux : rien n'a été touché, au script de la poser.
	bool placer(Object *vo, Object *mo, double s, double dt, bool proche, bool tenue);
	/// Avance d'une image les perches prises au câble ; rend celles qui arrivent au débrayage, pas avancées.
	PackedInt32Array avancer(const Array &vehicules, const PackedFloat32Array &magasin, double ds, double s_debrayage) const;
	/// Que faire de chaque perche, selon sa distance au point de vue : voir PerchesNatives.poser.
	PackedByteArray trier(const Array &vehicules, const PackedByteArray &caches, const Vector3 &vue, double jusqua, int tour, double dt, double v_marche) const;
	/// Perches qu'un skieur peut tenir : hors magasin, brin montant ou gare amont.
	PackedInt32Array montantes(const Array &vehicules, const PackedFloat32Array &magasin) const;
	/// Perches à moins de 6 m d'un pylône (LigneRemontee._galets) : [rang du pylône, brin montant, écart]…
	PackedFloat64Array pres_pylones(const Array &vehicules, const PackedFloat32Array &pylones, double demi_voie) const;
	bool tendre(Object *vo, const Vector3 &cible);
	Vector3 arriere(Object *vo, double x_traction) const;
	/// [x, vs, tension, longueur]
	PackedFloat64Array pas_traction(double x, double vs, const Vector2 &oeil, double dt, double vc, double vyc, double dy, double pente, bool tkd, int n) const;
	double etablir(double dy0, double pente, bool tkd, int n, const Vector2 &oeil) const;
	int version() const { return 1; }
};

} // namespace godot
