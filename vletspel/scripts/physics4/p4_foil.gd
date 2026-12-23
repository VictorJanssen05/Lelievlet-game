class_name P4Foil
extends RefCounted
## 4-DOF physics (port of src/physics/foil.js): one foil function for mainsail, jib, centreboard, rudder and
## hull strips, valid over -180..+180 deg (going astern, backed jib). delta = 0 points straight aft (-x_b),
## delta > 0 to SB. Chord vector c_b = (-cos delta, +sin delta).
##
## A foil element is a Dictionary:
##   pivot_b: Vector3, delta, cp_dist, chord (0 = none), area, rho, kind ("main"|"jib"|"board"|"rudder"|"hull"),
##   ar (board/rudder: effective aspect ratio), cl_scale, cd_scale, flow_shift (rad), flow_scale.

const RAD := 180.0 / PI

# sails: [absAlpha, main CL, main CD, jib CL, jib CD, xCP/c]
const SAIL_TABLE := [
	[0, 0.00, 0.06, 0.00, 0.05, 0.25],
	[5, 0.35, 0.05, 0.45, 0.05, 0.27],
	[10, 0.95, 0.08, 1.10, 0.07, 0.29],
	[14, 1.22, 0.12, 1.32, 0.11, 0.31],
	[18, 1.28, 0.21, 1.40, 0.18, 0.33],
	[24, 1.04, 0.39, 1.15, 0.35, 0.39],
	[30, 0.86, 0.56, 0.92, 0.52, 0.43],
	[45, 0.85, 0.88, 0.80, 0.85, 0.47],
	[60, 0.62, 1.08, 0.58, 1.02, 0.49],
	[90, 0.00, 1.25, 0.00, 1.20, 0.50],
	[120, -0.55, 1.05, -0.50, 0.98, 0.51],
	[135, -0.70, 0.90, -0.65, 0.85, 0.53],
	[160, -0.35, 0.38, -0.30, 0.35, 0.65],
	[180, 0.00, 0.08, 0.00, 0.07, 0.75],
]
# symmetric blades: [absAlpha, board CL, board CD_0, rudder CL, rudder CD_0]; CL(PI - a) = -CL(a)
const BLADE_TABLE := [
	[0, 0.00, 0.02, 0.00, 0.02],
	[4, 0.24, 0.03, 0.30, 0.03],
	[8, 0.48, 0.06, 0.58, 0.05],
	[12, 0.72, 0.11, 0.80, 0.09],
	[15, 0.82, 0.17, 0.90, 0.14],
	[18, 0.74, 0.26, 0.92, 0.20],
	[25, 0.58, 0.48, 0.72, 0.42],
	[35, 0.50, 0.76, 0.60, 0.72],
	[45, 0.46, 0.96, 0.52, 0.94],
	[60, 0.35, 1.14, 0.40, 1.12],
	[90, 0.00, 1.25, 0.00, 1.25],
	[120, -0.35, 1.14, -0.40, 1.12],
	[135, -0.46, 0.96, -0.52, 0.94],
	[155, -0.58, 0.48, -0.72, 0.42],
	[165, -0.82, 0.17, -0.90, 0.14],
	[172, -0.48, 0.06, -0.58, 0.05],
	[180, 0.00, 0.03, 0.00, 0.03],
]
# hull strips: CL linear through these points, CD = 1.15 sin^2(alpha) (see p4_hull.gd)
const HULL_CL := [[0, 0.0], [18, 0.30], [90, 0.0], [162, -0.30], [180, 0.0]]

## Per table (told apart by its size) and column the pairs [alpha, value]. Filled once when the script loads and only
## read after that: the AI boats sail on several cores at the same time.
static var _cols: Dictionary = _make_cols()


static func _make_cols() -> Dictionary:
	var all := {}
	for table: Array in [SAIL_TABLE, BLADE_TABLE, HULL_CL]:
		for col in range(1, (table[0] as Array).size()):
			var out: Array = []
			for row: Array in table:
				out.append([float(row[0]), float(row[col])])
			all[table.size() * 10 + col] = out
	return all


static func _column(table: Array, col: int) -> Array:
	return _cols[table.size() * 10 + col]


## Coefficients for |alpha| (rad). Returns {cl, cd, xcp} (xcp < 0 = none).
static func coeffs(kind: String, a: float, ar: float) -> Dictionary:
	var d := a * RAD
	match kind:
		"main":
			return {"cl": P4Math.interp(_column(SAIL_TABLE, 1), d), "cd": P4Math.interp(_column(SAIL_TABLE, 2), d), "xcp": P4Math.interp(_column(SAIL_TABLE, 5), d)}
		"jib":
			return {"cl": P4Math.interp(_column(SAIL_TABLE, 3), d), "cd": P4Math.interp(_column(SAIL_TABLE, 4), d), "xcp": P4Math.interp(_column(SAIL_TABLE, 5), d)}
		"board":
			var clb := P4Math.interp(_column(BLADE_TABLE, 1), d)
			return {"cl": clb, "cd": P4Math.interp(_column(BLADE_TABLE, 2), d) + clb * clb / (PI * 0.65 * ar), "xcp": -1.0}
		"rudder":
			var clr := P4Math.interp(_column(BLADE_TABLE, 3), d)
			return {"cl": clr, "cd": P4Math.interp(_column(BLADE_TABLE, 4), d) + clr * clr / (PI * 0.65 * ar), "xcp": -1.0}
		_:  # hull strip
			return {"cl": P4Math.interp(_column(HULL_CL, 1), d), "cd": 1.15 * pow(sin(a), 2), "xcp": -1.0}


