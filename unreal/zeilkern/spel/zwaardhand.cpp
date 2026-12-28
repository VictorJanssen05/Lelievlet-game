// De hand aan de hendel van het zwaard (zwaardhand.h).
#include "zwaardhand.h"

#include <algorithm>
#include <cmath>

#include "../bron/gd.h"

namespace vletspel {

namespace {
constexpr double ERHEEN = 0.75, NA = 0.35;      // s tot zijn hand er is, en hoe lang hij hem daarna nog vasthoudt
constexpr double GAAT = 0.02;                   // per s: langzamer telt als stil
constexpr double SCHUIFT = 0.34;                // m over de bank, hoogstens
constexpr double PLAT = 0.12;                   // is het zwaard zo ver neer, dan klapt de hendel om op de vloer en laat hij hem los
}

void Zwaardhand::volg(double dt, double stand, bool mag, const std::array<double, 3>& hendel) {
	const double weg = was < 0.0 ? 0.0 : std::fabs(stand - was);
	was = stand;
	dt_nu = dt;
	if (dt <= 0.0) return;
	nog = weg > GAAT * dt && weg < 0.2 ? NA : nog - dt;
	if (!mag || stand < PLAT) nog = 0.0;
	klaar = zeil::move_toward(klaar, nog > 0.0 ? 1.0 : 0.0, dt / ERHEEN);
	if (nog > 0.0) daar = hendel;      // laat hij los, dan komt zijn hand van waar de hendel toen was
}

std::vector<float> Zwaardhand::pak(Lijf& lijf, const std::vector<float>& zat, const std::array<const std::vector<float>*, 2>& dicht) {
	if (klaar <= 0.0) {
		reiker.los();
		return zat;
	}
	if (klaar < 0.1) met = lijf.heup_in(zat)[2] > 0.0 ? 1 : 0;      // hij zit met zijn gezicht naar het midden: de hendel is schuin voor hem
	return reiker.reik(dt_nu, lijf, zat, daar, met, zeil::smoothstep(0.0, 1.0, klaar), SCHUIFT, 0.0, dicht[static_cast<size_t>(met)]);
}

}  // namespace vletspel
