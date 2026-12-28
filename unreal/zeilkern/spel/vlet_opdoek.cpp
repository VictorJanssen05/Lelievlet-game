// Gestreken zeilen: hoe het doek dan ligt en de zeilbandjes eromheen (opdoek.h).
#include "opdoek.h"
#include "vlet_binnen.h"

namespace vletspel {

namespace opdoek {

constexpr double BAND_GROOT[3] = {0.14, 0.50, 0.86};      // deel van de lengte
constexpr double BUIK = 0.075;       // m: zo ver bolt het gevouwen grootzeil opzij
constexpr double ZICHT = 0.156;      // zoveel van het doek ligt aan elke kant buiten; de rest, met het nummer, zit binnenin
constexpr int HOEKEN = 8;            // een bandje om het grootzeil bestaat uit zoveel stukjes

/// 1 onder een bandje, 0 ernaast: daar is het doek ingesnoerd.
static double snoer(const double (&banden)[3], double u, double lengte) {
	double uit = 0.0;
	for (const double b : banden) {
		const double d = (u - b) * lengte / 0.07;
		uit = maxf(uit, std::exp(-d * d));
	}
	return uit;
}

double dicht(double hijs) {
	const double t = clampf((hijs - 0.02) / 0.15, 0.0, 1.0);
	return 1.0 - t * t * (3.0 - 2.0 * t);
}

Vector3 groot(const Vector3& voet, const Vector3& kop, double u, double v) {
	const double kant = v < 0.5 ? -1.0 : 1.0;
	if (v > ZICHT && v < 1.0 - ZICHT) {      // binnenin, van de gaffel terug naar de giek
		const double t = (v - ZICHT) / (1.0 - 2.0 * ZICHT);
		return kop.lerp(voet, t) + Vector3(0.0, 0.0, 0.2 * BUIK * std::sin(6.0 * GD_PI * t));
	}
	const double t = v < 0.5 ? v / ZICHT : (v - 1.0 + ZICHT) / ZICHT, bol = std::sin(GD_PI * t);
	const double plooi = 1.0 + 0.13 * std::sin(31.0 * u + 1.7 * kant) + 0.08 * std::sin(67.0 * u + 5.0 * t);
	const double buik = BUIK * plooi * (1.0 - 0.55 * snoer(BAND_GROOT, u, 2.6)) * (1.0 - 0.35 * u);
	return voet.lerp(kop, t) + Vector3(0.0, -0.9 * buik * bol * (1.0 - t), kant * buik * std::pow(maxf(bol, 0.0), 0.7));      // het hangt een beetje over de giek
}

Vector3 bovenkant(const Vector3& voet, const Vector3& gaffel, double langs) {
	if (langs <= 1.0) return gaffel;
	return Vector3(voet.x, lerpf(maxf(gaffel.y, voet.y + 0.07), voet.y + 0.07, minf((langs - 1.0) / 0.2, 1.0)), voet.z);
}

Vector3 fok(const Vector3& hart, double u, double v) {
	const double hoek = GD_TAU * v;
	return hart + Vector3(0.03 * std::cos(hoek), 0.03 * std::sin(hoek), 0.40 * (0.5 - u));
}

}  // namespace opdoek

/// De bandjes om het opgedoekte grootzeil. Altijd evenveel lijnen: Unreal maakt ze een keer aan.
void VletSpel::Binnen::maak_banden(Beeld& uit) const {
	const bool vast = opdoek::dicht(vlet.main_hoist) > 0.95 && !zoals_godot;
	const std::vector<Punt>& g = uit.zeil[0].punten;
	const size_t top = static_cast<size_t>(nv * (nu + 1));
	const auto lijn = [&](const Vector3& a, const Vector3& b, double r, bool er) {
		maak_lijn(uit.lijnen, a, b, r);
		uit.lijnen.back().zichtbaar &= er;
	};
	for (const double band : opdoek::BAND_GROOT) {      // om giek, doek en gaffel samen
		const size_t i = static_cast<size_t>(std::lround(band * nu));
		const SailCloth& doek = vlet.main_cloth;
		const bool gaffel = band * doek.pos[0].distance_to(doek.pos[doek.nu]) <= doek.gaff_len;      // achter de gaffel ligt alleen doek op de giek
		const Vector3 voet = vec(g[i]) - Vector3(0.0, doek.losse_broek ? 0.09 : 0.06, 0.0), kop = vec(g[top + i]) + Vector3(0.0, gaffel ? 0.055 : 0.012, 0.0);
		const Vector3 midden = voet.lerp(kop, 0.5);
		const double hoog = 0.5 * (kop.y - voet.y);
		const auto rond = [&](int k) { return midden + Vector3(0.0, hoog * std::cos(GD_TAU * k / opdoek::HOEKEN), 0.052 * std::sin(GD_TAU * k / opdoek::HOEKEN)); };
		for (int k = 0; k < opdoek::HOEKEN; k++) lijn(rond(k), rond(k + 1), 0.005, vast);
	}
}

}  // namespace vletspel
