#include "intern.h"

namespace vlet {

double hull_max_speed() { return 1.25 * std::sqrt(c::L_WL); }  // ongeveer 2,71 m/s

double longitudinal(double u, double phi, double roughness) {
	const double cf = 0.0075 + 0.0055 * klem(roughness, 0.0, 1.0);
	const double s_wet = 7.8 + 1.2 * std::sin(std::fabs(phi));
	const double sp = std::sin(phi);
	const double wrijving = 0.5 * c::RHO_WATER * cf * s_wet * u * std::fabs(u);
	const double golf = teken(u) * 260.0 * std::pow(std::min(std::fabs(u) / hull_max_speed(), 2.0), 4.5);
	// teken(u) * u * |u|, zoals in het voorbeeld: deze term remt dus alleen vooruit. Bij achteruit varen klopt het teken
	// daar niet. Eerst in het vletspel herstellen, dan hier.
	const double helling = teken(u) * 0.5 * c::RHO_WATER * 0.025 * s_wet * sp * sp * u * std::fabs(u);
	return -(wrijving + golf + helling);
}

RompKracht romp_kracht(const Beweging& st, const Stuurstand& stand) {
	RompKracht uit;
	uit.Fx_hull = longitudinal(st.u, st.phi, stand.roughness);
	const double y = 0.22 * std::sin(st.phi);
	for (int i = 0; i < 7; ++i) {  // zeven stukken romp; de achterste twee zijn de scheg
		const Vlak stuk{{-2.35 + 0.67 * (i + 0.5), y, 0.18}, 0.0, 0.0, i < 2 ? 0.28 : 0.22, c::RHO_WATER, Soort::Hull};
		uit.strips[static_cast<size_t>(i)] = vlak_kracht(stuk, st, {});
	}
	const double d_sub = (c::DRAFT_BOARD_DOWN - c::DRAFT_BOARD_UP) * klem(stand.board_depth, 0.0, 1.0);
	const double d_eff = d_sub * std::max(0.25, std::cos(st.phi));
	const double a_cb = d_sub * c::BOARD_CHORD;
	Vlak zwaard{{c::CB_X, 0.0, c::CB_Z_TOP + 0.5 * d_sub}, 0.0, 0.0, a_cb, c::RHO_WATER, Soort::Board};
	zwaard.ar = std::max(0.15, d_eff * d_eff / std::max(1e-4, a_cb));
	uit.centerboard = vlak_kracht(zwaard, st, {});
	Vlak roer{{c::RUDDER_X, 0.0, c::RUDDER_Z}, klem(-stand.tiller, -rad(35.0), rad(35.0)), 0.0, c::RUDDER_AREA, c::RHO_WATER, Soort::Rudder};
	roer.ar = c::RUDDER_AR;
	const Vec3 zog{0.88 * st.u, 0.80 * (st.v + st.r * c::RUDDER_X) - st.p * c::RUDDER_Z, 0.0};  // het roer hangt in het zog
	uit.rudder = vlak_kracht(roer, st, {}, &zog);
	return uit;
}

}  // namespace vlet
