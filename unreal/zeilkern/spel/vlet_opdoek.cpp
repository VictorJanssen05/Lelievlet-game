// Gestreken zeilen: hoe het doek dan ligt en de zeilbandjes eromheen (opdoek.h).
#include "opdoek.h"
#include "vlet_binnen.h"

namespace vletspel {

namespace opdoek {

constexpr double BAND_GROOT[3] = {0.14, 0.50, 0.86}, BAND_FOK[3] = {0.24, 0.55, 0.84};      // deel van de lengte
constexpr double BUIK = 0.075;       // m: zo ver bolt het gevouwen grootzeil opzij
constexpr double ZICHT = 0.156;      // zoveel van het doek ligt aan elke kant buiten; de rest, met het nummer, zit binnenin
constexpr double ROL = 0.055;        // m: straal van de opgerolde fok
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

Vector3 fok_eind(const Vector3& hals, double onderlijk, double mast_x) {
	return Vector3(maxf(mast_x + 0.09, hals.x - 0.97 * onderlijk), hals.y - 0.05, 0.0);
}

/// Het hart van de rol en zijn straal, zonder plooien.
static Vector3 hart(const Vector3& hals, const Vector3& eind, double u) { return hals.lerp(eind, u) - Vector3(0.0, 0.16 * u * (1.0 - u), 0.0); }
static double straal(double u, double lang) {      // naar de schoothoek toe steeds minder doek
	return ROL * (1.0 - 0.35 * u - 0.45 * std::pow(u, 12.0)) * (1.0 - 0.28 * snoer(BAND_FOK, u, lang));
}

Vector3 fok(const Vector3& hals, const Vector3& eind, double u, double v) {
	const double hoek = 3.4 * GD_PI * v + 0.5 * std::sin(5.0 * u);
	const double plooi = 1.0 + 0.07 * std::sin(27.0 * u + 2.0 * hoek) + 0.05 * std::sin(53.0 * u - hoek);
	const double r = straal(u, hals.x - eind.x) * plooi * (1.0 - 0.45 * v);
	const double stapel = 0.95 * std::pow(maxf(0.0, 1.0 - u / 0.45), 1.6);      // aan de stag ligt het voorlijk in lussen op elkaar, tussen de leuvers
	return hart(hals, eind, u) + Vector3(0.0, r * (1.0 + stapel) * (1.0 - std::cos(hoek)), r * std::sin(hoek));
}

}  // namespace opdoek

/// De bandjes om de opgedoekte zeilen, en het lijntje van de fok naar de mast. Altijd evenveel lijnen: Unreal maakt ze een keer aan.
void VletSpel::Binnen::maak_banden(Beeld& uit) const {
	const bool vast[2] = {opdoek::dicht(vlet.main_hoist) > 0.95 && !zoals_godot, opdoek::dicht(vlet.jib_hoist) > 0.95 && !zoals_godot};
	const std::vector<Punt>&g = uit.zeil[0].punten, &f = uit.zeil[1].punten;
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
		for (int k = 0; k < opdoek::HOEKEN; k++) lijn(rond(k), rond(k + 1), 0.005, vast[0]);
	}
	const Vector3 hals = vec(f[0]), eind = opdoek::fok_eind(hals, vlet.jib_cloth.pos[0].distance_to(vlet.jib_cloth.pos[vlet.jib_cloth.nu]), vlet.mast_x_local);
	const Vector3 langs = (eind - hals).normalized() * 0.012;
	for (const double band : opdoek::BAND_FOK) {
		const double r = opdoek::straal(band, hals.x - eind.x);
		const Vector3 m = opdoek::hart(hals, eind, band) + Vector3(0.0, r, 0.0);
		lijn(m - langs, m + langs, r * 1.08, vast[1]);
	}
	lijn(vec(f[static_cast<size_t>(nu)]), Vector3(vlet.mast_x_local, eind.y + 0.03, 0.0), 0.005, vast[1] && plat <= 0.0);
}

}  // namespace vletspel
