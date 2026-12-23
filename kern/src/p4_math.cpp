#include "intern.h"

namespace vlet {

double normalize_angle(double a) { return std::atan2(std::sin(a), std::cos(a)); }

double interp(const Punt* t, int n, double x) {
	if (x <= t[0].x) return t[0].y;
	if (x >= t[n - 1].x) return t[n - 1].y;
	int i = 0;
	while (x > t[i + 1].x) ++i;
	return t[i].y + (t[i + 1].y - t[i].y) * (x - t[i].x) / (t[i + 1].x - t[i].x);
}

double smoothstep_rev(double edge0, double edge1, double x) {
	const double t = klem((x - edge0) / (edge1 - edge0), 0.0, 1.0);
	return t * t * (3.0 - 2.0 * t);
}

Vec2 world_to_level(double vx, double vy, double psi) {
	const double co = std::cos(psi), si = std::sin(psi);
	return {vx * co + vy * si, -vx * si + vy * co};
}

Vec3 body_to_level(const Vec3& b, double phi) {
	const double co = std::cos(phi), si = std::sin(phi);
	return {b.x, b.y * co - b.z * si, b.y * si + b.z * co};
}

Vec3 level_to_body(const Vec3& l, double phi) {
	const double co = std::cos(phi), si = std::sin(phi);
	return {l.x, l.y * co + l.z * si, -l.y * si + l.z * co};
}

}  // namespace vlet
