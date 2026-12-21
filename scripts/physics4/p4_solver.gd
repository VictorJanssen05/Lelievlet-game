class_name P4Solver
extends RefCounted
## 4-DOF physics (port of src/physics/solver.js): sums all forces and moments, integrates
## (X, Y, psi, phi, u, v, p, r) with classic RK4 at a fixed DT = 1/120 s, and the sail hinges with semi-implicit
## Euler. One P4Solver = one boat. All values are SNAME (see p4_math.gd); P4Boat4DOF converts to Godot axes.
##
## controls = {tiller (rad, + = tiller to SB), main_sheet_max (rad), jib_sheet_max (rad), jib_mode, board_depth 0..1,
##             roughness 0..1 (default 0.25), crew (Array of {mass, x, y, z}, default P4Const.default_crew())}
## env      = {wind_x, wind_y (true wind at 10 m, SNAME world, velocity towards), ext = {x, y, N} or null,
##             fleet = Array of {X, Y, psi} or empty}

const DT := 1.0 / 120.0
const MAX_FRAME := 0.05
static var RUDDER_STALL := deg_to_rad(18.0)

var X := 0.0
var Y := 0.0
var psi := 0.0
var phi := 0.0
var u := 0.0
var v := 0.0
var p := 0.0
var r := 0.0
var sail: Dictionary = P4Sails.create_state()
var acc := 0.0
var dt_fixed := DT                    # fixed step; AI boats use a coarser one (cheaper, still stable)
var time := 0.0
var diag: Dictionary = {}


func _init(init: Dictionary = {}) -> void:
	for k in init:
		set(k, init[k])


func to_array() -> PackedFloat64Array:
	return PackedFloat64Array([X, Y, psi, phi, u, v, p, r])


## Forces and moments for one state s = [X, Y, psi, phi, u, v, p, r].
static func forces(s: PackedFloat64Array, sail_state: Dictionary, ctl: Dictionary, env: Dictionary, crew: Array) -> Dictionary:
	var st := {"u": s[4], "v": s[5], "p": s[6], "r": s[7], "phi": s[3]}
	var wx: float = env.wind_x
	var wy: float = env.wind_y
	var fleet: Variant = null
	var others: Array = env.get("fleet", [])
	if not others.is_empty():
		fleet = P4Fleet.apply(wx, wy, s[0], s[1], s[2], others)
		wx = fleet.x
		wy = fleet.y
	var w2 := P4Math.world_to_level(wx, wy, s[2])
	var hull := P4Hull.compute(st, {"board_depth": ctl.board_depth, "tiller": ctl.tiller, "roughness": ctl.get("roughness", 0.25)})
	var sails := P4Sails.compute(st, sail_state, ctl.get("jib_mode", "auto"), Vector3(w2.x, w2.y, 0.0))
	var roll := P4Stab.roll_moments(st.phi, st.p, crew)
	var ext: Variant = env.get("ext", null)
	var fx: float = hull.lon.Fx_hull
	var fy := 0.0
	var k: float = roll.K
	var n := 0.0
	if ext != null:
		fx += ext.x
		fy += ext.y
		n += ext.N
	var elements: Array = hull.strips.duplicate()
	elements.append_array([hull.centerboard, hull.rudder, sails.main_low, sails.main_high, sails.jib])
	for e in elements:
		var f: Vector3 = e.F_0
		fx += f.x
		fy += f.y
		k += e.K
		n += e.N
	return {"st": st, "hull": hull, "sails": sails, "roll": roll, "sum_fx": fx, "sum_fy": fy, "sum_k": k, "sum_n": n, "fleet": fleet}


static func derivs(s: PackedFloat64Array, f: Dictionary, mp: Dictionary) -> PackedFloat64Array:
	var ps := s[2]
	var uu := s[4]
	var vv := s[5]
	var rr := s[7]
	var m_u: float = mp.m_total + mp.m11
	var m_v: float = mp.m_total + mp.m22
	var j_x: float = mp.I_xx + mp.I_44
	var j_z: float = mp.I_zz + mp.I_66
	return PackedFloat64Array([
		uu * cos(ps) - vv * sin(ps),                       # dX/dt
		uu * sin(ps) + vv * cos(ps),                       # dY/dt
		rr,                                                # dpsi/dt
		s[6],                                              # dphi/dt
		(f.sum_fx + m_v * vv * rr) / m_u,                  # du/dt (Coriolis / Munk)
		(f.sum_fy - m_u * uu * rr) / m_v,                  # dv/dt
		f.sum_k / j_x,                                     # dp/dt
		(f.sum_n - (mp.m22 - mp.m11) * uu * vv) / j_z,     # dr/dt (+ Munk moment)
	])


static func _add(a: PackedFloat64Array, b: PackedFloat64Array, h: float) -> PackedFloat64Array:
	var out := a.duplicate()
	for i in out.size():
		out[i] += h * b[i]
	return out


## One hinge, semi-implicit Euler, limited by its sheet. Returns the angular velocity at impact (0 = none).
static func hinge(ss: Dictionary, which: String, tau: float, inertia: float, max_angle: float, dt: float) -> float:
	var dk := "delta_main" if which == "main" else "delta_jib"
	var wk := "omega_main" if which == "main" else "omega_jib"
	ss[wk] += tau / inertia * dt
	ss[dk] += ss[wk] * dt
	var impact := 0.0
	if absf(ss[dk]) > max_angle:
		var sgn := signf(ss[dk])
		ss[dk] = sgn * max_angle
		if ss[wk] * sgn > 0.0:
			impact = ss[wk]
			ss[wk] = 0.0
	return impact


