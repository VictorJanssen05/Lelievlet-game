#include "intern.h"

namespace vlet {
namespace {

// Tabellen over |invalshoek| in graden, van 0 tot 180: ook achteruit varen en een bakke fok kloppen dan.
constexpr Punt MAIN_CL[] = {{0, 0.00}, {5, 0.35}, {10, 0.95}, {14, 1.22}, {18, 1.28}, {24, 1.04}, {30, 0.86}, {45, 0.85}, {60, 0.62}, {90, 0.00}, {120, -0.55}, {135, -0.70}, {160, -0.35}, {180, 0.00}};
constexpr Punt MAIN_CD[] = {{0, 0.06}, {5, 0.05}, {10, 0.08}, {14, 0.12}, {18, 0.21}, {24, 0.39}, {30, 0.56}, {45, 0.88}, {60, 1.08}, {90, 1.25}, {120, 1.05}, {135, 0.90}, {160, 0.38}, {180, 0.08}};
constexpr Punt JIB_CL[] = {{0, 0.00}, {5, 0.45}, {10, 1.10}, {14, 1.32}, {18, 1.40}, {24, 1.15}, {30, 0.92}, {45, 0.80}, {60, 0.58}, {90, 0.00}, {120, -0.50}, {135, -0.65}, {160, -0.30}, {180, 0.00}};
constexpr Punt JIB_CD[] = {{0, 0.05}, {5, 0.05}, {10, 0.07}, {14, 0.11}, {18, 0.18}, {24, 0.35}, {30, 0.52}, {45, 0.85}, {60, 1.02}, {90, 1.20}, {120, 0.98}, {135, 0.85}, {160, 0.35}, {180, 0.07}};
constexpr Punt SAIL_XCP[] = {{0, 0.25}, {5, 0.27}, {10, 0.29}, {14, 0.31}, {18, 0.33}, {24, 0.39}, {30, 0.43}, {45, 0.47}, {60, 0.49}, {90, 0.50}, {120, 0.51}, {135, 0.53}, {160, 0.65}, {180, 0.75}};
constexpr Punt BOARD_CL[] = {{0, 0.00}, {4, 0.24}, {8, 0.48}, {12, 0.72}, {15, 0.82}, {18, 0.74}, {25, 0.58}, {35, 0.50}, {45, 0.46}, {60, 0.35}, {90, 0.00}, {120, -0.35}, {135, -0.46}, {155, -0.58}, {165, -0.82}, {172, -0.48}, {180, 0.00}};
constexpr Punt BOARD_CD[] = {{0, 0.02}, {4, 0.03}, {8, 0.06}, {12, 0.11}, {15, 0.17}, {18, 0.26}, {25, 0.48}, {35, 0.76}, {45, 0.96}, {60, 1.14}, {90, 1.25}, {120, 1.14}, {135, 0.96}, {155, 0.48}, {165, 0.17}, {172, 0.06}, {180, 0.03}};
constexpr Punt RUDDER_CL[] = {{0, 0.00}, {4, 0.30}, {8, 0.58}, {12, 0.80}, {15, 0.90}, {18, 0.92}, {25, 0.72}, {35, 0.60}, {45, 0.52}, {60, 0.40}, {90, 0.00}, {120, -0.40}, {135, -0.52}, {155, -0.72}, {165, -0.90}, {172, -0.58}, {180, 0.00}};
constexpr Punt RUDDER_CD[] = {{0, 0.02}, {4, 0.03}, {8, 0.05}, {12, 0.09}, {15, 0.14}, {18, 0.20}, {25, 0.42}, {35, 0.72}, {45, 0.94}, {60, 1.12}, {90, 1.25}, {120, 1.12}, {135, 0.94}, {155, 0.42}, {165, 0.14}, {172, 0.05}, {180, 0.03}};
constexpr Punt HULL_CL[] = {{0, 0.0}, {18, 0.30}, {90, 0.0}, {162, -0.30}, {180, 0.0}};

struct Coef {
	double cl, cd, xcp;  // xcp < 0: het aangrijpingspunt schuift niet
};

Coef coeffs(Soort soort, double a, double ar) {
	const double d = graden(a);
	switch (soort) {
		case Soort::Main: return {interp(MAIN_CL, d), interp(MAIN_CD, d), interp(SAIL_XCP, d)};
		case Soort::Jib: return {interp(JIB_CL, d), interp(JIB_CD, d), interp(SAIL_XCP, d)};
		case Soort::Board: {
			const double cl = interp(BOARD_CL, d);
			return {cl, interp(BOARD_CD, d) + cl * cl / (kPi * 0.65 * ar), -1.0};
		}
		case Soort::Rudder: {
			const double cl = interp(RUDDER_CL, d);
			return {cl, interp(RUDDER_CD, d) + cl * cl / (kPi * 0.65 * ar), -1.0};
		}
		case Soort::Hull: break;
	}
	const double s = std::sin(a);
	return {interp(HULL_CL, d), 1.15 * s * s, -1.0};
}

}  // namespace

VlakKracht vlak_kracht(const Vlak& el, const Beweging& st, const Vec3& medium_0, const Vec3* pt_vel) {
	// 1. aangrijpingspunt; delta = 0 wijst recht naar achteren, + naar stuurboord
	const double cx = -std::cos(el.delta), cy = std::sin(el.delta);
	VlakKracht uit;
	uit.r_0 = body_to_level({el.pivot_b.x + el.cp_dist * cx, el.pivot_b.y + el.cp_dist * cy, el.pivot_b.z}, st.phi);
	// 2. snelheid van dat punt
	const Vec3 v_pt = pt_vel ? *pt_vel
		: Vec3{st.u - st.r * uit.r_0.y, st.v + st.r * uit.r_0.x - st.p * uit.r_0.z, st.p * uit.r_0.y};
	// 3. stroming langs het vlak, met de verdraaiing door het andere zeil
	uit.w_raw_b = level_to_body({medium_0.x - v_pt.x, medium_0.y - v_pt.y, medium_0.z - v_pt.z}, st.phi);
	const double co = std::cos(el.flow_shift), si = std::sin(el.flow_shift);
	const double wx = (uit.w_raw_b.x * co - uit.w_raw_b.y * si) * el.flow_scale;
	const double wy = (uit.w_raw_b.x * si + uit.w_raw_b.y * co) * el.flow_scale;
	const double w2 = wx * wx + wy * wy;
	if (w2 < 1e-8 || el.area <= 0.0) return uit;
	const double w = std::sqrt(w2), hx = wx / w, hy = wy / w;
	// 4. invalshoek
	uit.alpha = std::atan2(cx * hy - cy * hx, cx * hx + cy * hy);
	const Coef k = coeffs(el.soort, std::fabs(uit.alpha), el.ar);
	uit.CL = uit.alpha >= 0.0 ? k.cl : -k.cl;
	const double cd = std::max(0.0, k.cd);
	double cp = el.cp_dist;
	if (k.xcp >= 0.0 && el.chord > 0.0) {
		cp = k.xcp * el.chord;
		uit.r_0 = body_to_level({el.pivot_b.x + cp * cx, el.pivot_b.y + cp * cy, el.pivot_b.z}, st.phi);
	}
	// 5. kracht en momenten
	uit.q = 0.5 * el.rho * w2;
	const double qa = uit.q * el.area;
	const double fx = qa * (cd * hx - uit.CL * hy), fy = qa * (cd * hy + uit.CL * hx);
	uit.F_0 = body_to_level({fx, fy, 0.0}, st.phi);
	uit.K = uit.r_0.y * uit.F_0.z - uit.r_0.z * uit.F_0.y;
	uit.N = uit.r_0.x * uit.F_0.y - uit.r_0.y * uit.F_0.x;
	uit.hinge_torque = cp * (fx * std::sin(el.delta) + fy * std::cos(el.delta));
	return uit;
}

}  // namespace vlet
