class_name BoatPhysics4
extends RefCounted
## Game bridge for the 4-DOF lelievlet physics (P4Solver) in the Godot world. Port of src/core/boat4.js (web).
## The solver works in SNAME axes; this class converts:
##   Godot world: +X = east, +Y = up, -Z = north.   SNAME world: X = north = -z_godot, Y = east = x_godot.
##   yaw (Godot, 0 = bow east, +PI/2 = bow north) = PI/2 - psi (SNAME, 0 = north, +PI/2 = east).
##   v and r flip sign (Godot: + = port / turning port; SNAME: + = starboard / bow to SB). phi: + = SB down in both.
## Surge, sway, yaw and roll come from the solver; heave and pitch follow the waves (bow/stern water height).
## Use: main.gd with the command-line flag --phys4 (see README). copy_to(phys) writes the pose into the existing
## BoatPhysics, so camera, HUD, compass and rendering keep working unchanged.

const BOW_X := 2.2      # m, bow / stern sample points for heave and pitch
const STERN_X := -2.2
const REST_Y := 0.04    # m, same rest height as BoatPhysics

var solver := P4Solver.new()
var ctl_map := P4Ctl.new()
var last: Dictionary = {}
var pos := Vector3(0.0, REST_Y, 0.0)
var pitch := 0.0
var on_land := false
var fleet: Array = []   # other boats, Array of {x, z, yaw} in Godot world (optional)


func reset_state(start_x: float, start_z: float, compass_heading: float) -> void:
	solver = P4Solver.new({"X": -start_z, "Y": start_x, "psi": compass_heading})
	ctl_map = P4Ctl.new()
	last = {}
	pos = Vector3(start_x, REST_Y, start_z)
	pitch = 0.0


var yaw: float:
	get:
		return PI * 0.5 - solver.psi


## Same shape as BoatPhysics.step(): returns {apparent, awa, gust, speed, vx}.
func step(input: Dictionary, env: EnvState, lake: LakeData, dt: float) -> Dictionary:
	var t := env.sim_time
	var gx := solver.Y
	var gz := -solver.X
	# true wind at the boat (gusts + direction noise from EnvState), Godot xz -> SNAME
	var gust := env.gust_at(gx, gz, t)
	var wdir := env.wind_vec_at(gx, gz, t)
	var ws := env.wind_speed * gust
	var e := {"wind_x": -wdir.y * ws, "wind_y": wdir.x * ws, "ext": null, "fleet": _fleet_sname()}

	# shore: same spring + damper as BoatPhysics (landSDF), as an external force in frame 0
	on_land = false
	if lake != null:
		var sdf := lake.land_sdf(gx, gz)
		if sdf > -2.2:
			on_land = true
			var grad := lake.land_grad(gx, gz)
			var vw := _world_velocity()
			var push := 2600.0 * (sdf + 2.2)
			var fx_g := -grad.x * push - 900.0 * vw.x
			var fz_g := -grad.y * push - 900.0 * vw.z
			var f0 := P4Math.world_to_level(-fz_g, fx_g, solver.psi)
			e.ext = {"x": clampf(f0.x, -8000.0, 8000.0), "y": clampf(f0.y, -8000.0, 8000.0), "N": 0.0}

	var ctl := ctl_map.game_controls({
		"rudder": float(input.get("rudder", 0.0)), "sheet": float(input.get("sheet", 0.45)),
		"jib_sheet": float(input.get("jib_sheet", 0.45)), "jib_mode": str(input.get("jib_mode", "normal")),
		"board": float(input.get("board", 1.0)),
	}, solver.phi, last, dt)
	last = solver.advance(ctl, e, dt)

	# heave and pitch from the waves
	gx = solver.Y
	gz = -solver.X
	var fwd := Vector3(cos(yaw), 0.0, -sin(yaw))
	var hb := env.water_height(gx + fwd.x * BOW_X, gz + fwd.z * BOW_X, t)
	var hs := env.water_height(gx + fwd.x * STERN_X, gz + fwd.z * STERN_X, t)
	pos = Vector3(gx, 0.5 * (hb + hs) + REST_Y, gz)
	pitch = atan2(hb - hs, BOW_X - STERN_X)

	if last.is_empty():
		return {"apparent": 0.0, "awa": 0.0, "gust": gust, "speed": 0.0, "vx": 0.0}
	var awa: float = last.apparent_angle
	return {"apparent": last.apparent_speed, "awa": awa, "gust": gust, "speed": last.speed_over_water, "vx": solver.u}


func _world_velocity() -> Vector3:
	var w := P4Math.level_to_world(solver.u, solver.v, solver.psi)  # SNAME (north, east)
	return Vector3(w.y, 0.0, -w.x)


func _fleet_sname() -> Array:
	var out: Array = []
	for b in fleet:
		out.append({"X": -float(b.z), "Y": float(b.x), "psi": PI * 0.5 - float(b.yaw)})
	return out


## Writes pose and outputs into the existing BoatPhysics (Godot conventions), so rendering, HUD and compass work.
## copy_sails = false keeps boom/jib from BoatPhysics' cloth sails, so spars and cloth stay together on screen.
func copy_to(phys: BoatPhysics, copy_sails: bool = false) -> void:
	phys.pos = pos
	phys.yaw = yaw
	phys.pitch = pitch
	phys.phi = solver.phi
	phys.u = solver.u
	phys.v = -solver.v
	phys.r = -solver.r
	phys.p_roll = solver.p
	phys.vy = 0.0
	phys.q_pitch = 0.0
	phys.on_land = on_land
	if last.is_empty():
		return
	var w: Vector3 = Vector3(last.apparent_speed * -cos(last.apparent_angle), 0.0, last.apparent_speed * -sin(last.apparent_angle))
	phys.fa = w.x
	phys.fr = w.z
	if copy_sails:
		phys.boom = solver.sail.delta_main
		phys.jib = solver.sail.delta_jib
		phys.side = signf(solver.sail.delta_main) if solver.sail.delta_main != 0.0 else 1.0
	phys.heel = -solver.phi
	phys.aoa = last.alpha_main
	phys.jaoa = last.alpha_jib
	phys.main_f = last.main_f
	phys.jib_f = last.jib_f
	phys.sail_force = last.main_f + last.jib_f
	phys.leeway = atan2(solver.v, maxf(0.05, absf(solver.u)))
	phys.ce = last.x_ce
	phys.clr = last.x_clr
	phys.board_load = absf(last.alpha_board) / deg_to_rad(15.0)
	phys.flooded = last.is_flooding
