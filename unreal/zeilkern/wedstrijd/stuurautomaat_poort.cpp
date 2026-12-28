// De stuurautomaat door een poortje tegen de wind in: niet op goed geluk kruisen, maar op tijd overstag zodat hij in een rechte lijn tussen de boeien door vaart.
#include "stuurautomaat.h"

namespace wedstrijd {

static constexpr double IN_DE_WIND = 62.0;                 // graden: staat het poortje verder van de wind, dan vaart hij er gewoon recht op af
static constexpr double HOOG = 50.0;                       // graden: op het laatste stuk mag hij even zo hoog varen
static constexpr double DRIFT = 5.0;                       // graden die hij aan de wind opzij wegdrijft
static constexpr double LIJN = 67.0, AANLOOP = 42.0;       // graden van de wind en m: van daar begint de laatste rechte lijn
static constexpr double VRIJ = 9.0;                        // m voorbij de boeien van het vorige poortje
static constexpr double RAND = 2.4;                        // m vrij van de boei

bool Stuurautomaat::tegen_de_wind(const Poort& p, double wind) {
	return p.is_lijn() && absf(wrapf(kompas_van(p.richting) - wind, -GD_PI, GD_PI)) < deg_to_rad(IN_DE_WIND);
}

double Stuurautomaat::door_poort(const Poort& p, const Vector2& plek, double koers, double wind, double dt) {
	const Vector2 van = plek - p.midden, opzij = rechts_van(p.richting);
	const double langs = van.dot(p.richting), ver = van.length();
	if (lijn.kant == 0.0 || lijn.midden.distance_to(p.midden) > 0.1) {      // over deze boeg gaat hij erdoor
		const double hoek = wrapf(kompas_van(p.richting) - wind, -GD_PI, GD_PI);
		lijn = {p.midden, absf(hoek) > deg_to_rad(4.0) ? signf(hoek) : van.dot(opzij) > 0.0 ? -1.0 : 1.0, false};
	}
	const double k = lijn.kant, peiling = kompas_van(-van), q = rad_to_deg(wrapf(peiling - wind, -GD_PI, GD_PI)) * k;
	const bool goede_boeg = wrapf(koers - wind, -GD_PI, GD_PI) * k > 0.0;
	const double scheef = absf(wrapf(peiling - kompas_van(p.richting), -GD_PI, GD_PI));
	const auto past = [&] {      // zo hoog als hij kan: komt hij dan tussen de boeien door?
		const Vector2 spoor = richting_van(wind + k * deg_to_rad(HOOG + DRIFT));
		const double naar = spoor.dot(p.richting);
		return langs < 0.0 && naar > 0.15 && absf((van + spoor * (-langs / naar)).dot(opzij)) < p.breed * 0.5 - RAND;
	};
	if (!lijn.recht) {
		lijn.recht = langs < 0.0 && scheef < deg_to_rad(72.0) && (goede_boeg && !wendt ? ver > 8.0 && (q > KRUIS + DRIFT || past()) : q > LIJN - 2.0 && ver > 26.0);
	} else if (langs > 1.0) {
		lijn.recht = false;
	} else if (goede_boeg && !wendt && q < HOOG + DRIFT && !past()) {
		lijn.recht = false;
	}
	const double rel = wrapf(koers - wind, -GD_PI, GD_PI);
	const bool vrij = vorige.size() != 2 || ((vorige[0] + vorige[1]) * 0.5).distance_to(plek) > vorige[0].distance_to(vorige[1]) * 0.5 + VRIJ;
	if (!vrij && !wendt && absf(rel) < deg_to_rad(120.0) && (!lijn.recht || !goede_boeg)) return fposmod(wind + signf(rel) * maxf(absf(rel), deg_to_rad(KRUIS)), GD_TAU);      // pas overstag als hij de boeien achter zich heeft
	if (lijn.recht) {
		boeg_kant = k;
		return fposmod(wind + k * deg_to_rad(maxf(HOOG, q - DRIFT)), GD_TAU);
	}
	Poort begin = p;      // eerst naar het begin van de rechte lijn, vanuit elke richting
	begin.midden = p.midden - richting_van(wind + k * deg_to_rad(LIJN)) * AANLOOP;
	begin.richting = (begin.midden - plek).normalized();
	return koers_naar(begin, plek, koers, wind, dt);
}

}  // namespace wedstrijd
