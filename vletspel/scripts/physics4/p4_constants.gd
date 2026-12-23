class_name P4Const
extends RefCounted
## 4-DOF lelievlet physics (port of src/physics/constants.js): dimensions and tuning values, SI units,
## positions in frame b. "officieel" = boat data, "schatting/tuning" = estimate.

# ---- officieel
const LOA := 5.60
const BEAM := 1.80
const DEPTH_HULL := 0.92
const MASS_HULL_RIGGED := 950.0
const DRAFT_BOARD_UP := 0.30
const DRAFT_BOARD_DOWN := 0.80
const AREA_MAIN := 8.15
const AREA_JIB := 4.00
const MAST_HEIGHT := 5.60
const BOOM_LENGTH := 2.75
const GAFF_LENGTH := 2.70
const TILLER_LENGTH := 0.95
const BOARD_LENGTH := 0.90
const BOARD_CHORD := 0.45

# ---- natuur & tuning
const RHO_AIR := 1.225
const RHO_WATER := 1000.0
const G := 9.81
const L_WL := 4.70
const A_WP := 7.0
static var V_HULL_MAX: float = 1.25 * sqrt(L_WL)  # ~2.71 m/s

# ---- aangrijpingspunten (frame b), from the 3D model and the sail plan (see DECISIONS.md of the web version)
const MAIN_X_TACK := 0.895
const MAIN_LOW_AREA := 4.89
const MAIN_LOW_ZB := -1.60
const MAIN_LOW_CHORD := 2.80
const MAIN_HIGH_AREA := 3.26
const MAIN_HIGH_ZB := -3.35
const MAIN_HIGH_CHORD := 2.60
const JIB_X_TACK := 2.00
const JIB_ZB := -1.65
const JIB_CHORD := 1.15
const CB_X := 0.39
const CB_Z_TOP := 0.28
const RUDDER_X := -2.65
const RUDDER_Z := 0.33
const RUDDER_AREA := 0.20
const RUDDER_AR := 1.6

# ---- scharnier-inertie, Gentry-overlap
const I_BOOM := 18.0
const M_BOOM_GAFF := 22.0
const L_BOOM_CG := 1.25
const I_JIB_PIVOT := 3.5
const OVERLAP_FACTOR := 0.45


## Crew member: {mass, x, y, z} in frame b (z < 0 = above the waterline).
static func default_crew() -> Array:
	return [
		{"mass": 75.0, "x": -1.90, "y": 0.0, "z": -0.40},  # roerganger
		{"mass": 75.0, "x": -0.60, "y": 0.0, "z": -0.40},
		{"mass": 75.0, "x": 0.40, "y": 0.0, "z": -0.40},
	]


## Mass, added mass and inertia (formulas from the plan).
static func mass_properties(crew: Array) -> Dictionary:
	var m_crew := 0.0
	var ixx_crew := 0.0
	var izz_crew := 0.0
	for c in crew:
		m_crew += c.mass
		ixx_crew += c.mass * (c.y * c.y + c.z * c.z)
		izz_crew += c.mass * (c.x * c.x + c.y * c.y)
	var m_total := MASS_HULL_RIGGED + m_crew
	var i_xx := 650.0 + ixx_crew
	var i_zz := 3100.0 + izz_crew
	return {
		"m_total": m_total, "m_crew": m_crew, "m11": 0.08 * m_total, "m22": 0.85 * m_total,
		"I_xx": i_xx, "I_44": 0.25 * i_xx, "I_zz": i_zz, "I_66": 0.50 * i_zz,
	}