static func element(pivot_b: Vector3, delta: float, cp_dist: float, area: float, rho: float, kind: String) -> Dictionary:
	return {"pivot_b": pivot_b, "delta": delta, "cp_dist": cp_dist, "chord": 0.0, "area": area, "rho": rho, "kind": kind,
		"ar": 1.0, "cl_scale": 1.0, "cd_scale": 1.0, "flow_shift": 0.0, "flow_scale": 1.0}


static func _zero(r_0: Vector3, w_raw: Vector3) -> Dictionary:
	return {"F_0": Vector3.ZERO, "r_0": r_0, "K": 0.0, "N": 0.0, "alpha": 0.0, "CL": 0.0, "CD": 0.0, "W": 0.0, "q": 0.0,
		"hinge_torque": 0.0, "w_raw_b": w_raw}


## Force and moments of one foil element.
## st = {u, v, p, r, phi}; medium_0 = air/water velocity in frame 0; pt_vel_override = null or Vector3 (rudder wake).
static func compute(el: Dictionary, st: Dictionary, medium_0: Vector3, pt_vel_override: Variant = null) -> Dictionary:
	var phi: float = st.phi
	# 1. point of application in frame b -> frame 0
	var cx_b := -cos(el.delta)
	var cy_b := sin(el.delta)
	var pv: Vector3 = el.pivot_b
	var r_b := Vector3(pv.x + el.cp_dist * cx_b, pv.y + el.cp_dist * cy_b, pv.z)
	var r_0 := P4Math.body_to_level(r_b, phi)
	# 2. local velocity of the point (v_0 + omega x r_0)
	var v_pt: Vector3
	if pt_vel_override != null:
		v_pt = pt_vel_override
	else:
		v_pt = Vector3(st.u - st.r * r_0.y, st.v + st.r * r_0.x - st.p * r_0.z, st.p * r_0.y)
	# 3. relative flow -> frame b, plus Gentry shift / scale; W is 2D (in the sail / foil plane)
	var w_raw := P4Math.level_to_body(medium_0 - v_pt, phi)
	var s: float = el.flow_shift
	var sc: float = el.flow_scale
	var wx := (w_raw.x * cos(s) - w_raw.y * sin(s)) * sc
	var wy := (w_raw.x * sin(s) + w_raw.y * cos(s)) * sc
	var w2 := wx * wx + wy * wy
	if w2 < 1e-8 or el.area <= 0.0:
		return _zero(r_0, w_raw)
	var w := sqrt(w2)
	var hx := wx / w
	var hy := wy / w
	# 4. angle of attack in [-PI, PI]
	var alpha := atan2(cx_b * hy - cy_b * hx, cx_b * hx + cy_b * hy)
	var raw := coeffs(el.kind, absf(alpha), el.ar)
	var cl: float = (1.0 if alpha >= 0.0 else -1.0) * raw.cl * el.cl_scale
	var cd: float = maxf(0.0, raw.cd) * el.cd_scale
	# sails: centre of pressure moves along the chord with alpha
	var cp_dist: float = el.cp_dist
	if raw.xcp >= 0.0 and el.chord > 0.0:
		cp_dist = raw.xcp * el.chord
		r_b = Vector3(pv.x + cp_dist * cx_b, pv.y + cp_dist * cy_b, pv.z)
		r_0 = P4Math.body_to_level(r_b, phi)
	# 5. force in frame b (drag along w_hat, lift along (-hy, hx)) -> frame 0; moments from r_0 x F_0
	var q: float = 0.5 * el.rho * w2 * el.area
	var fx_b: float = q * (cd * hx - cl * hy)
	var fy_b: float = q * (cd * hy + cl * hx)
	var f_0 := P4Math.body_to_level(Vector3(fx_b, fy_b, 0.0), phi)
	return {
		"F_0": f_0, "r_0": r_0,
		"K": r_0.y * f_0.z - r_0.z * f_0.y,
		"N": r_0.x * f_0.y - r_0.y * f_0.x,
		"alpha": alpha, "CL": cl, "CD": cd, "W": w, "q": 0.5 * el.rho * w2,
		"hinge_torque": cp_dist * (fx_b * sin(el.delta) + fy_b * cos(el.delta)),
		"w_raw_b": w_raw,
	}
