class_name P4Ctl
extends RefCounted
## 4-DOF physics (port of src/physics/controls.js): the game's controls -> solver controls.
##   rudder -1..1 (+ = turn to SB)  -> tiller = -rudder * 0.6 rad (full rudder ~34 deg)
##   sheet 0..1                     -> main may go out to 0.08 + 1.4 * sheet rad (max 1.45)
##   jib_sheet 0..1                 -> jib may go out to 0.10 + 1.1 * jib_sheet rad
##   jib_mode "normal" = free on its sheet, "los" = let fly, "bak" = held to windward (side fixed when it starts)
##   crew: moves to windward by itself as the boat heels (0.6 m/s, at most 0.6 m off the centreline)

var crew_y := 0.0
var bak := ""


## input = {rudder, sheet, jib_sheet, jib_mode, board}; last = last diagnostics (or empty).
func game_controls(input: Dictionary, phi: float, last: Dictionary, dt: float) -> Dictionary:
	var mode: String = input.get("jib_mode", "normal")
	var jib_mode := "auto"
	var jib_max: float = 0.1 + float(input.get("jib_sheet", 0.4)) * 1.1
	var has_last := not last.is_empty()
	if mode == "los":
		jib_max = P4Sails.MAIN_MAX
	if mode == "bak":
		if bak == "":
			bak = "backed_bb" if has_last and last.apparent_angle < 0.0 else "backed_sb"
		jib_mode = bak
	else:
		bak = ""
	var wind_side := 1.0
	if has_last and signf(last.apparent_angle) != 0.0:
		wind_side = signf(last.apparent_angle)
	var lean := maxf(0.0, -phi * wind_side)
	var target := wind_side * 0.6 * clampf(lean / 0.21, 0.0, 1.0)
	crew_y += clampf(target - crew_y, -0.6 * dt, 0.6 * dt)
	var crew: Array = []
	for c in P4Const.default_crew():
		c.y = crew_y
		crew.append(c)
	return {
		"tiller": -float(input.rudder) * 0.6,
		"main_sheet_max": minf(P4Sails.MAIN_MAX, 0.08 + float(input.sheet) * 1.4),
		"jib_sheet_max": jib_max, "jib_mode": jib_mode, "board_depth": float(input.get("board", 1.0)),
		"crew": crew,
	}
