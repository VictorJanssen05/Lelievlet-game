// Wanneer iemand aan boord juicht, en hoe hij meeveert met een klap.
#include "meeleven.h"

#include <algorithm>
#include <cmath>

namespace vletspel {

namespace {
constexpr double STIJF = 9.0, DEMP = 0.55;           // rad/s, en hoe snel het uitveert
constexpr double STOOT = 1.9;                        // rad/s per m/s van de klap
constexpr double HOOGUIT = 1.6;                      // m/s: harder schiet niemand door
constexpr double VOELBAAR = 0.15;                    // m/s
}

double Meeleven::kans() {
	lot = lot * 1664525u + 1013904223u;
	return (lot >> 8) / 16777216.0;
}

void Meeleven::stap(double dt, const Beleefd& b, int aantal, int nummer) {
	if (lot == 0) lot = static_cast<uint32_t>(nummer + 5) * 2654435761u;
	const bool alles = begonnen && b.gehaald > was.gehaald, iets = begonnen && !alles && b.gelukt > was.gelukt;
	const int een = iets && aantal > 1 ? 1 + static_cast<int>(kans() * (aantal - 1)) % (aantal - 1) : -1;
	for (int i = 0; i < MENSEN; i++) {
		Een& w = wie[i];
		if ((alles || i == een) && i < aantal && w.t <= 0.0) {
			w.wacht = (alles ? 0.02 : 0.15) + 0.4 * kans();
			w.manier = static_cast<uint32_t>(kans() * 1000.0);
		}
		if (w.t > 0.0) w.t += dt;
		else if (w.wacht >= 0.0 && (w.wacht -= dt) < 0.0) w.t = 1e-3;
		if (b.klap > VOELBAAR) {
			w.stoot = std::min(b.klap, HOOGUIT);
			w.schrik = 0.02 + 0.05 * kans();
		}
		if (w.stoot > 0.0 && (w.schrik -= dt) <= 0.0) {
			w.snel += w.stoot * STOOT * (0.8 + 0.4 * kans());
			w.stoot = 0.0;
		}
		for (double t = std::min(dt, 0.25); t > 1e-9; t -= 1.0 / 120.0) {
			const double h = std::min(t, 1.0 / 120.0);
			w.snel -= (STIJF * STIJF * w.schiet + 2.0 * DEMP * STIJF * w.snel) * h;
			w.schiet += w.snel * h;
		}
	}
	was = b;
	begonnen = true;
}

}  // namespace vletspel
