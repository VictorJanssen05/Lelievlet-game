// Het zeildoek in beeld: een bakke fok ligt om de mast en niet erdoorheen, en het achterlijk loopt zonder knik langs de zeillatten.
#include <cmath>
#include <cstdio>

#include "../bron/gd.h"
#include "lees_los.h"
#include "vlet_spel.h"

using namespace vletspel;

constexpr double MAST_X = 0.895, MAST_DIK = 0.045;      // m, vlet_mast.glb

/// Hoe dicht de fok bij het hart van de mast komt, in m; elke zijde van het net telt, dus ook tussen de punten.
static double tot_de_mast(const Zeil& z, size_t rij) {
	double dichtst = 9.0;
	const auto kijk = [&](const Punt& a, const Punt& b) {
		if (a.y < 0.1 || a.y > 5.3) return;
		const double dx = b.x - a.x, dz = b.z - a.z, l = dx * dx + dz * dz;
		const double t = l > 0.0 ? std::fmax(0.0, std::fmin(1.0, ((MAST_X - a.x) * dx - a.z * dz) / l)) : 0.0;
		dichtst = std::fmin(dichtst, std::hypot(a.x + dx * t - MAST_X, a.z + dz * t));
	};
	for (size_t k = 0; k < z.punten.size(); k++) {
		if ((k + 1) % rij != 0) kijk(z.punten[k], z.punten[k + 1]);
		if (k + rij < z.punten.size()) kijk(z.punten[k], z.punten[k + rij]);
	}
	return dichtst;
}

/// De scherpste hoek in het achterlijk, in graden.
static double knik(const Zeil& z, size_t rij) {
	double ergst = 0.0;
	for (size_t k = 2 * rij - 1; k + rij < z.punten.size(); k += rij) {
		const Punt &a = z.punten[k - rij], &b = z.punten[k], &c = z.punten[k + rij];
		const zeil::Vector3 v(b.x - a.x, b.y - a.y, b.z - a.z), w(c.x - b.x, c.y - b.y, c.z - b.z);
		ergst = std::fmax(ergst, std::acos(std::fmin(1.0, zeil::getal(v.normalized().dot(w.normalized())))) * 57.29578);
	}
	return ergst;
}

int test_doek(const std::string& spel) {
	int mis = 0;
	const auto kijk = [&](bool goed, const char* wat, double w) {
		if (!goed) mis++;
		std::printf("%s zeildoek: %s (%.3f)\n", goed ? "[GOED]" : "[FOUT]", wat, w);
	};
	double hoek[2] = {};
	for (int recht = 0; recht < 2; recht++) {
		double bij = 9.0;
		int bak = 0;
		for (const double koers : {60.0, 80.0, 100.0, 140.0}) {
			VletSpel s(recht == 1);
			s.laad([&](const char* n) { return lees_los(spel, n); });
			const size_t rij = s.zeil(0).punten.size() == 195 ? 15 : 19;
			for (int i = 0; i < 720; i++) {
				Invoer in;
				in.automaat = true;
				in.koers_doel = koers;
				in.fok_over = i == 240;
				s.verder(1.0 / 60.0, in);
				if (i > 120 && i < 240) hoek[recht] = std::fmax(hoek[recht], knik(s.zeil(0), rij));
				if (i <= 240) continue;
				bak += s.meters().fok_bak;
				bij = std::fmin(bij, tot_de_mast(s.zeil(1), rij));
			}
		}
		if (recht) kijk(bij < MAST_DIK, "zonder de nieuwe tekenwijze ging de bakke fok wel door de mast, in m", bij);
		else kijk(bij > MAST_DIK && bak > 600, "een bakke fok blijft buiten de mast, ook bij het overgaan, in m", bij);
	}
	kijk(hoek[0] < 0.45 * hoek[1], "het achterlijk loopt vloeiend, scherpste hoek in graden", hoek[0]);
	kijk(hoek[1] > 1.0, "en dat was eerst hoekig, scherpste hoek in graden", hoek[1]);
	return mis;
}
