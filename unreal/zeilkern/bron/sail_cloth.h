// Gemaakt uit scripts/physics/sail_cloth.gd met unreal/gereedschap/gd2cpp.py. Niet met de hand wijzigen: pas de vertaler aan.
#pragma once
#include "gd.h"
#include "model_data.h"
#include "sail_vlm.h"

namespace zeil {

class SailCloth {
public:
	// Deformable 3D Fluid-Structure Interaction (FSI) mass-spring cloth sail mesh for Mainsail & Jib.
	// Driven by per-panel VLM aerodynamic pressures Δp(i, j):
	//  - Structural tensile springs (no compression resistance -> authentic buckling/billowing)
	//  - Shear & batten/broadseaming airfoil curvature constraints
	//  - True two-way FSI: exports live cloth node velocities (node_vel) back into SailVLM!
	//  - Real rotational boom & gaff dynamics (I * α = τ_VLM - c * ω) stopped physically by the
	//    grootschoot rope constraint -> computes real main_sheet_tension_N & dynamic gust gaff twist!
	//  - Physical jib clew sheet rope to movable gunwale fairlead car (fok-leioog fore/aft),
	//    supporting normal / bak / los and computing real jib_sheet_tension_N!
	//  - Emergent local luffing & backwinding: front panels (i=0) flap/indent inward when Δp <= 0
	//    while battened aft panels simultaneously remain taut and bellied!

