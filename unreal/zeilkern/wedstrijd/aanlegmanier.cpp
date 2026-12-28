// Welke manier van aanleggen bij welke wind hoort.
#include "aanlegmanier.h"

#include "../bron/gd.h"

namespace wedstrijd {

using namespace zeil;

static constexpr double HARD = 8.0, STEVIG = 5.5, ZWAK = 3.5;      // m/s, tussen windkracht 5, 4, 3 en 2
static constexpr double SCHUIN = 40.0, DWARS = 65.0;               // graden

Aanlegmanier Aanlegmanier::kies(double hoek, double wind, bool twee_man) {
	Aanlegmanier m;
	if (wind > HARD) {      // grootzeil al neer, op de fok erheen, en die zakt ook vlak ervoor
		const double f = clampf((hoek - 30.0) / 15.0, 0.0, 1.0);
		m.opzij = lerpf(-1.0, -0.8, f);
		m.langs = lerpf(-4.0, -2.2, f);
		m.rest = lerpf(0.49, 0.61, f);
		m.remt = 2.0;
		m.binnen = lerpf(0.8, 0.3, f);
		m.drift = lerpf(0.15, 0.3, f);
		m.macht = lerpf(15.0, 18.0, f);
		m.hoek = lerpf(32.0, 38.5, f);
		m.houdt_vanaf = 1.0;
		m.groot_neer = lerpf(13.0, 25.0, f);
		m.fok_neer = lerpf(8.0, 10.0, f);
	} else if (hoek > DWARS && wind < ZWAK) {      // zwakke wind: hij glijdt lang door
		m = {-1.0, -1.5, 0.42, 1.13, 3.6, 0.4, 15.0, 38.0, 6.0};
	} else if (hoek > SCHUIN && hoek < DWARS && wind < STEVIG) {      // de wind duwt hem van de steiger af, maar niet hard
		m = {0.04, -1.48, 0.52, 1.58, 1.67, 1.27, 14.0, 57.0, 2.4};
	} else if (hoek > SCHUIN && (hoek < DWARS || wind > STEVIG)) {      // de wind duwt hem van de steiger af
		const double f = clampf((hoek - 50.0) / 25.0, 0.0, 1.0);
		m = {lerpf(-0.73, -0.55, f), lerpf(1.14, 0.2, f), lerpf(0.4, 0.38, f), lerpf(1.07, 1.15, f), lerpf(1.95, 1.5, f), 0.6, 20.5, 50.0, lerpf(0.85, 3.5, f)};
	} else if (!twee_man) {      // in de wind opdraaien met losse schoten
		m.opzij = -0.15;
		m.langs = 0.13;
		m.rest = 0.42;
		m.binnen = 1.05;
		m.macht = 38.7;
	}
	return m;
}

bool Drijfmanier::nodig(double wind) { return wind > HARD; }

Uitdrijven Uitdrijven::kies(double wind, bool twee_man) {
	if (twee_man) return {};
	if (wind > HARD) return {};      // dan geldt Drijfmanier
	return {27.0, 3.7, 7.4, 45.0, 0.4, 0.047, 3.5};
}

Drijfmanier Drijfmanier::kies(double hoek) {
	const double f = clampf((hoek - 97.0) / 8.0, 0.0, 1.0);      // komt de wind meer van achteren, dan glijdt hij veel langer door
	const double van_voren = clampf((90.0 - hoek) / 15.0, 0.0, 1.0);      // dan waait hij van de steiger af: harder, hoger en met meer zwaard
	return {0.3 + (90.0 - hoek) * 0.017 - 0.4 * f + 0.13 * van_voren, lerpf(2.0, 16.0, f) - 1.15 * van_voren, lerpf(8.0, 0.0, f) + 5.7 * van_voren, lerpf(0.7, 1.0, f) + 0.07 * van_voren};
}

}  // namespace wedstrijd
