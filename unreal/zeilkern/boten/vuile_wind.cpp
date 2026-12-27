// De drie gebieden rond een boot waar de wind anders is (scripts/physics4/p4_fleet_wind.gd).
#include "vuile_wind.h"

namespace boten {

static constexpr double L = 5.6;      // m, een bootlengte
static const struct { double van, tot, dichtbij, ver, uit, sterk[2], draai[2]; } GEBIEDEN[] = {
		{0.0, 90.0, 0.2, 1.2, 0.3, {1.25, 1.09}, {8.0, 2.4}},             // lijboeg
		{-35.0, 0.0, 0.0, 2.0, 0.5, {0.99, 1.05}, {6.4, 4.9}},           // voor de boeg
		{90.0, 200.0, 0.5, 3.5, 0.5, {0.72, 0.97}, {-12.2, -6.4}}};      // vuile wind

Vector2 vuile_wind(double wx, double wy, double x, double y, double psi, const std::vector<Buur>& buren) {
	double sterk = 1.0, draai = 0.0;
	const Vector2 w(wx, wy);
	const double van = std::atan2(-getal(w.y), -getal(w.x));
	for (const Buur& b : buren) {
		const double dx = x + b.z, dy = y - b.x, ver = std::sqrt(dx * dx + dy * dy), ps = GD_PI * 0.5 - b.yaw;
		if (ver > 4.2 * L || ver < 1e-3) continue;
		const double voor = (dx * std::cos(ps) + dy * std::sin(ps)) / L, opzij = (-dx * std::sin(ps) + dy * std::cos(ps)) * (hoek(van - ps) >= 0.0 ? -1.0 : 1.0) / L;
		const double d = std::sqrt(voor * voor + opzij * opzij);
		double th = rad_to_deg(std::atan2(opzij, voor));
		if (th < -160.0) th += 360.0;
		double som = 0.0, s = 0.0, h = 0.0;
		for (const auto& g : GEBIEDEN) {
			const double deel = glijdend(g.van - 10.0, g.van + 10.0, th) * glijdend(g.tot + 10.0, g.tot - 10.0, th) * glijdend(g.ver + g.uit, g.ver, d);
			if (deel <= 1e-4) continue;
			const double t = clampf((d - g.dichtbij) / (g.ver - g.dichtbij), 0.0, 1.0);
			s += deel * (g.sterk[0] + (g.sterk[1] - g.sterk[0]) * t - 1.0);
			h += deel * (g.draai[0] + (g.draai[1] - g.draai[0]) * t);
			som += deel;
		}
		sterk *= 1.0 + s / maxf(1.0, som);
		draai += deg_to_rad(h / maxf(1.0, som));
	}
	sterk = clampf(sterk, 0.5, 1.4);
	draai = clampf(draai, deg_to_rad(-15.0), deg_to_rad(15.0));
	if (sterk == 1.0 && draai == 0.0) return w;
	const double th = (hoek(std::atan2(-wy, -wx) - psi) >= 0.0 ? 1.0 : -1.0) * draai, c = std::cos(th) * sterk, s = std::sin(th) * sterk;
	return Vector2(wx * c - wy * s, wx * s + wy * c);
}

}  // namespace boten
