extends SceneTree
## WP-1.3 — Headless test voor de 3D-uitlegpijlen (ExplainOverlays) en de Tactiekbord-camera.
## Draaien: godot --headless --path . --script res://tests/test_explain.gd
##
## 1. Pijlen kloppen met de echte 6-DOF physics (aan de wind, 4 Bft): ware wind, schijnbare wind = ware wind −
##    vaarsnelheid, zeilkracht trekt vooruit, zwaard duwt tegen de zijkracht van het zeil in, drift = verlijeren.
## 2. Roerkracht: roer naar stuurboord duwt de spiegel naar bakboord.
## 3. Pijlen bewegen live mee en zijn per laag aan/uit te zetten (X / F1–F6).
## 4. In de spelscène: overlay aanwezig, knop in de HUD, camera-stand "Tactiekbord" kijkt recht naar beneden.

const DT := 1.0 / 60.0
const WIND_FROM_DEG := 225.0

var _failures: int = 0
var _checks: int = 0


func _assert(cond: bool, msg: String) -> void:
	_checks += 1
	if cond:
		print("  [PASS] ", msg)
	else:
		print("  [FAIL] ", msg)
		_failures += 1


func _make() -> Dictionary:
	var env := EnvState.new()
	env.wind_from = deg_to_rad(WIND_FROM_DEG)
	env.wind_base_from = env.wind_from
	env.wind_speed = 6.2
	env.gust_enabled = false
	env.sim_time = 0.0
	env.rebuild_waves()
	var model := ModelData.new()
	model.load_from_file("res://data/lelievlet.json")
	var phys := BoatPhysics.new()
	phys.load_config("res://data/vlet_physics.json")
	phys.init_geometry(model)
	# Aan de wind over bakboord: wind ~55° van stuurboord-voren... boeg 55° van de wind af
	phys.reset_state(0.0, 0.0, deg_to_rad(WIND_FROM_DEG) - deg_to_rad(55.0))
	phys.u = 1.5
	return {"env": env, "phys": phys}


func _sail(ctx: Dictionary, secs: float, inp: Dictionary) -> void:
	var env: EnvState = ctx["env"]
	var phys: BoatPhysics = ctx["phys"]
	var n := int(secs / DT)
	for i in n:
		phys.step(inp, env, null, DT)
		env.sim_time += DT


func _input(rudder: float) -> Dictionary:
	return {"rudder": rudder, "sheet": 0.25, "jib_sheet": 0.25, "jib_mode": "normal", "board": 1.0,
		"piekeval": 0.55, "outhaul": 0.5, "jib_lead": 0.45, "crew_trim_x": 0.0, "crew_hike_z": 0.0,
		"crew_count": 2, "auto_hike": true, "bailing": false}


func _initialize() -> void:
	print("=== WP-1.3 ExplainOverlays & Tactiekbord ===")
	_test_physics_vectors()
	_test_rudder()
	_test_nodes()
	await _test_scene()
	print("=== %d/%d checks geslaagd ===" % [_checks - _failures, _checks])
	quit(1 if _failures > 0 else 0)


