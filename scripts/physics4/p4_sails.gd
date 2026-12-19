class_name P4Sails
extends RefCounted
## 4-DOF physics (port of src/physics/sails.js): wind gradient, mainsail in two strips (boom + gaff with twist),
## jib, boom moment (gravity, damping, leech gybe torque), by-the-lee / gybe impulse, blanketing, jib modes and the
## 2-pass Gentry coupling. Hinge integration lives in p4_solver.gd.
## Jib modes: "auto" | "hoisted_none" | "backed_bb" | "backed_sb" | "whisker_bb" | "whisker_sb".

const MAIN_MAX := 1.45     # rad, boom fully out
const K_GYBE := 9.0        # leech gybe torque scale (schatting/tuning, see DECISIONS.md)
const K_GYBE_ROLL := 1.0
const K_GYBE_YAW := 0.5
const GYBE_OMEGA := 1.2    # rad/s: boom hitting the sheet faster than this = gybe impulse
static var JIB_FIXED := {"backed_bb": -deg_to_rad(35.0), "backed_sb": deg_to_rad(35.0), "whisker_bb": -deg_to_rad(75.0), "whisker_sb": deg_to_rad(75.0)}


static func create_state() -> Dictionary:
	return {"delta_main": 0.0, "omega_main": 0.0, "delta_jib": 0.0, "omega_jib": 0.0}


## wind gradient: 1 at 10 m
static func wind_factor(z_0: float) -> float:
	return pow(maxf(0.5, -z_0) / 10.0, 0.14)


static func _wind_at(pivot_b: Vector3, phi: float, wind_0: Vector3) -> Vector3:
	var f := wind_factor(P4Math.body_to_level(pivot_b, phi).z)
	return Vector3(wind_0.x * f, wind_0.y * f, 0.0)


static func telltale(alpha: float) -> String:
	var a := absf(rad_to_deg(alpha))
	return "luffing" if a < 6.0 else ("ok" if a <= 19.0 else "stalled")


static func jib_delta(ss: Dictionary, mode: String) -> float:
	return JIB_FIXED[mode] if JIB_FIXED.has(mode) else ss.delta_jib


static func _sail_el(pivot: Vector3, delta: float, chord: float, area: float, kind: String, shift: float, scale: float) -> Dictionary:
	var el := P4Foil.element(pivot, delta, 0.25 * chord, area, P4Const.RHO_AIR, kind)
	el.chord = chord
	el.flow_shift = shift
	el.flow_scale = scale
	return el


