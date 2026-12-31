#pragma once
// Toits et chaussées de la carte (decor.bin), bâtiments relevés (batiments.bin) et emprises des églises, pour la forêt relevée : ni arbre, ni « second arbre » dessus (ReliefHD::foret).
// Sans rien de Godot : vérifié seul (tests/test_obstacles_decor.py).
#include <algorithm>
#include <cmath>
#include <cstdint>
#include <cstring>
#include <unordered_map>
#include <vector>

class ObstaclesDecor {
	struct Forme {
		int debut, n;
		float marge;          // route : demi-chaussée comprise ; toit : autour du contour
		bool toit;
		float ax, az, bx, bz;          // boîte, marge comprise
	};
	std::vector<float> pts;
	std::vector<Forme> formes;
	std::unordered_map<int64_t, std::vector<int>> cases;
	static constexpr float COTE = 32.0f;

	static int64_t cle(int64_t i, int64_t j) { return i * 2000003 + j; }

	void ajouter(int debut, int n, float marge, bool toit) {
		Forme f{ debut, n, marge, toit, 1e30f, 1e30f, -1e30f, -1e30f };
		for (int k = debut; k < debut + n; k++) {
			f.ax = std::min(f.ax, pts[size_t(k) * 2] - marge);
			f.bx = std::max(f.bx, pts[size_t(k) * 2] + marge);
			f.az = std::min(f.az, pts[size_t(k) * 2 + 1] - marge);
			f.bz = std::max(f.bz, pts[size_t(k) * 2 + 1] + marge);
		}
		// (fichier abîmé : une forme démesurée remplirait la mémoire de cases)
		if (!(f.bx - f.ax < 2000.0f && f.bz - f.az < 2000.0f)) {
			return;
		}
		const int r = int(formes.size());
		formes.push_back(f);
		for (int64_t i = int64_t(std::floor(f.ax / COTE)); i <= int64_t(std::floor(f.bx / COTE)); i++) {
			for (int64_t j = int64_t(std::floor(f.az / COTE)); j <= int64_t(std::floor(f.bz / COTE)); j++) {
				cases[cle(i, j)].push_back(r);
			}
		}
	}

public:
	static constexpr float MARGE_TOIT = 1.0f;          // m, du tronc
	static constexpr float MARGE_ROUTE = 0.5f;

	// decor.bin (outils/pack_hd_station.py) ; faux si le fichier est tronqué ou d'un autre format.
	// Rien n'est alors gardé, même des formes déjà lues : la forêt est celle d'un décor absent.
	bool lire(const uint8_t *d, size_t taille) {
		vider();
		if (!lire_formes(d, taille)) {
			vider();
			return false;
		}
		return true;
	}

	// batiments.bin (outils/batiments_releves.py) : le contour de chaque corps ; mêmes règles que lire().
	bool lire_releves(const uint8_t *d, size_t taille) {
		vider();
		if (!lire_corps(d, taille)) {
			vider();
			return false;
		}
		return true;
	}

	// Emprise en plus de decor.bin (églises dessinées à part) : quatre coins à la suite, marge déjà comprise.
	void ajouter_quadrilatere(const float *p) {
		const int debut = int(pts.size() / 2);
		pts.insert(pts.end(), p, p + 8);
		ajouter(debut, 4, 0.0f, true);
	}

private:
	void vider() {
		pts.clear();
		formes.clear();
		cases.clear();
	}

