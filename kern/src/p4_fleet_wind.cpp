#include "intern.h"

namespace vlet {
namespace {

constexpr double L = 5.6, BEREIK = 4.2 * L, RAND = rad(10.0);
struct Zone {
	double th0, th1, d0, d1, fade, s0, s1, sh0, sh1;
};
constexpr Zone ZONES[] = {
	{rad(0.0), rad(90.0), 0.2, 1.2, 0.3, 1.25, 1.09, 8.0, 2.4},       // lijboeg: harder en ruimer
	{rad(-35.0), rad(0.0), 0.0, 2.0, 0.5, 0.99, 1.05, 6.4, 4.9},      // voor de boeg
	{rad(90.0), rad(200.0), 0.5, 3.5, 0.5, 0.72, 0.97, -12.2, -6.4},  // vuile wind: zwakker en schraler
};

}  // namespace

VuileWind vuile_wind(double wind_x, double wind_y, double X, double Y, double psi, const std::vector<Buurboot>& anderen) {
	VuileWind uit{wind_x, wind_y};
	double scale = 1.0, shift = 0.0;
	const double wind_from = std::atan2(-wind_y, -wind_x);
	for (const auto& o : anderen) {
		const double dx = X - o.X, dy = Y - o.Y, dist = std::sqrt(dx * dx + dy * dy);
		if (dist > BEREIK || dist < 1e-3) continue;
		const Vec2 rel = world_to_level(dx, dy, o.psi);
		const double lij = normalize_angle(wind_from - o.psi) >= 0.0 ? -1.0 : 1.0;
		const double a = rel.x / L, b = rel.y * lij / L, d = std::sqrt(a * a + b * b);
		double th = std::atan2(b, a);
		if (th < rad(-160.0)) th += 2.0 * kPi;
		double w_som = 0.0, s_som = 0.0, sh_som = 0.0;
		for (const Zone& z : ZONES) {
			const double w = smoothstep_rev(z.th0 - RAND, z.th0 + RAND, th) * smoothstep_rev(z.th1 + RAND, z.th1 - RAND, th) * smoothstep_rev(z.d1 + z.fade, z.d1, d);
			if (w <= 1e-4) continue;
			const double t = klem((d - z.d0) / (z.d1 - z.d0), 0.0, 1.0);
			s_som += w * (z.s0 + (z.s1 - z.s0) * t - 1.0);
			sh_som += w * (z.sh0 + (z.sh1 - z.sh0) * t);
			w_som += w;
		}
		const double n = std::max(1.0, w_som);
		scale *= 1.0 + s_som / n;
		shift += rad(sh_som / n);
	}
	uit.speed_scale = klem(scale, 0.5, 1.4);
	uit.angle_shift = klem(shift, rad(-15.0), rad(15.0));
	if (uit.speed_scale == 1.0 && uit.angle_shift == 0.0) return uit;
	const double gamma = normalize_angle(wind_from - psi);
	const double th = (gamma >= 0.0 ? 1.0 : -1.0) * uit.angle_shift;
	const double co = std::cos(th) * uit.speed_scale, si = std::sin(th) * uit.speed_scale;
	uit.x = wind_x * co - wind_y * si;
	uit.y = wind_x * si + wind_y * co;
	return uit;
}

}  // namespace vlet
