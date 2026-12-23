#include "intern.h"

namespace vlet {

Bemanning standaard_bemanning() {
	return {{75.0, -1.90, 0.0, -0.40}, {75.0, -0.60, 0.0, -0.40}, {75.0, 0.40, 0.0, -0.40}};  // de eerste is de roerganger
}

Massa mass_properties(const Bemanning& crew) {
	double m_crew = 0.0, ixx = 650.0, izz = 3100.0;
	for (const auto& b : crew) {
		m_crew += b.mass;
		ixx += b.mass * (b.y * b.y + b.z * b.z);
		izz += b.mass * (b.x * b.x + b.y * b.y);
	}
	const double m = c::MASS_HULL_RIGGED + m_crew;
	return {m, 0.08 * m, 0.85 * m, ixx, 0.25 * ixx, izz, 0.50 * izz};
}

}  // namespace vlet
