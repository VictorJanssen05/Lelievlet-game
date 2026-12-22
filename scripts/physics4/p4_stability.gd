class_name P4Stab
extends RefCounted
## 4-DOF physics (port of src/physics/stability.js): GZ(phi) of the hard-chine hull, crew as point masses,
## roll damping and lee-side freeboard (flooding).

## |phi| (deg) -> GZ (m)
const GZ_DEG := [[0, 0.000], [5, 0.075], [10, 0.155], [20, 0.295], [30, 0.365], [38, 0.340], [45, 0.250], [55, 0.090], [65, -0.080]]
static var _gz: Array = GZ_DEG.map(func(r: Array) -> Array: return [deg_to_rad(r[0]), float(r[1])])      # once, at load: AI boats sail on several cores


static func gz_table() -> Array:
	return _gz


## Roll moments (Nm, + = heel to SB). crew = Array of {mass, x, y, z}.
static func roll_moments(phi: float, p: float, crew: Array) -> Dictionary:
	var k_gz := -P4Const.MASS_HULL_RIGGED * P4Const.G * (signf(phi) * P4Math.interp(gz_table(), absf(phi)))
	var k_crew := 0.0
	for c in crew:
		k_crew += P4Math.body_to_level(Vector3(c.x, c.y, c.z), phi).y * (c.mass * P4Const.G)
	var k_damp := -220.0 * p - 180.0 * p * absf(p)
	return {"K_hull_gz": k_gz, "K_crew": k_crew, "K_damp": k_damp, "K": k_gz + k_crew + k_damp}


static func flooding(phi: float, crew_mass: float) -> Dictionary:
	var draft := P4Const.DRAFT_BOARD_UP + crew_mass / (P4Const.RHO_WATER * P4Const.A_WP)
	var fb := P4Const.DEPTH_HULL - draft - (P4Const.BEAM / 2.0) * sin(absf(phi))
	return {"draft_static": draft, "freeboard_lee": fb, "is_flooding": fb <= 0.0}
