#include "intern.h"

namespace vlet {
namespace {

constexpr double K_GYBE = 9.0, K_GYBE_ROLL = 1.0, K_GYBE_YAW = 0.5;
constexpr double GYBE_OMEGA = 1.2;  // rad/s: slaat de giek harder tegen de schoot, dan is het een klapgijp

double jib_hoek(const ZeilStand& ss, FokStand mode) {
	switch (mode) {
		case FokStand::BakBakboord: return -rad(35.0);
		case FokStand::BakStuurboord: return rad(35.0);
		case FokStand::BoomBakboord: return -rad(75.0);
		case FokStand::BoomStuurboord: return rad(75.0);
		default: return ss.delta_jib;
	}
}

// Hoger waait het harder. De factor is 1 op 10 m.
Vec3 wind_op(const Vec3& pivot_b, double phi, const Vec3& wind_0) {
	const double f = std::pow(std::max(0.5, -body_to_level(pivot_b, phi).z) / 10.0, 0.14);
	return {wind_0.x * f, wind_0.y * f, 0.0};
}

VlakKracht zeil(const Vec3& pivot, double delta, double chord, double area, Soort soort, double shift, double scale,
	const Beweging& st, const Vec3& wind) {
	Vlak el{pivot, delta, 0.25 * chord, area, c::RHO_AIR, soort};
	el.chord = chord;
	el.flow_shift = shift;
	el.flow_scale = scale;
	return vlak_kracht(el, st, wind);
}

}  // namespace

ZeilKracht zeil_kracht(const Beweging& st, const ZeilStand& ss, FokStand mode, const Vec3& wind_0) {
	const double d_main = ss.delta_main, d_jib = jib_hoek(ss, mode);
	const double giek = d_main < 0.0 ? -1.0 : 1.0;
	const double twist = rad(6.0 + 14.0 * (std::fabs(d_main) / MAIN_MAX));
	const Vec3 low_p{c::MAIN_X_TACK, 0.0, c::MAIN_LOW_ZB}, high_p{c::MAIN_X_TACK, 0.0, c::MAIN_HIGH_ZB}, jib_p{c::JIB_X_TACK, 0.0, c::JIB_ZB};
	const double jib_area = mode == FokStand::Weg ? 0.0 : c::AREA_JIB;
	const Vec3 w_low = wind_op(low_p, st.phi, wind_0), w_high = wind_op(high_p, st.phi, wind_0), w_jib = wind_op(jib_p, st.phi, wind_0);

	// ronde 1: elk zeil alsof het andere er niet is
	ZeilKracht uit;
	uit.main_low1 = zeil(low_p, d_main, c::MAIN_LOW_CHORD, c::MAIN_LOW_AREA, Soort::Main, 0.0, 1.0, st, w_low);
	const VlakKracht jib1 = zeil(jib_p, d_jib, c::JIB_CHORD, jib_area, Soort::Jib, 0.0, 1.0, st, w_jib);
	uit.gamma_aw = std::atan2(-uit.main_low1.w_raw_b.y, -uit.main_low1.w_raw_b.x);
	const double abs_g = std::fabs(uit.gamma_aw);

	// binnen de wind varen
	const double by_lee = kPi - abs_g;
	uit.is_by_the_lee = std::fabs(d_main) > rad(15.0) && uit.gamma_aw * giek > 0.0 && by_lee < rad(50.0) && by_lee > rad(8.0);
	const double gybe_thr = rad(12.0 + 6.0 * (1.0 - std::fabs(d_main) / MAIN_MAX));

	// grootzeil en fok beinvloeden elkaar als ze aan dezelfde kant staan
	const bool zelfde_kant = d_main * d_jib > 0.0;
	const bool samen = mode != FokStand::Weg && zelfde_kant;
	double header = 0.0, upwash = 0.0, dumping = 1.0, blanket = 1.0;
	if (zelfde_kant && abs_g > rad(125.0)) blanket = 1.0 - 0.62 * smoothstep_rev(rad(125.0), rad(165.0), abs_g);
	if (samen) {
		const double slot = smoothstep_rev(rad(115.0), rad(85.0), abs_g);
		const double schoot = klem((std::fabs(d_main) - std::fabs(d_jib) + rad(15.0)) / rad(20.0), 0.5, 1.5);
		const double cl_main = std::fabs(uit.main_low1.CL);
		const bool overtrokken = std::fabs(uit.main_low1.alpha) > rad(20.0);
		header = rad(klem(4.5 * std::fabs(jib1.CL) * c::OVERLAP_FACTOR * slot * schoot, 0.0, 8.0));
		upwash = rad(klem(3.5 * cl_main * c::OVERLAP_FACTOR * slot, 0.0, 6.0));
		dumping = 1.0 + 0.16 * (cl_main / 1.25) * c::OVERLAP_FACTOR * slot * (overtrokken ? 0.35 : 1.0);
	}

	// ronde 2: met die invloed
	uit.main_low = samen ? zeil(low_p, d_main, c::MAIN_LOW_CHORD, c::MAIN_LOW_AREA, Soort::Main, giek * header, 1.0, st, w_low) : uit.main_low1;
	uit.main_high = zeil(high_p, d_main + giek * twist, c::MAIN_HIGH_CHORD, c::MAIN_HIGH_AREA, Soort::Main, samen ? giek * 0.5 * header : 0.0, 1.0, st, w_high);
	const double jib_scale = dumping * blanket;
	uit.jib = samen || jib_scale != 1.0 ? zeil(jib_p, d_jib, c::JIB_CHORD, jib_area, Soort::Jib, samen ? -giek * upwash : 0.0, jib_scale, st, w_jib) : jib1;

	// draaimoment op giek en fok
	const double om = ss.omega_main, oj = ss.omega_jib;
	uit.tau_main = uit.main_low.hinge_torque + uit.main_high.hinge_torque
		+ c::M_BOOM_GAFF * c::G * c::L_BOOM_CG * std::sin(st.phi) * std::cos(d_main) - 18.0 * om - 12.0 * om * std::fabs(om);
	if (uit.is_by_the_lee && by_lee > gybe_thr)
		uit.tau_main -= giek * K_GYBE * uit.main_high.q * c::MAIN_HIGH_CHORD * std::min(1.0, (by_lee - gybe_thr) / rad(10.0));
	uit.tau_jib = mode == FokStand::Auto ? uit.jib.hinge_torque - 1.5 * oj - oj * std::fabs(oj) : 0.0;
	uit.delta_jib = d_jib;
	return uit;
}

Klapgijp gybe_impact(double omega, double kant, double j_x, double j_z) {
	if (std::fabs(omega) <= GYBE_OMEGA) return {};
	const double j = c::I_BOOM * std::fabs(omega);
	return {true, kant * K_GYBE_ROLL * j / j_x, -kant * K_GYBE_YAW * j / j_z};
}

}  // namespace vlet
