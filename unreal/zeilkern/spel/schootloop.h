// Hoe snel de grootschoot loopt als je hem viert of aantrekt.
#pragma once
#include "../bron/sail_cloth.h"

namespace vletspel {

using namespace zeil;

/// Hoe snel de grootschoot loopt (scripts/.../SchootLoop): fijn als hij bijna strak is, vlot vlak na een gijp.
struct SchootLoop {
	double kant = 0.0, over = 0.0;
	double factor(double giek, double twa, double dt) {
		over = maxf(0.0, over - dt);
		const double nu = absf(giek) > deg_to_rad(2.5) ? signf(giek) : 0.0;
		if (nu != 0.0 && nu != kant) {
			if (kant != 0.0 && absf(rad_to_deg(wrapf(twa, -GD_PI, GD_PI))) > 90.0) over = 6.0;
			kant = nu;
		}
		return over > 0.0 ? 3.0 : 1.0;
	}
	static double trek(double s, double deel) {
		const double strak = SailCloth::STRAK;
		const bool fijn = s < strak || (deel < 0.0 && is_equal_approx(s, strak));
		if (!fijn && s + deel < strak) deel += (strak - s - deel) * 0.5;
		else if (fijn) deel *= 0.5;
		return clampf(s + deel, 0.0, 1.0);
	}
};

}  // namespace vletspel
