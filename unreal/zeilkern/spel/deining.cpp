// Elke afgemeerde vlet is een gedempte veer die het water volgt; daarom rolt hij nog even door als de golven voorbij zijn.
#include "deining.h"

#include <cmath>

namespace vletspel {

using namespace zeil;

namespace {
constexpr double LENGTE = 5.7, BREED = 2.0;                 // m, een lelievlet
constexpr double ZICHT = 160.0, ELKE = 0.1;                 // m van de camera, en s tussen twee keer kijken naar de hekgolf
constexpr double ROL_MAX = 0.24, STAMP_MAX = 0.12, RUST = 0.0015;      // rad, en wat kleiner is noemen we stil
double grootste(const Vector3& v) { return maxf(absf(v.x), maxf(absf(v.y), absf(v.z))); }
}  // namespace

bool Deining::Ligger::stil() const { return maxf(grootste(h), grootste(hv) * 0.3) < RUST && grootste(naar) < 0.0004; }

Basis Deining::kantel(const Ligger& l) {
	return Basis(Vector3(0.0, 0.0, 1.0), STAMP_MAX * std::tanh(l.h.z / STAMP_MAX)) * Basis(Vector3(1.0, 0.0, 0.0), ROL_MAX * std::tanh(l.h.y / ROL_MAX));
}

void Deining::verder(const Hoogte& water, const Hoogte& hek, const Vector2& oog, double dt) {
	wacht -= dt;
	const bool kijk = wacht <= 0.0;
	if (kijk) wacht = ELKE;
	// eigen slingertijd en demping: hoogte, rol, stamp
	const double w[3] = {GD_TAU / (1.1 + 0.05 * LENGTE), GD_TAU / (1.1 + 0.45 * BREED), GD_TAU / (1.0 + 0.06 * LENGTE)}, demp[3] = {0.35, 0.09, 0.30};
	for (Ligger& l : lijst) {
		if (l.p.distance_to(oog) > ZICHT) continue;
		l.y = water(l.p.x, l.p.y);
		if (kijk) {
			const Vector2 voor(std::cos(l.yaw), -std::sin(l.yaw)), rechts(-voor.y, voor.x);
			const double a = LENGTE * 0.34, c = BREED * 0.42;
			const auto op = [&](const Vector2& d) { return hek(l.p.x + d.x, l.p.y + d.y); };
			const double boeg = op(voor * a), achter = op(voor * -a), sb = op(rechts * c), bb = op(rechts * -c);
			l.naar = Vector3((boeg + achter + sb + bb) * 0.25, (bb - sb) / (2.0 * c), (boeg - achter) / (2.0 * a));
		}
		if (l.stil()) {
			l.h = l.hv = Vector3();
			continue;
		}
		for (double over = minf(dt, 0.25); over > 1e-5; over -= 1.0 / 60.0) {
			const double s = minf(over, 1.0 / 60.0);
			double h[3] = {l.h.x, l.h.y, l.h.z}, v[3] = {l.hv.x, l.hv.y, l.hv.z};
			const double doel[3] = {l.naar.x, l.naar.y, l.naar.z};
			for (int k = 0; k < 3; k++) {
				v[k] += (w[k] * w[k] * (doel[k] - h[k]) - 2.0 * demp[k] * w[k] * v[k]) * s;
				h[k] += v[k] * s;
			}
			l.h = Vector3(h[0], h[1], h[2]);
			l.hv = Vector3(v[0], v[1], v[2]);
		}
	}
}

}  // namespace vletspel
