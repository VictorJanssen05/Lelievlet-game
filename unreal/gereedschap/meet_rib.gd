extends SceneTree
## Vaart met de RIB van het Godot-spel en bewaart elke halve seconde waar hij is, voor unreal/zeilkern/boten/test_rib.cpp.
##   godot --headless --path . --script res://unreal/gereedschap/meet_rib.gd

const UIT := "res://unreal/zeilkern/boten/rib_meting.json"


## Rechte oever bij x = -90.
class Wal extends LakeData:
	func land_sdf(x: float, _z: float) -> float:
		return -x - 90.0
	func land_grad(_x: float, _z: float) -> Vector2:
		return Vector2(-1.0, 0.0)


func _initialize() -> void:
	var env := EnvState.new()
	env.wind_from = deg_to_rad(225.0)
	env.wind_base_from = env.wind_from
	env.wind_speed = 6.0
	env.gust_enabled = false
	env.rebuild_waves()
	var rib := RibPhysics.new()
	rib.reset_state(0.0, 0.0, 0.0)
	rib.trim = 0.4
	rib.obstacles = [{"a": Vector2(-7.0, -40.0), "b": Vector2(-5.0, -40.0), "r": 0.3}]
	var lake := Wal.new()
	var rijen := []
	for i in 50 * 60:
		var t := i / 60.0
		rib.throttle = 0.0 if t < 1.0 else 1.0 if t < 30.0 else -1.0 if t < 36.0 else 0.6
		rib.steer = 1.0 if t > 9.0 and t < 12.0 else -0.6 if t > 15.0 and t < 19.0 else -1.0 if t > 38.0 and t < 41.0 else 0.0
		rib.trim = 1.0 if t > 20.0 and t < 26.0 else 0.4
		rib.step(env, lake, 1.0 / 60.0)
		env.sim_time += 1.0 / 60.0
		if i % 30 == 29:
			rijen.append([rib.pos.x, rib.pos.y, rib.pos.z, rib.vel.x, rib.vel.y, rib.vel.z, rib.basis.x.x, rib.basis.x.y, rib.basis.x.z, rib.basis.z.y, rib.thrust, rib.vent, rib.wet_frac, rib.hang, rib.impact_count])
	var f := FileAccess.open(UIT, FileAccess.WRITE)
	f.store_string("[" + ",\n".join(rijen.map(func(r): return JSON.stringify(r, "", true, true))) + "]\n")
	f.close()
	quit()
