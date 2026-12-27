// Sterren en de pijl naar het doel tekenen.
#include "scherm_delen.h"

#include <cmath>

#include "../bron/gd.h"

namespace vletspel {

using namespace zeil;
using namespace kleur;

void sterren_rij(Doek& doek, double x, double y, double r, int aantal, double t) {
	const bool groei = t >= 0.0;
	for (int i = 0; i < 3; i++) {
		const double f = i >= aantal ? 0.0 : groei ? clampf((t - 0.25 - i * 0.35) * 4.0, 0.0, 1.0) : 1.0;
		const double maat = r * (groei && f > 0.0 ? 1.0 + 0.35 * std::sin(GD_PI * f) : 1.0), mx = x + i * r * 2.3;
		std::vector<float> p{static_cast<float>(mx), static_cast<float>(y)};
		for (int k = 0; k <= 10; k++) rond(p, mx, y, maat * (k % 2 == 0 ? 1.0 : 0.45), k * 36.0);
		doek.vlak(p, f > 0.0 ? GEEL : LEEG);
	}
}

void doel_pijl(Doek& doek, double x, double y, double graden, double meters) {
	doek.vlak(boog(x, y, 40.0, 0.0, 360.0, 32), KNOP);
	std::vector<float> p;
	for (const auto& [h, r] : {std::pair{0.0, 32.0}, {130.0, 28.0}, {180.0, 8.0}, {230.0, 28.0}}) rond(p, x, y, r, graden + h);
	doek.vlak(p, GEEL);
	doek.tekst(x, y + 40.0, std::to_string(std::lround(meters)) + " m", WIT, 22, 0);
}

}  // namespace vletspel
