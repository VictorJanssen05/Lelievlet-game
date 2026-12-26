// Gemaakt uit scripts/physics/sail_vlm.gd met unreal/gereedschap/gd2cpp.py. Niet met de hand wijzigen: pas de vertaler aan.
#pragma once
#include "gd.h"
#include "env_state.h"

namespace zeil {

class SailVLM {
public:
	// Research-Grade Coupled 3D Vortex Lattice Method (VLM) for Scouting Lelievlet Mainsail + Jib.
	// Implements peer-reviewed maritime aerodynamics directly from literature:
	//  1. Katz & Plotkin (Low-Speed Aerodynamics): 32 coupled 3D vortex rings with per-strip trailing wakes,
	//     Vatistas cores, cached single-pass Biot-Savart tensors, Doolittle LU, and unsteady Wagner indicial lag.
	//  2. Arvel Gentry & Wilkinson (1984): Mutual jib-mainsail circulation induction (jib upwash + main downwash)
	//     and slot-suppressed round wooden mast separation bubble behind the 95 mm Lelievlet mast.
	//  3. Kirchhoff–Leishman–Beddoes & Goman–Khrabrov: Strip chordwise angle of attack + state-space dynamic
	//     trailing-edge separation point f_sep(j) in [0, 1], Kirchhoff lift factor ((1 + sqrt(f))/2)^2, and
	//     progressive separation from trailing edge forward (eliminates false stall on cambered aft panels!).
	//  4. Viola & Flay (2011) & Arredondo-Galeana & Viola (2018): Viscous-bounded leading-edge suction thrust
	//     for authentic upwind VMG + high-camber downwind Leading-Edge Vortex (LEV) lift.
	//  5. True two-way FSI cloth velocity damping, explicit leeway ("verlijeren") wrong-side inflow detection,
	//     dual-side telltale ("wolletjes") diagnostics, and exact 3D Biot-Savart velocity query eval_velocity_at().
	//
	// Boat local coordinates: +X = bow, +Y = up, +Z = starboard (-Z = port).