func _test_physics_vectors() -> void:
	print("-- Pijlen volgen de 6-DOF physics (aan de wind, 4 Bft)")
	var ctx := _make()
	var phys: BoatPhysics = ctx["phys"]
	var env: EnvState = ctx["env"]
	_sail(ctx, 12.0, _input(0.0))
	var r := ExplainOverlays.compute(phys, env)
	for id in ExplainOverlays.ARROW_LAYER:
		_assert(r.has(id), "pijl '%s' wordt uitgerekend" % id)

	var tw: Vector3 = r["ware_wind"]["vec"]
	var wv := env.wind_vec()
	_assert(absf(tw.length() - 6.2) < 0.4, "ware wind ≈ 6,2 m/s (%.2f)" % tw.length())
	_assert(tw.normalized().dot(Vector3(wv.x, 0.0, wv.y)) > 0.99, "ware wind waait in de richting van EnvState.wind_vec()")
	_assert((r["ware_wind"]["to"] as Vector3).distance_to(phys.pos + Vector3(0, 4.6, 0)) < 0.01, "ware-wind-pijl wijst naar de boot (punt boven de boot)")

	var vel := phys.get_world_velocity()
	vel.y = 0.0
	var aw: Vector3 = r["schijnbare_wind"]["vec"]
	_assert(aw.distance_to(tw - vel) < 0.01, "schijnbare wind = ware wind − vaarsnelheid")
	_assert(aw.length() > tw.length(), "aan de wind is de schijnbare wind sterker dan de ware (%.2f > %.2f)" % [aw.length(), tw.length()])
	var fwd := phys.get_forward_xz()
	var port := -phys.get_right_xz()

	var sf: Vector3 = r["zeilkracht"]["vec"]
	_assert(sf.dot(fwd) > 5.0, "zeilkracht trekt vooruit (%.0f N)" % sf.dot(fwd))
	_assert(absf(sf.dot(port)) > absf(sf.dot(fwd)), "aan de wind is de zijkracht van het zeil groter dan de stuwkracht")
	var bf: Vector3 = r["zwaardkracht"]["vec"]
	_assert(bf.length() > 20.0, "zwaard geeft dwarskracht (%.0f N)" % bf.length())
	_assert(bf.dot(port) * sf.dot(port) < 0.0, "zwaardkracht duwt tegen de zijkracht van het zeil in")
	_assert(absf(bf.length() - absf(phys.board_side_force)) < 0.01, "zwaardpijl = BoatPhysics.board_side_force")

	var drift_deg := float(r["drift"]["deg"])
	_assert(drift_deg > 0.5 and drift_deg < 20.0, "drifthoek is realistisch (%.1f°)" % drift_deg)
	_assert(absf(drift_deg - rad_to_deg(absf(phys.leeway))) < 0.01, "drifthoek = BoatPhysics.leeway")
	var dv: Vector3 = (r["drift"]["to"] as Vector3) - (r["drift"]["from"] as Vector3)
	var hv: Vector3 = (r["koers"]["to"] as Vector3) - (r["koers"]["from"] as Vector3)
	var ang := rad_to_deg(dv.angle_to(hv))
	_assert(absf(ang - rad_to_deg(absf(atan2(-phys.v, phys.u)))) < 1.0, "gele driftpijl staat de drifthoek naast de witte koerspijl (%.1f°)" % ang)
	_assert(dv.normalized().dot(vel.normalized()) > 0.999, "driftpijl wijst langs de echte vaarrichting")
	_assert(str(r["zeilkracht"]["text"]).begins_with("Zeilkracht"), "tekst: '%s'" % r["zeilkracht"]["text"])


func _test_rudder() -> void:
	print("-- Roerkracht")
	var ctx := _make()
	var phys: BoatPhysics = ctx["phys"]
	_sail(ctx, 8.0, _input(0.0))
	_sail(ctx, 0.5, _input(0.8))
	var r := ExplainOverlays.compute(phys, ctx["env"])
	var port := -phys.get_right_xz()
	var rf: Vector3 = r["roerkracht"]["vec"]
	_assert(rf.length() > 10.0, "roer uit geeft roerkracht (%.0f N)" % rf.length())
	_assert(rf.dot(port) > 0.0, "roer naar stuurboord duwt de spiegel naar bakboord")
	_assert(phys.r < 0.0, "en de boot draait naar stuurboord (r = %.3f)" % phys.r)


