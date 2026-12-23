extends SceneTree
## Klem tussen een vingersteiger en een boot van de buren, met de wind erin: vooruit wrikken helpt niet, afduwen wel.
## En "Terug naar de start" werkt ook als je de boot daar hebt vastgemaakt.
## Run: godot --headless --path . --script res://tests/test_vastzitten.gd

const DT := 1.0 / 60.0
const KLEM := Vector2(-5.6, 23.35)      # (a, d) bij de steiger van Stella Maris
const YAW := 112.0
var _failures := 0


func _assert(cond: bool, msg: String) -> void:
	print("  [PASS] " if cond else "  [FAIL] ", msg)
	if not cond:
		_failures += 1


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	print("=== Vastzitten ===")
	_afduwen()
	_bericht()
	await _reset()
	print("\n=== DONE: %d failure(s) ===" % _failures)
	quit(1 if _failures > 0 else 0)


func _afduwen() -> void:
	var lake := LakeData.new()
	lake.load_from_file()
	var site := MaasgroepSite.new(lake)
	var env := EnvState.new()
	var model := ModelData.new()
	model.load_from_file("res://data/lelievlet.json")
	var ph := BoatPhysics.new()
	ph.load_config("res://data/vlet_physics.json")
	ph.init_geometry(model)
	ph.static_obstacles = site.obstacles(true)
	ph.havens = site.havens
	var p := site.to_world(KLEM.x, KLEM.y)
	env.wind_speed = 5.0
	for wrik: float in [1.0, -1.0]:
		ph.reset_state(p.x, p.y, PI * 0.5 - deg_to_rad(YAW))
		var f := ph.get_forward_xz()
		env.wind_base_from = atan2(-f.x, f.z)      # de wind drukt je er verder in
		env.wind_from = env.wind_base_from
		var weg := 0.0
		for i in 60 * 15:
			env.sim_time += DT
			ph.step({"rudder": 0.0, "sheet": 1.0, "jib_sheet": 1.0, "main_hoist": 0.0, "jib_hoist": 0.0, "wrik": wrik, "wrikstand": true}, env, lake, DT)
			weg = maxf(weg, Vector2(ph.pos.x, ph.pos.z).distance_to(p))
		if wrik > 0.0:
			_assert(weg < 2.0, "vooruit wrikken: je blijft klem liggen (%.1f m)" % weg)
		else:
			_assert(weg > 3.0, "afduwen: binnen 15 s los (%.1f m)" % weg)


## Achteruit komt ook bij de server aan; de motorhandel van de Thor blijft apart.
func _bericht() -> void:
	var d := NetProtocol.lees_invoer(NetProtocol.pak_invoer({"wrikstand": true, "wrik": -1.0}))
	_assert(absf(float(d["wrik"]) + 1.0) < 0.01 and float(d["lever"]) == 0.0, "samen zeilen: afduwen gaat mee naar de server")


func _reset() -> void:
	change_scene_to_file("res://scenes/main.tscn")
	while current_scene == null or current_scene.get("walker") == null or current_scene.last_out.is_empty():
		await process_frame
	var m: Node = current_scene
	var p: Vector2 = m.world_builder.site.to_world(KLEM.x, KLEM.y)
	var start := Vector2(float(m.lake.start_point["x"]), float(m.lake.start_point["z"]))
	m.walker.on_foot = false
	m.phys.reset_state(p.x, p.y, PI * 0.5 - deg_to_rad(YAW))
	m.walker.moor = {"x": p.x, "z": p.y, "hdg": m.phys.get_compass_heading()}
	m.terug_naar_start()
	for i in 120:
		await process_frame
	var nu := Vector2(m.phys.pos.x, m.phys.pos.z)
	_assert(m.walker.moor == null and nu.distance_to(start) < 5.0, "terug naar de start met een vastgemaakte boot (%.1f m van de start)" % nu.distance_to(start))

	m.phys.reset_state(p.x, p.y, PI * 0.5 - deg_to_rad(YAW))
	m.input_state["main_hoist"] = 0.0
	m.input_state["jib_hoist"] = 0.0
	m.vast_hulp._rust = 0.0
	for i in 400:
		m.phys.afduw_t = 1.0
		m.phys.u = 0.0
		m.phys.v = 0.0
		m.vast_hulp.update(DT, m)
	_assert(str(m.hud._flash_text).contains("afduwen") or str(m.hud._flash_text).contains("af te duwen"), "lig je klem, dan zegt een tip hoe je loskomt")
