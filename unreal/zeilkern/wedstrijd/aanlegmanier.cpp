// Welke manier van aanleggen bij welke wind hoort.
#include "aanlegmanier.h"

#include "../bron/gd.h"

namespace wedstrijd {

using namespace zeil;

static constexpr double HARD = 8.0, STEVIG = 5.5, ZWAK = 3.5;      // m/s, tussen windkracht 5, 4, 3 en 2
static constexpr double SCHUIN = 40.0, DWARS = 65.0;               // graden

Aanlegmanier Aanlegmanier::kies(double hoek, double wind) {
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
	} else if (hoek > SCHUIN && (hoek < DWARS || wind > STEVIG)) {      // de wind duwt hem van de steiger af
		m = {-0.55, 0.2, 0.38, clampf(0.75 + (hoek - 50.0) * 0.016, 0.75, 1.15), 1.5, 0.6, 20.0, 50.0, 3.5};
	}
	return m;      // en anders in de wind opdraaien met losse schoten
}

bool Drijfmanier::nodig(double wind) { return wind > HARD; }

Drijfmanier Drijfmanier::kies(double hoek) {
	const double f = clampf((hoek - 97.0) / 8.0, 0.0, 1.0);      // komt de wind meer van achteren, dan glijdt hij veel langer door
	return {0.3 + (90.0 - hoek) * 0.017 - 0.4 * f, lerpf(2.0, 16.0, f), lerpf(8.0, 0.0, f), lerpf(0.7, 1.0, f)};
}

}  // namespace wedstrijd