## All sail forces. st = {u, v, p, r, phi}, ss = sail state, mode = jib mode, wind_0 = true wind at 10 m, frame 0.
static func compute(st: Dictionary, ss: Dictionary, mode: String, wind_0: Vector3) -> Dictionary:
	var phi: float = st.phi
	var d_main: float = ss.delta_main
	var d_jib := jib_delta(ss, mode)
	var boom_side := signf(d_main)
	if boom_side == 0.0:
		boom_side = 1.0
	var twist := deg_to_rad(6.0 + 14.0 * (absf(d_main) / MAIN_MAX))
	var low_p := Vector3(P4Const.MAIN_X_TACK, 0.0, P4Const.MAIN_LOW_ZB)
	var high_p := Vector3(P4Const.MAIN_X_TACK, 0.0, P4Const.MAIN_HIGH_ZB)
	var jib_p := Vector3(P4Const.JIB_X_TACK, 0.0, P4Const.JIB_ZB)
	var jib_area := 0.0 if mode == "hoisted_none" else P4Const.AREA_JIB
	var w_low := _wind_at(low_p, phi, wind_0)
	var w_high := _wind_at(high_p, phi, wind_0)
	var w_jib := _wind_at(jib_p, phi, wind_0)

	# pass 1: undisturbed
	var main_low1 := P4Foil.compute(_sail_el(low_p, d_main, P4Const.MAIN_LOW_CHORD, P4Const.MAIN_LOW_AREA, "main", 0.0, 1.0), st, w_low)
	var jib1 := P4Foil.compute(_sail_el(jib_p, d_jib, P4Const.JIB_CHORD, jib_area, "jib", 0.0, 1.0), st, w_jib)
	var w_raw: Vector3 = main_low1.w_raw_b
	var gamma := atan2(-w_raw.y, -w_raw.x)  # apparent wind FROM, frame b: 0 = ahead, + = from SB
	var abs_g := absf(gamma)

	# by the lee / gybe
	var by_lee := PI - abs_g
	var is_by_lee := absf(d_main) > deg_to_rad(15.0) and gamma * boom_side > 0.0 and by_lee < deg_to_rad(50.0) and by_lee > deg_to_rad(8.0)
	var gybe_thr := deg_to_rad(12.0 + 6.0 * (1.0 - absf(d_main) / MAIN_MAX))

	# Gentry coupling (only with a jib on the same side as the main)
	var same_side := d_main * d_jib > 0.0
	var gentry := mode != "hoisted_none" and same_side
	var header := 0.0
	var upwash := 0.0
	var dumping := 1.0
	var slot_on := 0.0
	var sheet_ratio := 1.0
	var main_stalled1 := absf(main_low1.alpha) > deg_to_rad(20.0)
	var blanket := 1.0
	if same_side and abs_g > deg_to_rad(125.0):
		blanket = 1.0 - 0.62 * P4Math.smoothstep_rev(deg_to_rad(125.0), deg_to_rad(165.0), abs_g)
	if gentry:
		slot_on = P4Math.smoothstep_rev(deg_to_rad(115.0), deg_to_rad(85.0), abs_g)
		sheet_ratio = clampf((absf(d_main) - absf(d_jib) + deg_to_rad(15.0)) / deg_to_rad(20.0), 0.5, 1.5)
		header = deg_to_rad(clampf(4.5 * absf(jib1.CL) * P4Const.OVERLAP_FACTOR * slot_on * sheet_ratio, 0.0, 8.0))
		upwash = deg_to_rad(clampf(3.5 * absf(main_low1.CL) * P4Const.OVERLAP_FACTOR * slot_on, 0.0, 6.0))
		dumping = 1.0 + 0.16 * maxf(0.0, absf(main_low1.CL) / 1.25) * P4Const.OVERLAP_FACTOR * slot_on * (0.35 if main_stalled1 else 1.0)

	# pass 2: with the interaction
	var main_low := main_low1
	if gentry:
		main_low = P4Foil.compute(_sail_el(low_p, d_main, P4Const.MAIN_LOW_CHORD, P4Const.MAIN_LOW_AREA, "main", boom_side * header, 1.0), st, w_low)
	var main_high := P4Foil.compute(_sail_el(high_p, d_main + boom_side * twist, P4Const.MAIN_HIGH_CHORD, P4Const.MAIN_HIGH_AREA, "main",
		boom_side * 0.5 * header if gentry else 0.0, 1.0), st, w_high)
	var jib_scale := dumping * blanket
	var jib := jib1
	if gentry or jib_scale != 1.0:
		jib = P4Foil.compute(_sail_el(jib_p, d_jib, P4Const.JIB_CHORD, jib_area, "jib", -boom_side * upwash if gentry else 0.0, jib_scale), st, w_jib)

	# boom moment
	var om: float = ss.omega_main
	var tau_grav := P4Const.M_BOOM_GAFF * P4Const.G * P4Const.L_BOOM_CG * sin(phi) * cos(d_main)
	var tau_damp := -18.0 * om - 12.0 * om * absf(om)
	var tau_leech := 0.0
	if is_by_lee and by_lee > gybe_thr:
		tau_leech = -boom_side * K_GYBE * main_high.q * P4Const.MAIN_HIGH_CHORD * minf(1.0, (by_lee - gybe_thr) / deg_to_rad(10.0))
	var tau_main: float = main_low.hinge_torque + main_high.hinge_torque + tau_grav + tau_damp + tau_leech
	var oj: float = ss.omega_jib
	var tau_jib: float = jib.hinge_torque - 1.5 * oj - 1.0 * oj * absf(oj) if mode == "auto" else 0.0

	return {
		"main_low": main_low, "main_high": main_high, "jib": jib, "main_low1": main_low1, "jib1": jib1,
		"delta_jib": d_jib, "twist": twist, "gamma_aw": gamma, "by_the_lee": by_lee, "is_by_the_lee": is_by_lee,
		"gybe_threshold": gybe_thr, "gentry_active": gentry, "slot_on": slot_on, "sheeting_ratio": sheet_ratio,
		"header_deg": rad_to_deg(header), "upwash_deg": rad_to_deg(upwash), "dumping_factor": dumping, "blanket_factor": blanket,
		"tau_grav": tau_grav, "tau_damp": tau_damp, "tau_leech_gybe": tau_leech, "tau_main": tau_main, "tau_jib": tau_jib,
		"telltales": {"main_low": telltale(main_low.alpha), "main_high": telltale(main_high.alpha),
			"jib": "none" if mode == "hoisted_none" else telltale(jib.alpha)},
	}


## Boom hits the main sheet fast: roll/yaw impulse (klapgijp).
static func gybe_impact(omega: float, side: float, j_x: float, j_z: float) -> Dictionary:
	if absf(omega) <= GYBE_OMEGA:
		return {"gybe_event": false, "dp": 0.0, "dr": 0.0}
	var j := P4Const.I_BOOM * absf(omega)
	return {"gybe_event": true, "dp": side * K_GYBE_ROLL * j / j_x, "dr": -side * K_GYBE_YAW * j / j_z}
