#include "intern.h"

namespace vlet {
namespace {
// |helling| in graden -> oprichtende arm in m
constexpr Punt GZ[] = {{0, 0.000}, {5, 0.075}, {10, 0.155}, {20, 0.295}, {30, 0.365}, {38, 0.340}, {45, 0.250}, {55, 0.090}, {65, -0.080}};
}  // namespace

double roll_moment(double phi, double p, const Bemanning& crew) {
	double k = -c::MASS_HULL_RIGGED * c::G * teken(phi) * interp(GZ, graden(std::fabs(phi)));
	for (const auto& b : crew) k += body_to_level({b.x, b.y, b.z}, phi).y * b.mass * c::G;
	return k - 220.0 * p - 180.0 * p * std::fabs(p);
}

bool is_flooding(double phi, double crew_mass) {
	const double diepgang = c::DRAFT_BOARD_UP + crew_mass / (c::RHO_WATER * c::A_WP);
	return c::DEPTH_HULL - diepgang - (c::BEAM / 2.0) * std::sin(std::fabs(phi)) <= 0.0;
}

}  // namespace vlet