	bool lire_corps(const uint8_t *d, size_t taille) {
		uint32_t t[4];          // marque, version, zones, bâtiments
		if (taille < 16 || std::memcmp(d, "PNBR", 4) != 0) {
			return false;
		}
		std::memcpy(t, d, 16);
		if (t[1] != 1) {
			return false;
		}
		uint64_t o = 16 + 12 * uint64_t(t[2]);
		for (uint32_t k = 0; k < t[3]; k++) {
			if (o + 40 > taille) {
				return false;
			}
			const int corps = d[o];
			int32_t c[2];
			std::memcpy(c, d + o + 30, 8);
			o += 40;
			for (int j = 0; j < corps; j++) {
				if (o + 8 > taille || o + 8 + 5 * uint64_t(d[o]) > taille) {
					return false;
				}
				const int n = d[o], debut = int(pts.size() / 2);
				for (int q = 0; q < n; q++) {
					int16_t a[2];
					std::memcpy(a, d + o + 8 + size_t(q) * 4, 4);
					pts.push_back((float(c[0]) + a[0]) * 0.1f);
					pts.push_back((float(c[1]) + a[1]) * 0.1f);
				}
				if (n >= 3) {
					ajouter(debut, n, MARGE_TOIT, true);
				}
				o += 8 + 5 * uint64_t(n);
			}
		}
		return o == taille;
	}

	bool lire_formes(const uint8_t *d, size_t taille) {
		if (taille < 20 || std::memcmp(d, "PNDC", 4) != 0) {
			return false;
		}
		uint32_t nb, nr;
		std::memcpy(&nb, d + 8, 4);
		std::memcpy(&nr, d + 12, 4);
		size_t o = 20;
		for (uint64_t k = 0; k < uint64_t(nb) + nr; k++) {
			const bool toit = k < nb;
			if (o + 14 > taille) {
				return false;
			}
			const int n = toit ? d[o] : d[o] | (d[o + 1] << 8);
			const float marge = toit ? MARGE_TOIT : float(d[o + 2]) * 0.05f + MARGE_ROUTE;
			const size_t p = o + (toit ? 6 : 4);
			if (n < 1 || p + 8 + size_t(n - 1) * 4 > taille) {
				return false;
			}
			const int debut = int(pts.size() / 2);
			int32_t x, z;
			std::memcpy(&x, d + p, 4);
			std::memcpy(&z, d + p + 4, 4);
			for (int q = 0; q < n; q++) {
				if (q > 0) {
					int16_t a[2];
					std::memcpy(a, d + p + 4 + size_t(q) * 4, 4);
					x += a[0];
					z += a[1];
				}
				pts.push_back(float(x) * 0.1f);
				pts.push_back(float(z) * 0.1f);
			}
			if (toit) {
				ajouter(debut, n, marge, true);
			} else {
				for (int q = 0; q + 1 < n; q++) {
					ajouter(debut + q, 2, marge, false);
				}
			}
			o += (toit ? 14 : 12) + size_t(n - 1) * 4;
		}
		return true;
	}

public:
	bool touche(float x, float z) const {
		const auto it = cases.find(cle(int64_t(std::floor(x / COTE)), int64_t(std::floor(z / COTE))));
		if (it == cases.end()) {
			return false;
		}
		for (const int r : it->second) {
			const Forme &f = formes[size_t(r)];
			if (x < f.ax || x > f.bx || z < f.az || z > f.bz) {
				continue;
			}
			bool dedans = false;
			const int cotes = f.toit ? f.n : f.n - 1;
			for (int q = 0; q < cotes; q++) {
				const float *a = &pts[size_t(f.debut + q) * 2], *b = &pts[size_t(f.debut + (q + 1) % f.n) * 2];
				const float ux = b[0] - a[0], uz = b[1] - a[1];
				const float t = std::min(std::max(((x - a[0]) * ux + (z - a[1]) * uz) / std::max(ux * ux + uz * uz, 1e-6f), 0.0f), 1.0f);
				const float dx = x - (a[0] + ux * t), dz = z - (a[1] + uz * t);
				if (dx * dx + dz * dz < f.marge * f.marge) {
					return true;
				}
				if ((a[1] > z) != (b[1] > z) && x < a[0] + (z - a[1]) / (b[1] - a[1]) * ux) {
					dedans = !dedans;
				}
			}
			if (f.toit && dedans) {
				return true;
			}
		}
		return false;
	}
};
