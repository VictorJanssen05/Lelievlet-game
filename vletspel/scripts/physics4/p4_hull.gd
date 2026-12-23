class_name P4Hull
extends RefCounted
## 4-DOF physics (port of src/physics/hull.js): longitudinal resistance, 7 hull strips + skeg, centreboard and
## rudder (wake + flow straightening). Lateral forces all go through P4Foil.compute.

const STRIP_X0 := -2.35
const STRIP_DX := 0.67
const STRIP_N := 7


## u surge (m/s), phi heel (rad), roughness 0..1
static func longitudinal(u: float, phi: float, roughness: float) -> Dictionary:
	var cf := 0.0075 + 0.0055 * clampf(roughness, 0.0, 1.0)
	var s_wet := 7.8 + 1.2 * sin(absf(phi))
	var r_fric := 0.5 * P4Const.RHO_WATER * cf * s_wet * u * absf(u)
	var r_wave := signf(u) * 260.0 * pow(minf(absf(u) / P4Const.V_HULL_MAX, 2.0), 4.5)
	var r_heel := signf(u) * 0.5 * P4Const.RHO_WATER * 0.025 * s_wet * pow(sin(phi), 2) * u * absf(u)
	return {"Fx_hull": -(r_fric + r_wave + r_heel), "R_fric": r_fric, "R_wave": r_wave, "R_heel": r_heel, "S_wet": s_wet, "Cf": cf}


static func strip_elements(phi: float) -> Array:
	var y_hull := 0.22 * sin(phi)  # asymmetric bilge offset
	var out: Array = []
	for i in STRIP_N:
		var x := STRIP_X0 + STRIP_DX * (i + 0.5)
		var area := 0.28 if i < 2 else 0.22  # aft 2 = skeg
		out.append(P4Foil.element(Vector3(x, y_hull, 0.18), 0.0, 0.0, area, P4Const.RHO_WATER, "hull"))
	return out


## board_depth 0 = up .. 1 = down
static func centerboard(board_depth: float, phi: float) -> Dictionary:
	var d_sub := (P4Const.DRAFT_BOARD_DOWN - P4Const.DRAFT_BOARD_UP) * clampf(board_depth, 0.0, 1.0)
	var d_eff := d_sub * maxf(0.25, cos(phi))
	var a_cb := d_sub * P4Const.BOARD_CHORD
	var ar_eff := maxf(0.15, d_eff * d_eff / maxf(1e-4, a_cb))
	var el := P4Foil.element(Vector3(P4Const.CB_X, 0.0, P4Const.CB_Z_TOP + 0.5 * d_sub), 0.0, 0.0, a_cb, P4Const.RHO_WATER, "board")
	el.ar = ar_eff
	return {"el": el, "d_sub": d_sub, "d_eff": d_eff, "A_CB": a_cb, "AR_eff": ar_eff}


## tiller angle rad, + = tiller to SB
static func rudder_element(tiller: float) -> Dictionary:
	var delta := clampf(-tiller, -deg_to_rad(35.0), deg_to_rad(35.0))
	var el := P4Foil.element(Vector3(P4Const.RUDDER_X, 0.0, P4Const.RUDDER_Z), delta, 0.0, P4Const.RUDDER_AREA, P4Const.RHO_WATER, "rudder")
	el.ar = P4Const.RUDDER_AR
	return el


static func rudder_pt_vel(st: Dictionary) -> Vector3:
	return Vector3(0.88 * st.u, 0.80 * (st.v + st.r * P4Const.RUDDER_X) - st.p * P4Const.RUDDER_Z, 0.0)


## input = {board_depth, tiller, roughness}
static func compute(st: Dictionary, input: Dictionary) -> Dictionary:
	var lon := longitudinal(st.u, st.phi, input.roughness)
	var strips: Array = []
	for el in strip_elements(st.phi):
		strips.append(P4Foil.compute(el, st, Vector3.ZERO))
	var board := centerboard(input.board_depth, st.phi)
	var cb := P4Foil.compute(board.el, st, Vector3.ZERO)
	var rud := P4Foil.compute(rudder_element(input.tiller), st, Vector3.ZERO, rudder_pt_vel(st))
	return {"lon": lon, "strips": strips, "centerboard": cb, "rudder": rud, "board": board}
