// Welke koers vrij blijft van alle andere boten.
#include "uitwijken.h"

#include <algorithm>
#include <array>
#include <cmath>

namespace wedstrijd {

using namespace zeil;

static constexpr int VOORUIT = 20;                        // s dat hij vooruit kijkt, in stappen van een seconde
static constexpr double DRAAIT = 0.10;                    // rad per meter, zo krap draait een vlet: zonder vaart bijna niet
static constexpr double HOOGST = 50.0;                    // graden van de wind: hoger kan hij niet varen
static constexpr double OEVER = -22.0;                    // m tot de kant
static constexpr double VOORRANG_M = 22.0;                // m: wie voorrang heeft houdt koers tot de ander zo dichtbij is
static constexpr double OM = 0.03, WISSEL = 0.012;        // punten eraf per graad naast zijn eigen koers, en naast het vorige antwoord
static constexpr double OVERSTAG = 4.0;                   // punten eraf voor een koers aan de andere kant van de wind: dan ligt hij even stil

static double hoek(double a, double b) { return wrapf(a - b, -GD_PI, GD_PI); }

/// Waar een boot de komende seconden is als hij naar deze koers draait; NAN = hij vaart rechtdoor.
using Spoor = std::array<Vector2, VOORUIT>;
static Spoor spoor(const Vaartuig& a, double koers, double wind_van) {
	Spoor uit;
	const double snel = a.vaart.dot(a.boeg()), rond = DRAAIT * maxf(0.3, snel);
	const Vector2 opzij = a.vaart - a.boeg() * snel;      // verlijeren
	double nu = GD_PI * 0.5 - a.yaw;
	Vector2 p = a.plek;
	for (Vector2& q : uit) {
		if (std::isfinite(koers)) nu += clampf(hoek(koers, nu), -rond, rond);
		const bool in_de_wind = absf(hoek(nu, wind_van)) < deg_to_rad(HOOGST - 8.0);      // dan loopt de vaart eruit
		p = p + Vector2(std::sin(nu), -std::cos(nu)) * (in_de_wind ? 0.6 * snel : snel) + opzij;
		q = p;
	}
	return uit;
}

/// Hoe dichtbij een ander komt (m, hooguit ruim) als boot a nu naar deze koers draait.
static double vrij(const Vaartuig& a, const std::vector<Spoor>& anderen, double koers, double wind_van, double ruim) {
	const Spoor ik = spoor(a, koers, wind_van);
	double dichtst = ruim;
	for (const Spoor& b : anderen) for (int t = 0; t < VOORUIT; t++) dichtst = minf(dichtst, ik[t].distance_to(b[t]));
	return dichtst;
}

double ruim_uitwijken(const std::vector<Vaartuig>& alle, size_t i, const Wijkvraag& v) {
	const Vaartuig& a = alle[i];
	const Vector2 wind(-std::sin(v.wind_van), std::cos(v.wind_van));
	std::vector<Spoor> anderen;
	for (size_t j = 0; j < alle.size(); j++) {
		const double ver = alle[j].plek.distance_to(a.plek);
		if (j == i || ver > v.ruim + VOORUIT * (a.vaart.length() + alle[j].vaart.length() + 0.5)) continue;
		if (ver > VOORRANG_M && beslis(a, alle[j], wind).wijkt == ANDER) continue;
		anderen.push_back(spoor(alle[j], j < v.sturen.size() ? v.sturen[j] : NAN, v.wind_van));
	}
	if (anderen.empty()) return NAN;
	const double over = hoek(GD_PI * 0.5 - a.yaw, v.wind_van);
	const auto door_de_wind = [&](double koers) {
		const double w = hoek(koers, v.wind_van);
		return w * over < 0.0 && absf(w) + absf(over) < GD_PI;
	};
	const bool wil_om = door_de_wind(v.gewenst);      // dan kost overstag niets extra: anders stelt hij het uit zolang er iemand in de buurt is
	const auto punten = [&](double koers) {
		double n = vrij(a, anderen, koers, v.wind_van, v.ruim) - OM * rad_to_deg(absf(hoek(koers, v.gewenst)));
		if (std::isfinite(v.was)) n -= WISSEL * rad_to_deg(absf(hoek(koers, v.was)));
		if (!wil_om && door_de_wind(koers)) n -= OVERSTAG;
		return n;
	};
	double beste = punten(v.gewenst), koers = NAN;
	for (int k = 0; k < 36; k++) {
		const double kies = k * GD_TAU / 36.0;
		if (absf(hoek(kies, v.wind_van)) < deg_to_rad(HOOGST)) continue;
		const Vector2 daar = a.plek + Vector2(std::sin(kies), -std::cos(kies)) * 25.0;
		if (v.plas && v.plas->land_sdf(daar.x, daar.y) > OEVER) continue;
		if (const double n = punten(kies); n > beste + 0.3) beste = n, koers = kies;
	}
	return koers;
}

}  // namespace wedstrijd