	static constexpr double RHO_A = 1.225;
	static constexpr double INV_4PI = 1.0 / (4.0 * GD_PI);
	static constexpr double CORE_R2 = 0.065 * 0.065;
	static constexpr double WAKE_LEN = 18.0;
	static constexpr double AIC_PIVOT_REL_TOL = 1e-8;
	static constexpr double AIC_PIVOT_ABS_TOL = 1e-12;
	static constexpr double AIC_MAX_ABS_VALUE = 1e30;
	int64_t n_main_u = 5;
	int64_t n_main_v = 4;
	int64_t n_jib_u = 4;
	// Sail areas from the sail plan (data/vlet_physics.json zeilen.*.oppervlak_m2). The cloth carries a
	// few percent extra for its draft; the q*area force terms are scaled back to these. 0 = use the cloth.
	double spec_area_main = 0.0;
	double spec_area_jib = 0.0;
	double area_scale_main = 1.0;
	double area_scale_jib = 1.0;
	int64_t n_jib_v = 3;
	int64_t n_main = 20;
	int64_t n_jib = 12;
	int64_t n_total = 32;
	int64_t n_strips = 7;  // n_main_v + n_jib_v
	// Precomputed vortex ring filament geometry (4 segments per ring * n_total): start point and core
	PackedFloat32Array _seg_ax;
	PackedFloat32Array _seg_ay;
	PackedFloat32Array _seg_az;
	PackedFloat32Array _seg_cr0;
	PackedFloat32Array _col_xyz;
	PackedFloat32Array _bnd_xyz;
	PackedFloat32Array _bnd_dl;
	PackedFloat32Array _norm_xyz;
	PackedFloat32Array _chord_xyz;
	PackedFloat32Array _area;
	PackedFloat32Array _chord_len;
	PackedInt32Array _panel_sail;  // 0 = main, 1 = jib
	PackedInt32Array _panel_i;
	PackedInt32Array _panel_j;
	PackedByteArray _panel_active;
	// Strip-level geometry & state-space dynamic stall (Goman-Khrabrov / Kirchhoff)
	PackedVector3Array _strip_chord_hat;
	PackedVector3Array _strip_norm;
	PackedFloat32Array _strip_chord_len;
	PackedFloat32Array _strip_camber;
	// Bolling van het doek MET richting: + = de buik ligt aan de kant van _strip_norm. Vermenigvuldigd met
	// lee_side is hij + als het zeil goed vol staat en - als het doek is omgeslagen (killend, naar loef gebold).
	PackedFloat32Array _strip_camber_n;
	// Stroming legt pas weer aan onder (overtrekhoek - REATTACH_DEG) en doet daar REATTACH_TRAAG keer zo lang over.
	static constexpr double REATTACH_DEG = 4.0;
	static constexpr double REATTACH_TRAAG = 2.0;
	PackedFloat32Array strip_camber_lee;  // bolling naar lij (+ = goed vol), per strook
	PackedFloat32Array strip_fill;  // 0 = doek slap, 1 = doek vol
	PackedFloat32Array strip_f_sep;  // 1.0 = fully attached, 0.0 = deep stall
	PackedFloat32Array strip_alpha_deg;
	// Cached single-pass Biot-Savart induced velocity tensors (N x N) & LU factors
	PackedVector3Array _v_mat;
	// Elke rand tussen twee ringen is van allebei: we rekenen hem per paneel een keer uit (_leg_randen).
	PackedInt32Array _punt_bron;  // per hoekpunt: segment in _seg_* waarvan dit het beginpunt is
	PackedInt32Array _rand_a;  // per rand: hoekpunt a en b, en een segment met dezelfde lengte
	PackedInt32Array _rand_b;
	PackedInt32Array _rand_bron;
	PackedInt32Array _ring_rand;  // per ring 4 randen: de eerste twee tellen +, de laatste twee -
	int64_t _rand_grens = 0;  // randen van het grootzeil, daarna die van de fok
	int64_t _punt_grens = 0;
	PackedVector3Array _punt;  // hoekpunten, randen en kernen van de laatste keer dat de tabel gebouwd is
	PackedVector3Array _rand_r0;
	PackedFloat32Array _rand_kern;
	PackedFloat32Array _lu;
	PackedInt32Array _piv;
	PackedFloat32Array _rhs;
	PackedFloat32Array _gamma;
	PackedFloat32Array _gamma_eff;  // Wagner unsteady lagged circulation!
	bool _lu_valid = false;
	bool _wagner_init = false;
	int64_t aic_failure_count = 0;
	std::string aic_failure_reason = "";
	double aic_min_pivot = 0.0;
	double aic_max_pivot = 0.0;
	double aic_pivot_ratio = 0.0;
	// Per-panel aerodynamic outputs
	PackedFloat32Array panel_dp_n;
	PackedFloat32Array panel_dp_lee;
	PackedFloat32Array panel_luff;
	PackedFloat32Array panel_backwind;
	PackedFloat32Array panel_stall;
	PackedFloat32Array panel_alpha_deg;
	PackedByteArray panel_wrong_side;
	PackedVector3Array panel_point;
	PackedVector3Array panel_force;
	// Orthogonal decomposition of each resultant panel load in its local flow/span basis.
	PackedVector3Array panel_lift_force;
	PackedVector3Array panel_drag_force;
	PackedVector3Array panel_span_force;
	PackedByteArray panel_decomposition_valid;
	Vector3 total_lift_force = Vector3::ZERO;
	Vector3 total_drag_force = Vector3::ZERO;
	Vector3 total_span_force = Vector3::ZERO;
	PackedVector3Array panel_center;
	PackedVector3Array panel_normal;
	PackedVector3Array panel_chord_dir;
	PackedVector3Array panel_v_eff;
	// Dual-side telltale ("wolletjes") stability diagnostics per panel: 0.0 = smooth attached, 1.0 = chaotic/lifting!
	PackedFloat32Array panel_tt_windward;
	PackedFloat32Array panel_tt_leeward;
	// Chordwise & spanwise distributions (read by HUD graphs & tests)
	PackedFloat32Array main_chord_dp;
	PackedFloat32Array main_chord_luff;
	PackedFloat32Array main_span_dp;
	PackedFloat32Array jib_chord_dp;
	PackedFloat32Array slot_downwash_span;
	// Aggregated forces, moments & naval telemetry
	Vector3 total_force = Vector3::ZERO;
	Vector3 total_torque = Vector3::ZERO;
	Vector3 main_force = Vector3::ZERO;
	Vector3 jib_force = Vector3::ZERO;
	Vector3 main_torque = Vector3::ZERO;
	Vector3 jib_torque = Vector3::ZERO;
	double main_luff_front = 0.0;
	double main_luff_back = 0.0;
	double main_dp_front = 0.0;
	double main_dp_back = 0.0;
	double main_backwind_front = 0.0;
	double main_wrong_side_frac = 0.0;
	double main_stall_avg = 0.0;
	double main_f_sep_avg = 1.0;  // Live Kirchhoff separation point (1.0=attached, 0.0=stalled)
	double jib_stall_avg = 0.0;
	double jib_f_sep_avg = 1.0;
	double jib_luff_avg = 0.0;
	double main_aoa_avg = 0.0;
	double jib_aoa_avg = 0.0;
	double slot_upwash_jib_deg = 0.0;
	double slot_downwash_main_deg = 0.0;
	double mast_bubble_deficit = 0.06;  // Wilkinson (1984) round mast separation bubble strength
	double main_boom_torque_y = 0.0;
	double main_gaff_torque_y = 0.0;
	Vector3 ce_local = Vector3(0.3, 2.5, 0.0);
	void configure(int64_t main_nu = 5, int64_t main_nv = 4, int64_t jib_nu = 4, int64_t jib_nv = 3);
	// Welke randen de wervelringen delen. Ring (i, j) loopt v0 -> v1 -> v2 -> v3; v0 -> v1 is ook de achterkant van de
	// ring ervoor en v1 -> v2 de onderkant van de ring erboven, met de andere draairichting. Alleen het zog achter het
	// achterlijk is per strook eigen.
	void _leg_randen();
	int64_t _nieuwe_rand(int64_t a, int64_t b, int64_t bron);
	void invalidate_cache();
	void _build_sail_panels(const PackedVector3Array& nodes, int64_t nu, int64_t nv, int64_t offset, int64_t strip_offset, const std::function<Vector3(const Vector3&)>& wind_fn, bool active);
	// Decompose a panel resultant into orthogonal lift, drag and spanwise components.
	// relative_air_velocity uses the solver's force convention: viscous drag is parallel to it.
	// Returns valid=false when the flow/span basis is degenerate; the original force is never altered.
	static Variant decompose_panel_force(const Vector3& force, const Vector3& relative_air_velocity, const Vector3& span_direction, const Vector3& panel_normal_dir);
	static bool pivot_is_usable(double pivot, double matrix_scale);
	void _rebuild_aic_and_lu();
	bool _solve_lu();
	// Exact 3D Biot-Savart total velocity at ANY point in boat-local space (used for 3D slot streamlines & windvane upwash!).
	Vector3 eval_velocity_at(const Vector3& pt, const Vector3& v_free);
	// Solve coupled 3D VLM with Kirchhoff–Leishman–Beddoes trailing-edge separation, Goman–Khrabrov
	// state-space stall lag, Wagner indicial circulation lag, Wilkinson mast bubble, and Viola LE suction.
	void solve(const PackedVector3Array& main_nodes, const PackedVector3Array& jib_nodes, const std::function<Vector3(const Vector3&)>& wind_fn, const Vector3& cg_local, double mast_x, double lee_side_main, double lee_side_jib, bool jib_active, const std::string& jib_mode, bool rebuild_aic = true, const PackedVector3Array& main_node_vel = PackedVector3Array(), const PackedVector3Array& jib_node_vel = PackedVector3Array(), double dt_vlm = 0.0333, bool main_active = true);
};

}  // namespace zeil
