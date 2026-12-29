// De golf achter de boot staat stil ten opzichte van de romp, ook in de beelden waarin er geen nieuw veld is.
#include <algorithm>
#include <cmath>
#include <cstdio>

#include "hekgolf.h"

using namespace vletspel;

static double lees(const Hekgolf& h, double ox, double oz, double x, double z) {
	const double a = (x - ox) / Hekgolf::TEXEL, b = (z - oz) / Hekgolf::TEXEL;
	const int i = static_cast<int>(std::floor(a)), j = static_cast<int>(std::floor(b));
	const auto p = [&](int k, int l) { return h.veld()[static_cast<size_t>((l * Hekgolf::N + k) * 4)]; };
	const double f = a - i, g = b - j;
	return (p(i, j) * (1.0 - f) + p(i + 1, j) * f) * (1.0 - g) + (p(i, j + 1) * (1.0 - f) + p(i + 1, j + 1) * f) * g;
}

/// h kent het patroon van een vlet al. Rechtuit op 2,4 m/s, met om de drie beelden een nieuw veld; geeft hoeveel er mis is.
int test_hekschuif(Hekgolf h) {
	h.vergeet();
	h.zet_buren({});
	const double dt = 1.0 / 60.0, v = 2.4;
	double met = 0.0, zonder = 0.0, was[2][60] = {};
	for (int i = 0; i < 24; i++) {
		const double x = i * dt * v;
		h.volg(x, 0.0, v, 0.0, 100.0 + i * dt);
		if (i % 3 == 0 && h.begin()) {
			for (int n = 0; n < Hekgolf::BLOKKEN; n++) h.blok(n);
			h.klaar();
		}
		const Hekgolf::Plek2 mee = h.schuif(h.veld_boot());
		for (int k = 0; k < 60; k++) {      // punten die met de boot meevaren: daar hoort de hoogte gelijk te blijven
			const double px = x - 2.0 - 0.7 * (k % 15), pz = 1.0 + 0.9 * (k / 15);
			const double a = lees(h, h.hoek_x() + mee.x, h.hoek_z() + mee.z, px, pz), b = lees(h, h.hoek_x(), h.hoek_z(), px, pz);
			if (i > 0) {
				met = std::max(met, std::fabs(a - was[0][k]));
				zonder = std::max(zonder, std::fabs(b - was[1][k]));
			}
			was[0][k] = a;
			was[1][k] = b;
		}
	}
	h.volg(500.0, 0.0, v, 0.0, 100.5);
	const Hekgolf::Plek2 ver = h.schuif(h.veld_boot());
	const bool ok = met < 0.35 * zonder && zonder > 0.001 && ver.x == 0.0 && ver.z == 0.0;
	std::printf("%s golf achter de boot: verspringt per beeld hooguit %.1f mm naast de romp, zonder meeschuiven %.1f mm\n", ok ? "[GOED]" : "[FOUT]", met * 1000.0, zonder * 1000.0);
	return ok ? 0 : 1;
}
