extends SceneTree
## godot --headless -s tests/test_rib_golven.gd
var fouten := 0


func check(ok: bool, wat: String) -> void:
	print("[PASS] " if ok else "[FAIL] ", wat)
	if not ok:
		fouten += 1


func _initialize() -> void:
	run.call_deferred()


func run() -> void:
	var model := RibBuilder.new().build()
	var types := {}
	for m in model.find_children("*", "MeshInstance3D", true, false):
		if m.material_override is ShaderMaterial:
			types[m.material_override.get_shader_parameter("finish")] = true
	var buis := model.get_child(0) as MeshInstance3D
	var uv: PackedVector2Array = buis.mesh.surface_get_arrays(0)[Mesh.ARRAY_TEX_UV]
	check(types.size() == 5 and uv.size() > 0, "Vijf materiaalafwerkingen en doorlopende buiscoördinaten")
	model.free()
	var env := EnvState.new()
	env.wind_speed = 0.0
	env.rebuild_waves()
	var rib := RibPhysics.new()
	rib.reset_state(0, 0, PI / 2.0, 0.1)
	var dt := 1.0 / 60.0
	for i in 360:
		rib.step(env, null, dt)
		env.sim_time += dt
	var druk := 0.0
	for m in rib.drukken():
		druk += m
	check(absf(druk - RibPhysics.MASS / RibPhysics.RHO) < 0.01, "Druk in rust komt overeen met het gewicht (%.1f kg)" % (druk * 1000.0))
	var veld := BoatWaves.new()
	root.add_child(veld)
	veld.setup(64)
	var t := 0.0
	var stil := Vector2(rib.pos.x, rib.pos.z)
	veld.update(t, stil, [{"id": "self", "p": stil, "vel": Vector2.ZERO, "soort": "rib"}])
	check(absf(veld.height_at(stil + Vector2(0, 2), t)) < 0.002, "Geen hekgolf bij stilstand")
	var boeg := rib.golfstart(Vector2.RIGHT).x - rib.pos.x
	check(boeg > 0.0 and boeg <= RibPhysics.LENGTH * 0.5 + RibPhysics.CG_AFT + 0.001, "Boeggolf begint binnen de RIB (%.2f m)" % boeg)
	check(rib.golfstart(Vector2.LEFT).x < rib.pos.x, "Achteruit begint de golf aan de spiegel")
	rib.throttle = 1.0
	rib.trim = 0.5
	for i in 540:
		rib.step(env, null, dt)
		env.sim_time += dt
		t += dt
		var v := Vector2(rib.vel.x, rib.vel.z)
		veld.update(t, Vector2(rib.pos.x, rib.pos.z), [{"id": "self", "p": Vector2(rib.pos.x, rib.pos.z), "vel": v, "soort": "rib"}])
	var dir := Vector2(rib.vel.x, rib.vel.z).normalized()
	var p := Vector2(rib.pos.x, rib.pos.z)
	var begin := (rib.golfstart(dir) - p).dot(dir)
	check(rib.speed > 7.0 and begin < boeg, "Nat oppervlak schuift naar achter in planee (%.2f m bij %.1f m/s)" % [begin, rib.speed])
	var piek := 0.0
	for i in 45:
		var punt := p - dir * 7.0 + dir.orthogonal() * (i * 0.1)
		piek = maxf(piek, absf(veld.height_at(punt, t)))
	check(piek > 0.05 and piek < 0.3, "Berekende golf op 7 m achter de RIB (%.2f cm)" % (100.0 * piek))
	check(BoegGolf.helling(14.0) < BoegGolf.helling(6.0), "Smallere V boven de kritische snelheid")
	rib.pos.y = 5.0
	rib.step(env, null, dt)
	check(rib.airborne and GolfSporen.op_water(rib.drukken()) == 0.0 and rib.thrust == 0, "Geen nieuwe druk of schroefstuwkracht in de lucht")
	quit(1 if fouten else 0)
