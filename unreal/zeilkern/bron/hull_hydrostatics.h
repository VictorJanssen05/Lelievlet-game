// Gemaakt uit scripts/physics/hull_hydrostatics.gd met unreal/gereedschap/gd2cpp.py. Niet met de hand wijzigen: pas de vertaler aan.
#pragma once
#include "gd.h"
#include "env_state.h"
#include "hull_volume.h"

namespace zeil {

class HullHydrostatics {
public:
	// High-fidelity 3D submerged hull-triangle hydrostatics, dynamic 3D crew weight CG/inertia,
	// INDEXED-VERTEX ZERO-ALLOCATION exact waterline polygon clipping (transforms each shared hull vertex ONCE!),
	// continuous open-boat gunwale flooding + Free-Surface Effect ("vrij vloeistofoppervlak") + bailing,
	// and trim-coupled hydrodynamic resistance (bow-down "blok" drag, transom immersion drag,
	// live wetted surface S_nat & live waterline length Lwl).
	//
	// Boat local coordinates: +X = bow, +Y = up, +Z = starboard (-Z = port).

	static constexpr double G = 9.81;
	static constexpr double RHO_W = 1000.0;
	static constexpr double MAX_WATER_KG = 450.0;  // Open cockpit swamped capacity (air tanks fore/aft keep vlet afloat)
	// Maten per boottype (config "romp"; zonder die velden: de lelievlet).
	double max_water_kg = MAX_WATER_KG;
	double lwl_max = 5.5;
	double bwl_max = 1.9;
	double golf_x0 = -2.85;  // golfmonsters onder de romp: begin en stap langs de boot
	double golf_dx = 1.425;
	double crew_x_min = -2.35;
	double crew_x_max = 1.85;
	Vector3 wrikker_pos = WRIKKER_POS;
	Vector3 casco_k2 = Vector3(0.32, 2.15, 2.05);  // traagheidsstraal^2 (m2) om de as langs, omhoog en dwars
	Vector3 rig_k2 = Vector3(1.4, 0.5, 1.6);
	// Indexed hull surface mesh (shared vertices transformed ONCE per step -> 5x faster!)
	PackedVector3Array _v_local;
	PackedVector3Array _v_world;
	PackedFloat32Array _v_depth;
	PackedInt32Array _tri_ia;
	PackedInt32Array _tri_ib;
	PackedInt32Array _tri_ic;
	PackedVector3Array _tri_n;  // Outward unit normal in boat-local frame
	PackedInt32Array _tri_zone;  // 0 = midbody, 1 = stern/transom, 2 = bow entry
	PackedInt32Array _gunwale_vi;  // Indices into _v_local for gunwale freeboard check
	int64_t n_verts = 0;
	int64_t n_tris = 0;
	// Local 5x3 Gerstner wave height patch cache (fast bilinear wave surface, <1 mm error)
	PackedFloat32Array _wh_patch;
	// Extra water height (m) at the 15 patch points from other sources than the wind waves: the waves that
	// boats make (scripts/physics/golf_sporen.gd). Same order as the patch (patch_point). Empty = none.
	PackedFloat32Array extra_wh;
	// Reference upright values (calibrated at exact static rest)
	double ref_bow_proj_area = 0.08;
	double ref_stern_area = 0.25;
	double ref_s_nat = 5.73;
	// Mass components (from vlet_physics.json)
	double casco_kg = 650.0;
	Vector3 casco_local = Vector3(0.0, 0.11, 0.0);
	double rig_kg = 100.0;
	Vector3 rig_local = Vector3(0.29, 0.99, 0.0);
	double tuig_zakt = 0.0;  // m, zoveel ligt het zwaartepunt van het tuig lager door reven
	Variant crew_specs = Variant::lijst({});
	Variant extra_crew_specs = Variant::lijst({});
	int64_t crew_count = 2;
	double total_mass = 900.0;
	double keel_y_local = -0.271;
	double rest_keel_depth = 0.22;  // keel depth at rest, design load, flat water (from the calibration)
	// Continuous flooding & Analytical Free-Surface Effect (Rawson & Tupper: FSC = I_fs / V)
	double water_in_boat_kg = 0.0;
	Vector3 water_cg_local = Vector3(-0.15, -0.18, 0.0);
	// Shipped water as a free liquid in the real hull volume (hull_volume.gd): its equilibrium centre of
	// gravity is solved from the hull's inside at the current heel/trim; the actual CG follows it as the
	// first sloshing mode of a shallow tank (damped oscillator, w^2 = g k tanh(k h), k = pi / B).
	HullVolume vol;
	Vector3 water_cg_eq = Vector3(-0.15, -0.18, 0.0);
	Vector3 water_cg_vel = Vector3::ZERO;
	double slosh_omega = 3.0;  // rad/s, first transverse sloshing mode
	static constexpr double SLOSH_ZETA = 0.35;  // damping ratio: shallow water between ribs and floorboards (estimate)
	double _bilge_t = 0.0;
	double _bilge_kg_solved = -1.0;
	double fsc_live = 0.0;  // Free-Surface Correction ΔGM (m)
	double kb_live = 0.18;  // Height of CB above keel (m)
	double kg_live = 0.52;  // Height of CG above keel (m)
	double bm_t_live = 0.85;  // Transverse metacentric radius I_xx / V (m)
	double bm_l_live = 6.20;  // Longitudinal metacentric radius I_yy / V (m)
	double gm_t_solid = 0.51;  // Solid transverse GM = KB + BM_T - KG (m)
	double gm_t_fluid = 0.51;  // Fluid transverse GM = GM_solid - FSC (m)
	double gm_l_live = 5.80;  // Longitudinal GM (m)
	double gz_live = 0.0;  // Live 3D righting lever GZ (m)
	double awp_live = 4.95;  // Live waterplane area (m²)
	double draft_live = 0.29;  // Live draft below waterline (m)
	// Dynamic live outputs (updated every substep)
	Vector3 cg_local = Vector3(-0.08, 0.25, 0.0);
	Vector3 cb_local = Vector3::ZERO;
	Lijst<Vector3> crew_positions;
	Vector3 inertia_local = Vector3(360.0, 2200.0, 1950.0);
	// Products of inertia about the live CG: Vector3(Ixy, Ixz, Iyz). Intrinsic hull/rig products assumed zero.
	Vector3 inertia_products_local = Vector3::ZERO;
	Vector3 buoy_force_world = Vector3::ZERO;
	Vector3 buoy_torque_world = Vector3::ZERO;
	Vector3 damp_force_world = Vector3::ZERO;
	Vector3 damp_torque_world = Vector3::ZERO;
	double submerged_volume = 0.0;
	double s_nat_live = 5.73;
	double lwl_live = 4.05;
	double bwl_live = 1.54;
	double bow_proj_area = 0.0;
	double transom_area = 0.0;
	double gunwale_min_freeboard = 0.45;
	bool flooded = false;
	int64_t wet_count = 0;
	// Side projection of the clipped wet mesh, accumulated in model coordinates.
	// A geometric approximation for the hull part of CLR, not the buoyancy centre.
	Vector3 lateral_centre = Vector3::ZERO;
	double lateral_rest_x = 0.0;
	// Live side profile of the immersed hull, projected on the world-vertical plane through the
	// boat's length (both sides add up, half is the shadow). Heeled, the flat bottom and the lee chine
	// dip and project too: this is the hard-chine (knikspant) effect, straight from the 3D mesh.
	double lateral_area_live = 0.0;
	double lateral_area_rest = 0.0;
	double draft_rest = 0.22;
	Vector3 _transverse = Vector3::BACK;
	double _lateral_area = 0.0;
	Vector3 _lateral_sum = Vector3::ZERO;
	double heel_asymmetry = 0.0;
	// Live side profile of the wet hull, binned along the length (one side, model x). Used for the
	// hull cross-flow drag per strip, so the shallow bow and stern carry their real (small) lateral area.
	static constexpr int64_t LAT_BINS = 14;
	static constexpr double LAT_BIN_X0 = -3.7;
	static constexpr double LAT_BIN_DX = 0.5;
	PackedFloat32Array lat_bin_area;
	PackedFloat32Array lat_bin_xsum;
	PackedFloat32Array lat_bin_zsum;
	// Zero-allocation scratch accumulators for integrate_hydrostatics()
	double _acc_s_wet = 0.0;
	double _acc_x_min = 0.0;
	double _acc_x_max = 0.0;
	double _acc_z_min = 0.0;
	double _acc_z_max = 0.0;
	double _acc_bow_a = 0.0;
	double _acc_tr_a = 0.0;
	Vector3 _acc_cb_sum = Vector3::ZERO;
	double _acc_cb_w = 0.0;
	double _acc_a_port = 0.0;
	double _acc_a_stbd = 0.0;
	double _acc_awp = 0.0;
	double _acc_ixx = 0.0;
	double _acc_iyy = 0.0;
	double _acc_xf_sum = 0.0;
	double _acc_min_wy = 0.0;
	Vector3 _cur_cg_w = Vector3::ZERO;
	double _cur_vel_y = 0.0;
	double _cur_orb_y = 0.0;
	Vector3 _cur_omega_w = Vector3::ZERO;
	void build_from_model(ModelData& model, Variant cfg);
	// Maten die per boottype verschillen: config "romp" en "massa". Ontbreken ze, dan gelden die van de lelievlet.
	void _lees_maten(Variant cfg);
	// Romp uit de echte doorsneden van het 3D-model (lelieschouw): per spant [x, boord, knik, kim, kiel] met elk
	// [halve breedte, hoogte]. Vlak, kimmen en de schuine spiegels voor en achter komen er precies zo in.
	void _romp_uit_spanten(Variant spanten);
	// Romp uit de stations van de lelievlet (data/lelievlet.json), met vaste verhoudingen voor knik en kim.
	void _romp_uit_stations(ModelData& model);
	void _add_tri_idx(int64_t ia, int64_t ib, int64_t ic, const Vector3& inside_ref, int64_t zone);
	// Zero-allocation exact submerged sub-triangle accumulator (exact area + exact 2/3-depth center of pressure!).
	void _bin_lateral(const Vector3& cp_l, double projected);
	void _accum_sub_tri(const Vector3& p0, const Vector3& p1, const Vector3& p2, const Vector3& l0, const Vector3& l1, const Vector3& l2, double d0, double d1, double d2, const Vector3& ln, const Vector3& wn, int64_t zone, bool do_damp);
	void _clip_and_accum_tri(const Vector3& wa, const Vector3& wb, const Vector3& wc, const Vector3& la, const Vector3& lb, const Vector3& lc, double da, double db, double dc, const Vector3& ln, const Vector3& wn, int64_t zone, bool do_damp);
	void _calibrate_upright_reference();
	void _sample_wave_patch(const Vector3& pos_w, const Basis& basis_w, EnvState& env);
	// World position of water sample i (0..14) of the patch under the hull: 5 along x, 3 across.
	static Vector3 patch_point(int64_t i, const Vector3& pos_w, const Basis& basis_w, double x0 = -2.85, double dx = 1.425);
	// Update continuous open-boat flooding (broad-crested weir inflow) and bailing ("hozen", -24 kg/s).
	void step_flooding(double dt, bool bailing);
	// Shipped water: solve the free surface in the real hull volume for this attitude (10x per second, or at
	// once when the amount changes by > 2 %), then move the water's CG towards it as a damped sloshing mode.
	void step_bilge(const Basis& basis_w, double dt);
	// Update dynamic 3D crew positions (2..4 scouts), sloshed bilge water CG + analytical Free-Surface Correction
	// (Rawson & Tupper: FSC = I_fs / V), exact total Center of Gravity (cg_local), and Inertia tensor!
	// staand: de stuurman wrikt, staand op het achterdek (zwaartepunt van een staande scout ~0,8 m boven zijn voeten)
	// roeien: de tweede en de derde zitten naast elkaar op de voorste doft, ieder aan zijn kant; de vierde achterin aan bakboord
	static const Vector3 ROEIER_POS;  // zwaartepunt van wie op de doft zit, aan stuurboord
	static const Vector3 WRIKKER_POS;  // stuurboord, achter het wrikgat
	void update_crew_mass(double crew_trim_x, double crew_hike_z, bool auto_hike, double phi_rad, double pitch_rad = 0.0, int64_t p_crew_count = 2, bool staand = false, bool roeien = false);
	// Integrate exact 3D waterline-clipped hydrostatic pressure & vertical/angular radiation damping.
	// Transforms the 64 shared hull vertices ONCE (with inlined wave lookup) -> ultra-fast (< 1 ms/step)!
	// Radiation damping below (1800 N s/m3 normal, 420 vertical) is for the vertical-plane motions only:
	// heave, roll and pitch. Rotation about world up (yaw) is left out: the hull cross-flow, Munk moment and
	// yaw damping in boat_physics already resist it, so including it braked every turn twice.
	void integrate_hydrostatics(const Vector3& pos_w, const Basis& basis_w, const Vector3& vel_w, const Vector3& omega_w, EnvState& env, double orb_y = 0.0);
	Variant compute_trim_drag(double u_speed, double pitch_rad, double froude);
};

}  // namespace zeil