	int64_t nu = 0;
	int64_t nv = 0;
	bool is_jib = false;
	int64_t n_nodes = 0;
	PackedVector3Array pos;
	PackedVector3Array prev_pos;
	PackedVector3Array node_vel;
	PackedByteArray pinned;
	PackedFloat32Array rest_u;  // Horizontal rest lengths (tension-only)
	PackedFloat32Array rest_v;  // Vertical rest lengths
	PackedFloat32Array rest_d1;  // Diagonal shear rest lengths
	PackedFloat32Array rest_d2;
	PackedInt32Array _rand_a;
	PackedInt32Array _rand_b;
	PackedInt32Array _rand_bron;  // plek in rest_u, rest_v, rest_d1 of rest_d2
	PackedByteArray _rand_soort;  // 0 = rest_u, 1 = rest_v, 2 = rest_d1, 3 = rest_d2
	PackedByteArray _rand_vast;  // 0 = beide einden vrij, 1 = a zit vast, 2 = b zit vast
	// Reference planar sail shape for rest lengths & trim modulation
	PackedFloat32Array _base_u_len;
	PackedFloat32Array _base_v_len;
	PackedFloat32Array _base_d1_len;
	PackedFloat32Array _base_d2_len;
	// Mainsail rig anchors (boat-local coords)
	double mast_x = 0.895;
	double boom_y = 0.95;
	double boom_len = 2.88;
	double throat_y = 3.65;
	double gaff_len = 2.84;
	double gaff_base_angle = deg_to_rad(54.0);
	// Where the cloth sits relative to the spars (data/vlet_physics.json "tuig"): luff this far aft of the
	// mast centre (room for the lacing line), foot this far above the boom axis, head below the gaff axis.
	double luff_off = 0.10;
	double foot_dy = 0.04;
	double head_dy = 0.045;
	// Per tuig (config "tuig"): los onderlijk (alleen hals en schoothoorn vast), kromme gaffel [[deel, uitwijking m], ...],
	// traagheid van giek en gaffel (kg m2) en de arm van de grootschoot (m).
	bool losse_broek = false;
	Variant kop_kromming = Variant::lijst({});
	double giek_traagheid = 24.0;
	double gaffel_traagheid = 8.0;
	double schoot_arm = 1.30;
	// Rolrif: zoveel meter doek zit er om de giek (gemeten langs het voorlijk). De gaffel zakt evenveel, en het doek dat
	// overblijft is het echte zeil zonder die onderste strook: korter voorlijk en achterlijk, iets korter onderlijk.
	double rif_m = 0.0;
	// Jib rig anchors (boat-local coords)
	Vector3 jib_tack = Vector3(2.815, 0.774, 0.0);
	Vector3 jib_head = Vector3(0.99, 5.02, 0.0);
	Vector3 jib_clew_ref = Vector3(1.22, 0.96, 0.0);
	// Live physical boom, gaff & sheet dynamics
	double boom_angle = 0.25;  // rad (+ = starboard)
	double boom_vel = 0.0;  // rad/s
	double gaff_twist_rad = 0.14;  // extra leeward twist of gaff relative to boom
	double gaff_twist_vel = 0.0;  // rad/s
	double jib_clew_angle = 0.25;  // effective jib sheet angle (for compass/telemetry)
	double main_sheet_tension_N = 0.0;
	double jib_sheet_tension_N = 0.0;
	Vector3 jib_lead_pt = Vector3(0.563, 0.525, 0.881);
	// Jib sheet lead (leioog) on the gunwale: base point (jib_lead 0.45, starboard) and the gunwale line
	// [x, top y, outer z] it slides along (data/vlet_physics.json "tuig").
	Vector3 lead_oog = Vector3(0.563, 0.525, 0.881);
	Variant dolboord = Variant::lijst({});
	Vector3 boom_tip_local = Vector3(-1.85, 1.01, 0.0);
	double gybe_roll_Nm = 0.0;  // Reaction roll impulse when boom slams sheet stop during a gybe!
	double gybe_yaw_Nm = 0.0;  // Reaction yaw kick during accidental gybe ("klapgijp")!
	static constexpr double DOEK_GROOT = 1.035;  // 3.5% built-in broadseaming camber fullness
	void init_mainsail(int64_t p_nu, int64_t p_nv, double p_mast_x, double p_boom_y, double p_boom_len, double p_throat_y, double p_gaff_len);
	void init_jib(int64_t p_nu, int64_t p_nv, const Vector3& tack, const Vector3& head, const Vector3& clew_ref);
	void _alloc_buffers();
	Lijst<Vector3> _mainsail_corner_points(double boom_ang, double gaff_ang, double piekeval);
	// Hoogte van klauw en piek boven het onderlijk en de afstand van de piek achter de mast, ongereefd.
	Vector3 _heel_zeil();
	// Afstand van de mast tot de schoothoek langs de giek. Het achterlijk loopt schuin naar de piek, dus na het rollen
	// zit de nieuwe schoothoek iets meer naar voren.
	double schoothoek_x();
	// Welk deel van het grootzeil nog staat (1 = ongereefd).
	double rif_deel();
	// Zoveel meter doek om de giek. Het doek houdt zijn plaats en snelheid; alleen de maten veranderen.
	void zet_rif(double m);
	// Uitwijking (m, haaks op de koorde, omhoog) van een kromme gaffel op deel u van zijn lengte.
	double kop_uitwijking(double u);
	// Punt van het bovenlijk: langs de koorde van klauw (d) naar piek (c), plus de kromming van de gaffel.
	Vector3 _kop_punt(const Vector3& d, const Vector3& c, double u);
	void _reset_mainsail_geometry(double ang, double piekeval, double outhaul);
	void _reset_jib_geometry(double ang);
	void _capture_rest_lengths(double fullness);
	void reset_to_side(double lee_side, double piekeval = 0.5, double outhaul = 0.5);
	// Advance the FSI cloth solver by dt using per-panel pressures & luffing states from SailVLM.
	// Returns live cloth velocities in `node_vel` for two-way FSI aerodynamic damping!
	void step_cloth(SailVLM& vlm, int64_t panel_offset, double dt, double sim_t, double sheet_norm, double lee_side, double aw_angle_from_aft, double piekeval, double outhaul, double jib_lead, const std::string& jib_mode);
	// Onder deze stand is een schoot "superstrak": strakker dan je aan de wind wilt varen (Victor, 2026-12-24). Het laatste
	// stukje haalt het grootzeil tot in het midden. De fok komt niet verder dan de lijn naar zijn leioog: daar trekt het laatste
	// stukje alleen de bolling uit het doek. Vanaf STRAK staat alles zoals het altijd stond.
	static constexpr double STRAK = 0.12;
	static constexpr double GIEK_STRAK_GR = 1.0;  // niet precies 0, dan houdt de giek een kant
	static constexpr double FOK_PLAT = 0.92;  // helemaal strak: zo veel korter staat het doek tussen voorlijk en schoothoek, de bolling is eruit
	// Hoe ver (graden) de giek uit het midden kan bij deze stand van de grootschoot.
	static double giek_hoek(double s);
	// Gijpen recht voor de wind: met de schoot helemaal binnen hangt de giek in het midden en kan hij naar beide kanten uit.
	// De bemanning duwt hem bij het vieren naar de andere kant. Op een andere koers beslist alleen de wind.
	static constexpr double GIJP_MIDDEN_GR = 4.0;  // zo dicht bij het midden pakt de bemanning de giek
	static constexpr double GIJP_KOERS_GR = 10.0;  // zo ver mag de schijnbare wind van recht achter af zijn
	static constexpr double GIJP_KLAAR_GR = 18.0;  // zo ver aan de nieuwe kant laat de bemanning hem los
	static constexpr double GIJP_DUW_NM = 60.0;  // zo veel meer dan de wind terugduwt
	static constexpr double GIJP_DUW_MAX_NM = 350.0;  // ongeveer 18 kg duwen op 2 m van de mast
	double _giek_kant = 0.0;  // kant waar de giek voor het laatst echt stond
	double _gijp_naar = 0.0;  // kant waar de bemanning hem heen duwt (0 = niet)
	double _gijp_duw(double wind_naar, double wind_nm);
	static const Variant SCHOOT_LENGTE;
	// Jib angle (deg from the centreline, at the clew) per sheet setting, kept from the old tuned table.
	static const Variant SCHOOT_HOEK;
	Variant sheet_table = Variant::lijst({});
	// The clew rotates around the actual inclined luff, just as in _reset_jib_geometry.
	// Use the shortest distance on that arc as the limit for SCHOOT_HOEK (the sheet cannot
	// pull the clew past its own lead).
	void build_sheet_table();
	double sheet_length(double s);
	// Jib sheet lead on the gunwale: at jib_lead 0.45 the shroud eye, 0 = 0.54 m forward, 1 = 0.66 m aft,
	// always on the line of the gunwale (same height and inset from its outer edge as the eye).
	Vector3 lead_punt(double lead, double side);
	Vector3 _dolboord_op(double x);
	// Randen van het doek in de volgorde waarin step_cloth ze oplost. Randen met twee vaste einden bewegen nooit en
	// doen niet mee.
	void _leg_randen();
	void _nieuwe_rand(int64_t a, int64_t b, int64_t soort, int64_t bron);
};

}  // namespace zeil
