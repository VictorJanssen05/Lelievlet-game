// Onderdelen die alleen de kern zelf gebruikt. Buiten kern/ gebruik je vlet/vaarkern.h.
#pragma once

#include "vlet/vaarkern.h"

#include <algorithm>
#include <cmath>

namespace vlet {

// ---- p4_math
struct Vec2 {
	double x = 0.0, y = 0.0;
};
struct Punt {
	double x, y;
};
inline double klem(double w, double laag, double hoog) { return std::min(std::max(w, laag), hoog); }
inline double teken(double w) { return w > 0.0 ? 1.0 : (w < 0.0 ? -1.0 : 0.0); }
double normalize_angle(double a);
double interp(const Punt* tabel, int n, double x);  // recht tussen de punten, vlak daarbuiten
template <int N>
double interp(const Punt (&tabel)[N], double x) { return interp(tabel, N, x); }
double smoothstep_rev(double edge0, double edge1, double x);  // werkt ook met omgekeerde randen
Vec2 world_to_level(double vx, double vy, double psi);
Vec3 body_to_level(const Vec3& b, double phi);
Vec3 level_to_body(const Vec3& l, double phi);

// ---- p4_constants: maten van de lelievlet; "schatting" waar het vletspel dat ook zegt
namespace c {
constexpr double BEAM = 1.80, DEPTH_HULL = 0.92, MASS_HULL_RIGGED = 950.0;
constexpr double DRAFT_BOARD_UP = 0.30, DRAFT_BOARD_DOWN = 0.80, AREA_JIB = 4.00, BOARD_CHORD = 0.45;
constexpr double RHO_AIR = 1.225, RHO_WATER = 1000.0, G = 9.81, L_WL = 4.70, A_WP = 7.0;
constexpr double MAIN_X_TACK = 0.895;
constexpr double MAIN_LOW_AREA = 4.89, MAIN_LOW_ZB = -1.60, MAIN_LOW_CHORD = 2.80;
constexpr double MAIN_HIGH_AREA = 3.26, MAIN_HIGH_ZB = -3.35, MAIN_HIGH_CHORD = 2.60;
constexpr double JIB_X_TACK = 2.00, JIB_ZB = -1.65, JIB_CHORD = 1.15;
constexpr double CB_X = 0.39, CB_Z_TOP = 0.28;
constexpr double RUDDER_X = -2.65, RUDDER_Z = 0.33, RUDDER_AREA = 0.20, RUDDER_AR = 1.6;
constexpr double I_BOOM = 18.0, M_BOOM_GAFF = 22.0, L_BOOM_CG = 1.25, I_JIB_PIVOT = 3.5, OVERLAP_FACTOR = 0.45;
}  // namespace c
struct Massa {
	double m_total, m11, m22, I_xx, I_44, I_zz, I_66;
};
Massa mass_properties(const Bemanning& crew);

// ---- p4_foil: een zeil, zwaard, roer of stuk romp
struct Beweging {
	double u, v, p, r, phi;
};
enum class Soort { Main, Jib, Board, Rudder, Hull };
struct Vlak {
	Vec3 pivot_b;
	double delta, cp_dist, area, rho;
	Soort soort;
	double chord = 0.0, ar = 1.0, flow_shift = 0.0, flow_scale = 1.0;
};
struct VlakKracht {
	Vec3 F_0, r_0;
	double K = 0.0, N = 0.0, alpha = 0.0, CL = 0.0, q = 0.0, hinge_torque = 0.0;
	Vec3 w_raw_b;
};
VlakKracht vlak_kracht(const Vlak& el, const Beweging& st, const Vec3& medium_0, const Vec3* pt_vel = nullptr);

// ---- p4_hull
struct RompKracht {
	double Fx_hull;
	std::array<VlakKracht, 7> strips;
	VlakKracht centerboard, rudder;
};
double hull_max_speed();
double longitudinal(double u, double phi, double roughness);
RompKracht romp_kracht(const Beweging& st, const Stuurstand& stand);

// ---- p4_sails
constexpr double MAIN_MAX = 1.45;  // rad, giek helemaal uit
struct ZeilKracht {
	VlakKracht main_low, main_high, jib, main_low1;
	double delta_jib, gamma_aw, tau_main, tau_jib;
	bool is_by_the_lee;
};
ZeilKracht zeil_kracht(const Beweging& st, const ZeilStand& ss, FokStand mode, const Vec3& wind_0);
struct Klapgijp {
	bool gybe = false;
	double dp = 0.0, dr = 0.0;
};
Klapgijp gybe_impact(double omega, double kant, double j_x, double j_z);

// ---- p4_stability
double roll_moment(double phi, double p, const Bemanning& crew);
bool is_flooding(double phi, double crew_mass);

// ---- p4_fleet_wind
struct VuileWind {
	double x, y, speed_scale = 1.0, angle_shift = 0.0;
};
VuileWind vuile_wind(double wind_x, double wind_y, double X, double Y, double psi, const std::vector<Buurboot>& anderen);

}  // namespace vlet