func _test_nodes() -> void:
	print("-- Pijlen aan/uit en live meebewegen")
	var ctx := _make()
	var phys: BoatPhysics = ctx["phys"]
	var env: EnvState = ctx["env"]
	_sail(ctx, 8.0, _input(0.0))
	var ov := ExplainOverlays.new()
	root.add_child(ov)
	ov.update_from(phys, env)
	_assert(not ov.is_arrow_shown("ware_wind"), "standaard staan de pijlen uit")
	ov.set_active(true)
	ov.update_from(phys, env)
	for id in ExplainOverlays.ARROW_LAYER:
		if id != "roerkracht":
			_assert(ov.is_arrow_shown(id), "na X is pijl '%s' zichtbaar" % id)
	var head_tip := ov.arrow_node("schijnbare_wind").transform * Vector3(0, (ov.last["schijnbare_wind"]["to"] - ov.last["schijnbare_wind"]["from"]).length(), 0)
	_assert(head_tip.distance_to(ov.last["schijnbare_wind"]["to"]) < 0.01, "pijlpunt staat precies op het eindpunt")
	_assert(ov.label_text("schijnbare_wind").begins_with("Schijnbare wind"), "label: '%s'" % ov.label_text("schijnbare_wind"))

	var before: Vector3 = ov.arrow_node("zeilkracht").transform.origin
	_sail(ctx, 2.0, _input(0.0))
	ov.update_from(phys, env)
	var after: Vector3 = ov.arrow_node("zeilkracht").transform.origin
	_assert(before.distance_to(after) > 1.0, "zeilkrachtpijl vaart mee met de boot (%.1f m)" % before.distance_to(after))

	var ev := InputEventKey.new()
	ev.pressed = true
	ov.set_layer("zeilkracht", false)
	ov.update_from(phys, env)
	_assert(not ov.is_arrow_shown("zeilkracht") and ov.is_arrow_shown("ware_wind"), "losse laag uit: alleen de zeilkracht weg")
	ov.toggle_layer("drift")
	ov.update_from(phys, env)
	_assert(not ov.is_arrow_shown("drift") and not ov.is_arrow_shown("koers"), "drift-laag uit verbergt de gele én witte pijl")
	ev.keycode = KEY_X
	ov._unhandled_input(ev)
	ov.update_from(phys, env)
	var any := false
	for id in ExplainOverlays.ARROW_LAYER:
		any = any or ov.is_arrow_shown(id)
	_assert(not ov.active and not any, "X zet alle pijlen weer uit")
	ov.queue_free()


func _test_scene() -> void:
	print("-- In de spelscène")
	change_scene_to_file("res://scenes/main.tscn")
	for i in 8:
		await process_frame
	var main: Node = current_scene
	_assert(main != null and main.get("explain") is ExplainOverlays, "main.gd heeft een ExplainOverlays")
	if main == null or not (main.get("explain") is ExplainOverlays):
		return
	if main.walker.on_foot:
		main.walker._board()   # de pijlen zijn er alleen als je in de boot zit
		for i in 3:
			await process_frame
	main.paneel.open(Boordpaneel.Tab.UITLEG)
	await process_frame
	var btn: CheckButton = null
	for r in main.paneel._lijst.get_children():
		if str(r.get_meta("ververs", "")) != "" and r is HBoxContainer and (r.get_child(0).get_child(0) as Label).text == "Pijlen met uitleg":
			btn = r.get_child(1)
	_assert(btn != null and not btn.button_pressed, "boordpaneel: schakelaar 'Pijlen met uitleg'")
	btn.button_pressed = true
	for i in 3:
		await process_frame
	_assert(main.explain.active, "schakelaar zet de pijlen aan")
	main.paneel.sluit()
	_assert(main.explain.is_arrow_shown("ware_wind"), "ware-windpijl zichtbaar in het spel")
	_assert("Tactiekbord" in main.CAM_MODES, "camera-stand 'Tactiekbord' bestaat")
	while main.CAM_MODES[main.cam_mode] != "Tactiekbord":
		main._cycle_cam()
	for i in 4:
		await process_frame
	var cam: Camera3D = main.camera
	var look := -cam.global_transform.basis.z
	_assert(look.dot(Vector3.DOWN) > 0.999, "tactiekbord kijkt recht naar beneden")
	_assert(cam.global_transform.basis.y.dot(Vector3.FORWARD) > 0.99, "noorden (-Z) staat boven in beeld")
	_assert(cam.global_position.y - main.phys.pos.y > 20.0, "camera hangt hoog boven de boot (%.0f m)" % (cam.global_position.y - main.phys.pos.y))
	var h0: float = cam.global_position.y
	main.cam_dist = clampf(main.cam_dist * 1.5, 5.0, 60.0)
	for i in 3:
		await process_frame
	_assert(cam.global_position.y > h0 + 5.0, "uitzoomen maakt de camera hoger")
	main._cycle_cam()
	for i in 3:
		await process_frame
	_assert(main.CAM_MODES[main.cam_mode] == "Volgen" and (-cam.global_transform.basis.z).dot(Vector3.DOWN) < 0.9, "C gaat daarna terug naar Volgen")