## One fixed step.
func step_fixed(ctl: Dictionary, env: Dictionary, dt: float = DT) -> Dictionary:
	var crew: Array = ctl.get("crew", P4Const.default_crew())
	var mp := P4Const.mass_properties(crew)
	var s0 := to_array()
	var f1 := forces(s0, sail, ctl, env, crew)
	var k1 := derivs(s0, f1, mp)
	var s1 := _add(s0, k1, 0.5 * dt)
	var k2 := derivs(s1, forces(s1, sail, ctl, env, crew), mp)
	var s2 := _add(s0, k2, 0.5 * dt)
	var k3 := derivs(s2, forces(s2, sail, ctl, env, crew), mp)
	var s3 := _add(s0, k3, dt)
	var k4 := derivs(s3, forces(s3, sail, ctl, env, crew), mp)
	var s := s0.duplicate()
	for i in s.size():
		s[i] += dt / 6.0 * (k1[i] + 2.0 * k2[i] + 2.0 * k3[i] + k4[i])
	X = s[0]; Y = s[1]; psi = P4Math.normalize_angle(s[2]); phi = s[3]
	u = s[4]; v = s[5]; p = s[6]; r = s[7]

	# sail hinges with the torques from the start of the step
	var j_x: float = mp.I_xx + mp.I_44
	var j_z: float = mp.I_zz + mp.I_66
	var main_max := clampf(ctl.main_sheet_max, 0.0, P4Sails.MAIN_MAX)
	var impact := hinge(sail, "main", f1.sails.tau_main, P4Const.I_BOOM, main_max, dt)
	var gybe := false
	if impact != 0.0:
		var g := P4Sails.gybe_impact(impact, signf(impact), j_x, j_z)
		p += g.dp
		r += g.dr
		gybe = g.gybe_event
	var mode: String = ctl.get("jib_mode", "auto")
	if mode == "auto":
		hinge(sail, "jib", f1.sails.tau_jib, P4Const.I_JIB_PIVOT, clampf(ctl.jib_sheet_max, 0.0, P4Sails.MAIN_MAX), dt)
	else:
		sail.delta_jib = f1.sails.delta_jib
		sail.omega_jib = 0.0
	time += dt
	diag = diagnostics(f1, crew, gybe)
	return diag


static func _centre(list: Array, fallback: float) -> float:
	var w := 0.0
	var m := 0.0
	for e in list:
		var a := absf(e.F_0.y)
		w += a
		m += a * e.r_0.x
	return m / w if w > 1e-6 else fallback


func diagnostics(f: Dictionary, crew: Array, gybe: bool) -> Dictionary:
	var sl: Dictionary = f.sails
	var h: Dictionary = f.hull
	var x_ce := _centre([sl.main_low, sl.main_high, sl.jib], P4Const.MAIN_X_TACK)
	var lat: Array = [h.centerboard, h.rudder]
	lat.append_array(h.strips)
	var x_clr := _centre(lat, P4Const.CB_X)
	var sow := sqrt(u * u + v * v)
	var crew_mass := 0.0
	for c in crew:
		crew_mass += c.mass
	var wa: Vector3 = sl.main_low1.w_raw_b
	var ra: float = h.rudder.alpha
	var ml: Vector3 = sl.main_low.F_0
	var mh: Vector3 = sl.main_high.F_0
	var jf: Vector3 = sl.jib.F_0
	var fl: Variant = f.fleet
	return {
		"time": time, "u": u, "v": v, "speed_over_water": sow, "heel_deg": rad_to_deg(phi),
		"leeway_angle": atan2(v, u) if sow > 0.05 else 0.0,
		"x_ce": x_ce, "x_clr": x_clr, "lead": x_ce - x_clr,
		"x_pivot": clampf(-v / r, -4.0, 4.0) if absf(r) > 0.02 else null,
		"apparent_speed": sqrt(wa.x * wa.x + wa.y * wa.y), "apparent_angle": sl.gamma_aw,
		"alpha_main": sl.main_low.alpha, "alpha_main_high": sl.main_high.alpha, "alpha_jib": sl.jib.alpha,
		"alpha_rudder": ra, "alpha_board": h.centerboard.alpha,
		"rudder_stalled": absf(ra) > RUDDER_STALL and absf(ra) < PI - RUDDER_STALL,
		"header_deg": sl.header_deg, "upwash_deg": sl.upwash_deg, "dumping_factor": sl.dumping_factor, "blanket_factor": sl.blanket_factor,
		"telltales": sl.telltales, "is_by_the_lee": sl.is_by_the_lee, "gybe_event": gybe,
		"is_flooding": P4Stab.flooding(phi, crew_mass).is_flooding,
		"delta_main": sail.delta_main, "delta_jib": sail.delta_jib,
		"main_f": Vector2(ml.x + mh.x, ml.y + mh.y).length(), "jib_f": Vector2(jf.x, jf.y).length(),
		"sum_fx": f.sum_fx, "sum_fy": f.sum_fy, "sum_k": f.sum_k, "sum_n": f.sum_n,
		"fleet_scale": fl.speed_scale if fl != null else 1.0,
		"fleet_shift_deg": rad_to_deg(fl.angle_shift) if fl != null else 0.0,
		"fleet_zone": fl.zone if fl != null else "",
	}


## Advance by a frame time with a fixed-step accumulator (frame delta clamped to 0.05 s).
func advance(ctl: Dictionary, env: Dictionary, frame_dt: float) -> Dictionary:
	acc += clampf(frame_dt, 0.0, MAX_FRAME)
	var gybe := false
	while acc >= dt_fixed:
		acc -= dt_fixed
		gybe = step_fixed(ctl, env, dt_fixed).gybe_event or gybe
	if not diag.is_empty():
		diag.gybe_event = gybe
	return diag
